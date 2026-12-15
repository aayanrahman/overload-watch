import Foundation

/// Detailed breakdown returned after applying a workout to `PlayerState`.
public struct WorkoutRewardSummary: Sendable, Equatable, Identifiable {
    public var id: UUID { workout.id }
    public let workout: WorkoutRecord
    public let xpGainedByStat: [Stat: Double]
    public let ringPointsGainedByStat: [Stat: Double]
    public let baseXP: Double
    public let bonusXP: Double
    public let totalXPGained: Double
    public let windowMultiplierApplied: Double
    public let streakMultiplierApplied: Double
    public let intensityMultiplierApplied: Double
    public let wasInsideActiveWindow: Bool
    public let ringsClosedThisWorkout: [Stat]
    public let windowCompleted: Bool
    public let statLevelUps: [Stat: ClosedRange<Int>]
    public let previousPlayerLevel: Int
    public let newPlayerLevel: Int
    public let previousRank: PlayerRank
    public let newRank: PlayerRank
    public let newlyUnlockedAchievements: [AchievementDefinition]
    public let updatedWindow: WorkoutWindow?

    public var didPlayerLevelUp: Bool {
        newPlayerLevel > previousPlayerLevel
    }

    public var didRankUp: Bool {
        newRank != previousRank
    }

    public var didAnyStatLevelUp: Bool {
        !statLevelUps.isEmpty
    }
}

/// Summary of backfilling historical HealthKit workouts.
public struct BackfillSummary: Sendable, Equatable {
    public let importedCount: Int
    public let skippedDuplicateCount: Int
    public let totalXPGained: Double
    public let previousPlayerLevel: Int
    public let newPlayerLevel: Int
    public let newlyUnlockedAchievements: [AchievementDefinition]
}

/// Pure, deterministic facade coordinating XP, levels, rings, workout windows,
/// progressive overload, decay, streaks, and achievements.
public struct OverloadEngine: Sendable {
    public let config: OverloadConfig

    public init(config: OverloadConfig = .default) {
        self.config = config
    }

    // MARK: - Window & Decay Evaluation

    /// Advances window state (expiry / cooldown rollover) and evaluates gentle inactivity decay.
    @discardableResult
    public func refresh(
        state: inout PlayerState,
        at now: Date
    ) -> (windowEvent: WindowTransitionEvent, decayReport: DecayReport) {
        let decay = ProgressiveOverloadEngine.applyGentleDecay(to: &state, at: now, config: config)
        let windowEvent = WindowScheduler.advanceState(state: &state, at: now, config: config)
        return (windowEvent, decay)
    }

    /// Moves a `.completed` or `.missed` window into `.cooldown` once acknowledged by the user.
    @discardableResult
    public func beginCooldown(state: inout PlayerState, at now: Date) -> Bool {
        WindowScheduler.enterCooldown(state: &state, at: now, config: config)
    }

    /// Allows manually finishing an active window (e.g. if `autoCompleteWhenAllRingsFilled` is false,
    /// or user explicitly locks in their window early).
    public func finishActiveWindow(
        state: inout PlayerState,
        at now: Date,
        requireAllRingsFilled: Bool = true
    ) -> (completed: Bool, bonusXP: Double, newlyUnlocked: [AchievementDefinition]) {
        guard let window = state.currentWindow, window.state.isActiveForTraining else {
            return (false, 0, [])
        }
        if requireAllRingsFilled && !window.allGoalsFilled {
            return (false, 0, [])
        }

        _ = WindowScheduler.markWindowCompleted(state: &state, at: now, config: config)
        let bonus = config.windowSchedule.windowCompletionBonusXP
        applyPlayerXP(bonus, to: &state)
        let achievements = evaluateAndRewardAchievements(state: &state, at: now)
        return (true, bonus, achievements)
    }

    // MARK: - Live Preview Estimation

    /// Estimates ring-fill points and XP for an in-progress live workout without mutating state.
    public func estimateLiveGain(
        activity: ActivityType,
        durationSeconds: TimeInterval,
        activeCalories: Double,
        distanceMeters: Double,
        averageHeartRate: Double?,
        state: PlayerState
    ) -> (estimatedXP: Double, ringPointsByStat: [Stat: Double]) {
        let synthetic = WorkoutRecord(
            activity: activity,
            startedAt: Date(timeIntervalSince1970: 0),
            endedAt: Date(timeIntervalSince1970: max(0, durationSeconds)),
            activeCalories: activeCalories,
            distanceMeters: distanceMeters,
            averageHeartRate: averageHeartRate
        )
        let isActiveWindow = state.currentWindow?.state.isActiveForTraining ?? false
        let calc = computeRawWorkoutYield(
            workout: synthetic,
            isActiveWindow: isActiveWindow,
            windowStreak: state.streak.currentWindowStreak,
            extraMultiplier: 1.0
        )
        return (calc.xpByStat.values.reduce(0, +), calc.ringPointsByStat)
    }

    // MARK: - Applying a Completed Workout

    /// Applies a real workout to `state`, filling window circles, awarding XP, checking
    /// level-ups, completing the window if all circles are filled, and unlocking achievements.
    public func applyWorkout(
        _ workout: WorkoutRecord,
        to state: inout PlayerState,
        at now: Date? = nil
    ) -> WorkoutRewardSummary {
        let timestamp = now ?? workout.endedAt

        // Deduplicate by HealthKit UUID if already processed
        if let hkID = workout.healthKitUUID, state.processedHealthKitUUIDs.contains(hkID) {
            return WorkoutRewardSummary(
                workout: workout,
                xpGainedByStat: [:],
                ringPointsGainedByStat: [:],
                baseXP: 0,
                bonusXP: 0,
                totalXPGained: 0,
                windowMultiplierApplied: 1.0,
                streakMultiplierApplied: 1.0,
                intensityMultiplierApplied: 1.0,
                wasInsideActiveWindow: false,
                ringsClosedThisWorkout: [],
                windowCompleted: false,
                statLevelUps: [:],
                previousPlayerLevel: state.playerLevel,
                newPlayerLevel: state.playerLevel,
                previousRank: state.playerRank,
                newRank: state.playerRank,
                newlyUnlockedAchievements: [],
                updatedWindow: state.currentWindow
            )
        }

        // Advance window & decay state to timestamp before applying workout
        _ = refresh(state: &state, at: timestamp)

        let prevPlayerLevel = state.playerLevel
        let prevRank = state.playerRank

        let activeWindow = state.currentWindow
        let isInsideActiveWindow = activeWindow?.state.isActiveForTraining ?? false

        let yield = computeRawWorkoutYield(
            workout: workout,
            isActiveWindow: isInsideActiveWindow,
            windowStreak: state.streak.currentWindowStreak,
            extraMultiplier: workout.isBackfilled ? config.backfillXPMultiplier : 1.0
        )

        var xpGainedByStat = yield.xpByStat
        var bonusXP = 0.0
        var ringsClosed: [Stat] = []
        var windowCompleted = false

        // Apply ring fill to the current active window (if open / inProgress)
        if var window = state.currentWindow, window.state.isActiveForTraining {
            for idx in window.goals.indices {
                let stat = window.goals[idx].stat
                let addPoints = yield.ringPointsByStat[stat] ?? 0
                if addPoints > 0 {
                    let wasFilled = window.goals[idx].isFilled
                    window.goals[idx].currentPoints += addPoints
                    if !wasFilled && window.goals[idx].isFilled {
                        ringsClosed.append(stat)
                        state.totalRingsClosed += 1
                        let ringBonus = config.windowSchedule.ringCompletionBonusXP
                        bonusXP += ringBonus
                        xpGainedByStat[stat, default: 0] += ringBonus
                    }
                }
            }

            if !window.loggedWorkoutIDs.contains(workout.id) {
                window.loggedWorkoutIDs.append(workout.id)
            }
            if window.hasAnyProgress && window.state == .open {
                window.state = .inProgress
            }
            state.currentWindow = window

            // Complete window automatically when all circles are filled
            if config.windowSchedule.autoCompleteWhenAllRingsFilled && window.allGoalsFilled {
                _ = WindowScheduler.markWindowCompleted(state: &state, at: timestamp, config: config)
                windowCompleted = true
                bonusXP += config.windowSchedule.windowCompletionBonusXP
            }
        }

        // Apply stat XP and capture any stat level-ups
        var statLevelUps: [Stat: ClosedRange<Int>] = [:]
        for stat in Stat.allCases {
            let gain = xpGainedByStat[stat] ?? 0
            guard var prog = state.stats[stat] else { continue }
            let oldLevel = prog.level
            if gain > 0 {
                prog.totalXP += gain
                let eval = LevelCurve.evaluate(xp: prog.totalXP, curve: config.statLevelCurve)
                prog.level = eval.level
                prog.xpIntoLevel = eval.xpIntoLevel
                prog.xpForNextLevel = eval.xpForNextLevel
                prog.lastTrainedAt = timestamp
                if eval.level > oldLevel {
                    statLevelUps[stat] = (oldLevel + 1)...eval.level
                }
            }
            state.stats[stat] = prog
        }

        // Update overall player XP, level, and rank
        let baseTotal = yield.xpByStat.values.reduce(0, +)
        let totalBeforeAchievements = baseTotal + bonusXP
        applyPlayerXP(totalBeforeAchievements, to: &state)

        // Update activity counts, daily streak, and deduplication
        state.totalWorkoutsCompleted += 1
        state.totalDurationSeconds += workout.durationSeconds
        state.activityCounts[workout.activity, default: 0] += 1
        state.lastWorkoutAt = max(state.lastWorkoutAt ?? timestamp, timestamp)
        updateDailyStreak(state: &state, workoutDate: timestamp)

        if let hkID = workout.healthKitUUID {
            state.processedHealthKitUUIDs.insert(hkID)
        }

        // Evaluate newly unlocked achievements and add their bonus XP
        let newAchievements = evaluateAndRewardAchievements(state: &state, at: timestamp)
        let achievementBonus = newAchievements.map(\.bonusXP).reduce(0, +)
        bonusXP += achievementBonus

        return WorkoutRewardSummary(
            workout: workout,
            xpGainedByStat: xpGainedByStat,
            ringPointsGainedByStat: isInsideActiveWindow ? yield.ringPointsByStat : [:],
            baseXP: baseTotal,
            bonusXP: bonusXP,
            totalXPGained: baseTotal + bonusXP,
            windowMultiplierApplied: yield.windowMultiplier,
            streakMultiplierApplied: yield.streakMultiplier,
            intensityMultiplierApplied: yield.intensityMultiplier,
            wasInsideActiveWindow: isInsideActiveWindow,
            ringsClosedThisWorkout: ringsClosed,
            windowCompleted: windowCompleted,
            statLevelUps: statLevelUps,
            previousPlayerLevel: prevPlayerLevel,
            newPlayerLevel: state.playerLevel,
            previousRank: prevRank,
            newRank: state.playerRank,
            newlyUnlockedAchievements: newAchievements,
            updatedWindow: state.currentWindow
        )
    }

    // MARK: - Historical HealthKit Backfill

    /// Imports past HealthKit workouts chronologically to backfill XP, stat levels, and achievements.
    /// Does not expire or reset the current active window, but if a historical workout falls inside
    /// the current window's `[openedAt, expiresAt]`, it contributes to those rings as well.
    public func backfillWorkouts(
        _ workouts: [WorkoutRecord],
        into state: inout PlayerState,
        at now: Date
    ) -> BackfillSummary {
        let prevLevel = state.playerLevel
        let sorted = workouts.sorted { $0.endedAt < $1.endedAt }

        var imported = 0
        var skipped = 0
        var totalXP = 0.0
        var allUnlocked: [AchievementDefinition] = []

        for raw in sorted {
            if let hkID = raw.healthKitUUID, state.processedHealthKitUUIDs.contains(hkID) {
                skipped += 1
                continue
            }

            let backfilledRecord = WorkoutRecord(
                id: raw.id,
                healthKitUUID: raw.healthKitUUID,
                activity: raw.activity,
                startedAt: raw.startedAt,
                endedAt: raw.endedAt,
                activeCalories: raw.activeCalories,
                distanceMeters: raw.distanceMeters,
                averageHeartRate: raw.averageHeartRate,
                isBackfilled: true
            )

            let insideCurrentWindow: Bool
            if let current = state.currentWindow, current.state.isActiveForTraining {
                insideCurrentWindow = backfilledRecord.endedAt >= current.openedAt
                    && backfilledRecord.endedAt <= current.expiresAt
            } else {
                insideCurrentWindow = false
            }

            let yield = computeRawWorkoutYield(
                workout: backfilledRecord,
                isActiveWindow: insideCurrentWindow,
                windowStreak: 0,
                extraMultiplier: config.backfillXPMultiplier
            )

            var workoutXP = 0.0
            for stat in Stat.allCases {
                let gain = yield.xpByStat[stat] ?? 0
                guard gain > 0, var prog = state.stats[stat] else { continue }
                prog.totalXP += gain
                let eval = LevelCurve.evaluate(xp: prog.totalXP, curve: config.statLevelCurve)
                prog.level = eval.level
                prog.xpIntoLevel = eval.xpIntoLevel
                prog.xpForNextLevel = eval.xpForNextLevel
                if let prevTrained = prog.lastTrainedAt {
                    prog.lastTrainedAt = max(prevTrained, backfilledRecord.endedAt)
                } else {
                    prog.lastTrainedAt = backfilledRecord.endedAt
                }
                state.stats[stat] = prog
                workoutXP += gain
            }

            if insideCurrentWindow, var window = state.currentWindow, window.state.isActiveForTraining {
                for idx in window.goals.indices {
                    let stat = window.goals[idx].stat
                    let addPoints = yield.ringPointsByStat[stat] ?? 0
                    if addPoints > 0 {
                        let wasFilled = window.goals[idx].isFilled
                        window.goals[idx].currentPoints += addPoints
                        if !wasFilled && window.goals[idx].isFilled {
                            state.totalRingsClosed += 1
                            workoutXP += config.windowSchedule.ringCompletionBonusXP
                        }
                    }
                }
                if window.hasAnyProgress && window.state == .open {
                    window.state = .inProgress
                }
                window.loggedWorkoutIDs.append(backfilledRecord.id)
                state.currentWindow = window

                if config.windowSchedule.autoCompleteWhenAllRingsFilled && window.allGoalsFilled {
                    _ = WindowScheduler.markWindowCompleted(
                        state: &state,
                        at: backfilledRecord.endedAt,
                        config: config
                    )
                    workoutXP += config.windowSchedule.windowCompletionBonusXP
                }
            }

            applyPlayerXP(workoutXP, to: &state)
            state.totalWorkoutsCompleted += 1
            state.totalDurationSeconds += backfilledRecord.durationSeconds
            state.activityCounts[backfilledRecord.activity, default: 0] += 1
            state.lastWorkoutAt = max(state.lastWorkoutAt ?? backfilledRecord.endedAt, backfilledRecord.endedAt)

            if let hkID = backfilledRecord.healthKitUUID {
                state.processedHealthKitUUIDs.insert(hkID)
            }

            let unlocked = evaluateAndRewardAchievements(state: &state, at: backfilledRecord.endedAt)
            let achBonus = unlocked.map(\.bonusXP).reduce(0, +)
            allUnlocked.append(contentsOf: unlocked)

            totalXP += workoutXP + achBonus
            imported += 1
        }

        // Ensure current window & decay are synced to `now`
        if state.currentWindow == nil {
            _ = WindowScheduler.advanceState(state: &state, at: now, config: config)
        }

        return BackfillSummary(
            importedCount: imported,
            skippedDuplicateCount: skipped,
            totalXPGained: totalXP,
            previousPlayerLevel: prevLevel,
            newPlayerLevel: state.playerLevel,
            newlyUnlockedAchievements: allUnlocked
        )
    }

    // MARK: - Internal Helpers

    private struct RawWorkoutYield {
        let xpByStat: [Stat: Double]
        let ringPointsByStat: [Stat: Double]
        let windowMultiplier: Double
        let streakMultiplier: Double
        let intensityMultiplier: Double
    }

    private func computeRawWorkoutYield(
        workout: WorkoutRecord,
        isActiveWindow: Bool,
        windowStreak: Int,
        extraMultiplier: Double
    ) -> RawWorkoutYield {
        let profile = config.profile(for: workout.activity)
        let weights = profile.normalizedWeights

        let durationMinutes = workout.durationMinutes
        let baseRawXP = durationMinutes * profile.baseXPPerMinute
            + workout.activeCalories * profile.xpPerKilocalorie
            + workout.distanceKilometers * profile.xpPerKilometer

        let baseRingPoints = durationMinutes * profile.baseRingPointsPerMinute
            + workout.activeCalories * 0.08

        let windowMult = isActiveWindow
            ? config.windowSchedule.activeWindowXPMultiplier
            : config.windowSchedule.offWindowXPMultiplier
        let streakMult = isActiveWindow
            ? config.streak.xpMultiplier(forWindowStreak: windowStreak)
            : 1.0
        let intensityMult = config.intensityMultiplier(averageHeartRate: workout.averageHeartRate)

        let totalXP = max(0, baseRawXP * windowMult * streakMult * intensityMult * extraMultiplier)
        let totalRingPoints = max(0, baseRingPoints * intensityMult)

        var xpByStat: [Stat: Double] = [:]
        var ringPointsByStat: [Stat: Double] = [:]

        for stat in Stat.allCases {
            let weight = weights[stat] ?? 0
            if weight > 0 {
                xpByStat[stat] = (totalXP * weight).rounded()
                ringPointsByStat[stat] = ((totalRingPoints * weight) * 10).rounded() / 10
            }
        }

        return RawWorkoutYield(
            xpByStat: xpByStat,
            ringPointsByStat: ringPointsByStat,
            windowMultiplier: windowMult,
            streakMultiplier: streakMult,
            intensityMultiplier: intensityMult
        )
    }

    private func applyPlayerXP(_ xp: Double, to state: inout PlayerState) {
        guard xp > 0 else { return }
        state.totalXP += xp
        let eval = LevelCurve.evaluate(xp: state.totalXP, curve: config.playerLevelCurve)
        state.playerLevel = eval.level
        state.xpIntoPlayerLevel = eval.xpIntoLevel
        state.xpForNextPlayerLevel = eval.xpForNextLevel
        state.playerRank = config.rank(forLevel: eval.level)
    }

    private func evaluateAndRewardAchievements(
        state: inout PlayerState,
        at now: Date
    ) -> [AchievementDefinition] {
        var collected: [AchievementDefinition] = []
        for _ in 0..<(config.achievements.count + 1) {
            let batch = AchievementEngine.evaluateNewUnlocks(state: &state, at: now, config: config)
            guard !batch.isEmpty else { break }
            collected.append(contentsOf: batch)
            let bonus = batch.map(\.bonusXP).reduce(0, +)
            if bonus > 0 {
                applyPlayerXP(bonus, to: &state)
            }
        }
        return collected
    }

    private func updateDailyStreak(state: inout PlayerState, workoutDate: Date) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        let workoutDay = calendar.startOfDay(for: workoutDate)

        if let lastDay = state.streak.lastActiveDay {
            let normalizedLast = calendar.startOfDay(for: lastDay)
            let dayDelta = calendar.dateComponents([.day], from: normalizedLast, to: workoutDay).day ?? 0
            if dayDelta == 0 {
                return
            } else if dayDelta == 1 {
                state.streak.currentDailyStreak += 1
            } else if dayDelta > 1 {
                state.streak.currentDailyStreak = 1
            }
        } else {
            state.streak.currentDailyStreak = 1
        }

        state.streak.lastActiveDay = workoutDay
        state.streak.longestDailyStreak = max(
            state.streak.longestDailyStreak,
            state.streak.currentDailyStreak
        )
    }
}
