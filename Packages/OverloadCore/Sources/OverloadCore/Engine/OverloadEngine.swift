import Foundation

/// Outcome of logging a single strength set toward the Strength workout window.
public enum StrengthSetOutcome: Sendable, Equatable {
    /// Set succeeded and filled the Strength ring by `ringProgressDelta`.
    case logged(
        ringProgressDelta: Double,
        xpGained: Double,
        overloadMultiplier: Double,
        windowLockedIn: Bool,
        statLeveledUp: ClosedRange<Int>?,
        newlyUnlockedAchievements: [AchievementDefinition]
    )
    /// This exercise was already completed in the current window (padlock — switch equipment).
    case exerciseLockedForWindow(StrengthExercise)
    /// Strength window is currently resting in cooldown.
    case windowInCooldown
}

/// Detailed breakdown returned after applying a completed workout to `PlayerState`.
public struct WorkoutRewardSummary: Sendable, Equatable, Identifiable {
    public var id: UUID { workout.id }
    public let workout: WorkoutRecord
    public let primaryStat: Stat
    public let ringProgressDelta: Double
    public let totalXPGained: Double
    public let overloadMultiplier: Double
    public let wasInsideActiveWindow: Bool
    /// True if the workout crossed the crisp white target tick and locked in the window.
    public let windowLockedIn: Bool
    /// True if the workout left the window in progress without crossing the white tick.
    public let needsFinishToLockIn: Bool
    /// True if the activity hit its per-window cap (e.g. Heavy Bag cap — switch cardio).
    public let hitActivityWindowCap: Bool
    public let statLevelUp: ClosedRange<Int>?
    public let previousPlayerLevel: Int
    public let newPlayerLevel: Int
    public let previousRank: PlayerRank
    public let newRank: PlayerRank
    public let newlyUnlockedAchievements: [AchievementDefinition]
    public let updatedWindow: WorkoutWindow?
    public let stressDropBonus: StressDropBonus?

    public init(
        workout: WorkoutRecord,
        primaryStat: Stat,
        ringProgressDelta: Double,
        totalXPGained: Double,
        overloadMultiplier: Double,
        wasInsideActiveWindow: Bool,
        windowLockedIn: Bool,
        needsFinishToLockIn: Bool,
        hitActivityWindowCap: Bool,
        statLevelUp: ClosedRange<Int>?,
        previousPlayerLevel: Int,
        newPlayerLevel: Int,
        previousRank: PlayerRank,
        newRank: PlayerRank,
        newlyUnlockedAchievements: [AchievementDefinition],
        updatedWindow: WorkoutWindow?,
        stressDropBonus: StressDropBonus? = nil
    ) {
        self.workout = workout
        self.primaryStat = primaryStat
        self.ringProgressDelta = ringProgressDelta
        self.totalXPGained = totalXPGained
        self.overloadMultiplier = overloadMultiplier
        self.wasInsideActiveWindow = wasInsideActiveWindow
        self.windowLockedIn = windowLockedIn
        self.needsFinishToLockIn = needsFinishToLockIn
        self.hitActivityWindowCap = hitActivityWindowCap
        self.statLevelUp = statLevelUp
        self.previousPlayerLevel = previousPlayerLevel
        self.newPlayerLevel = newPlayerLevel
        self.previousRank = previousRank
        self.newRank = newRank
        self.newlyUnlockedAchievements = newlyUnlockedAchievements
        self.updatedWindow = updatedWindow
        self.stressDropBonus = stressDropBonus
    }

    public var didPlayerLevelUp: Bool {
        newPlayerLevel > previousPlayerLevel
    }

    public var didRankUp: Bool {
        newRank != previousRank
    }

    public var didStatLevelUp: Bool {
        statLevelUp != nil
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

/// Pure, deterministic facade coordinating Overload's three-stat ring system (Strength, Cardio, Focus),
/// independent 33.3% workout windows with white-tick lock-in, progressive overload, equipment variety
/// lockouts, missed-window decay with level drops, recovery shortcuts, streaks, and achievements.
public struct OverloadEngine: Sendable {
    public let config: OverloadConfig

    public init(config: OverloadConfig = .default) {
        self.config = config
    }

    // MARK: - Window Refresh, Lock-In Warnings & Recovery

    /// Evaluates independent Strength & Cardio windows for expiry, decay/level-drop, warnings, and rollover.
    @discardableResult
    public func refresh(state: inout PlayerState, at now: Date) -> WindowRefreshReport {
        WindowScheduler.advanceAllWindows(state: &state, at: now, config: config)
    }

    /// Moves a `.completed` window into `.cooldown` or rolls a `.missed` window into a fresh `.open` window.
    @discardableResult
    public func acknowledgeWindowTransition(
        for stat: Stat,
        state: inout PlayerState,
        at now: Date
    ) -> Bool {
        WindowScheduler.acknowledgeTransition(for: stat, state: &state, at: now, config: config)
    }

    /// Returns a warning message when the player leaves an active session before crossing the white tick.
    public func earlyExitWarning(for stat: Stat, state: PlayerState) -> String? {
        guard stat.hasWorkoutWindow,
              let window = state.windows[stat],
              window.state == .inProgress,
              !window.hasCrossedTargetTick
        else { return nil }
        return "Finish the session to lock in your gains."
    }

    /// Applies the optional protein / recovery shortcut to shorten an active cooldown (once per cooldown).
    /// Returns seconds shaved off cooldown, or `nil` if unavailable or already applied.
    @discardableResult
    public func applyRecoveryShortcut(
        for stat: Stat,
        state: inout PlayerState,
        at now: Date
    ) -> TimeInterval? {
        WindowScheduler.applyRecoveryShortcut(for: stat, state: &state, at: now, config: config)
    }

    /// Enables or clears the optional Rest / Injury Freeze that pauses window expiry and decay.
    public func setRestFreeze(until date: Date?, state: inout PlayerState) {
        state.freezeUntil = date
    }

    // MARK: - Focus Recovery Biometrics & Strength Split Rotation

    /// Stores the latest recovery snapshot and awards the once-per-day permanent Focus recovery bonus
    /// when resting HR is at/below the 14-day baseline or HRV (SDNN) is above the 14-day baseline.
    @discardableResult
    public func applyRecoverySnapshot(
        _ snapshot: RecoverySnapshot,
        to state: inout PlayerState,
        at now: Date
    ) -> DailyRecoveryBonusOutcome {
        state.latestRecovery = snapshot

        let dayKey = RecoveryEngine.utcDayKey(for: now)
        guard state.lastRecoveryBonusDayKey != dayKey else {
            return DailyRecoveryBonusOutcome(awarded: false)
        }
        guard snapshot.qualifiesForDailyRecoveryBonus,
              let reason = RecoveryEngine.recoveryBonusReason(for: snapshot)
        else {
            return DailyRecoveryBonusOutcome(awarded: false)
        }

        var focusProg = state.progress(for: .focus)
        let delta = config.recovery.dailyRecoveryFocusBonus
        let xp = config.recovery.dailyRecoveryXPBonus
        let leveledUp = LevelCurve.advanceStatProgress(&focusProg, by: delta)
        focusProg.totalXP += xp
        focusProg.lastTrainedAt = max(focusProg.lastTrainedAt ?? now, now)
        state.stats[.focus] = focusProg
        state.lastRecoveryBonusDayKey = dayKey

        applyPlayerXP(xp, to: &state)
        let unlocked = evaluateAndRewardAchievements(state: &state, at: now)
        let totalXP = xp + unlocked.map(\.bonusXP).reduce(0, +)

        return DailyRecoveryBonusOutcome(
            awarded: true,
            reason: reason,
            focusProgressDelta: delta,
            xpGained: totalXP,
            statLeveledUp: leveledUp
        )
    }

    /// Suggests today's Strength muscle-group split (Push / Pull / Legs / Core), rotating and avoiding
    /// any group trained within the last 48 hours.
    public func suggestedStrengthSplit(state: PlayerState, at now: Date) -> SplitSuggestion {
        SplitRotationEngine.suggestSplit(
            lastTrainedBySplit: state.lastTrainedBySplit,
            lastCompletedSplit: state.lastCompletedSplit,
            at: now
        )
    }

    // MARK: - Live Preview Estimation

    /// Estimates ring-fill progress (`0.0...windowCap`) and XP for a live in-progress Watch workout.
    public func estimateLiveGain(
        activity: ActivityType,
        durationSeconds: TimeInterval,
        activeCalories: Double,
        averageHeartRate: Double?,
        state: PlayerState
    ) -> (estimatedXP: Double, estimatedRingDelta: Double) {
        let profile = config.profile(for: activity)
        let stat = profile.primaryStat
        let durationMinutes = max(0, durationSeconds) / 60.0
        let intensity = config.intensityMultiplier(averageHeartRate: averageHeartRate)

        if stat == .focus {
            var focusGain = durationMinutes * profile.focusProgressPerMinute
            if let cap = profile.maxFocusProgressPerSession {
                focusGain = min(focusGain, cap)
            }
            let xp = (durationMinutes * profile.baseXPPerMinute).rounded()
            return (xp, focusGain)
        }

        let statProg = state.progress(for: stat)
        let levelScale = config.progressiveOverload.levelDifficultyMultiplier(forLevel: statProg.level)
        let targetMinutes = profile.baseMinutesForFullSlice * levelScale
        let rawSliceFraction = min(1.0, (durationMinutes * intensity) / max(1.0, targetMinutes))
        var delta = rawSliceFraction * config.windowSchedule.windowProgressCap

        if let window = state.windows[stat], window.state.isActiveForTraining {
            if let maxShare = profile.maxWindowShare {
                let already = window.activityProgress[activity] ?? 0
                let capProgress = window.windowCap * maxShare
                delta = min(delta, max(0, capProgress - already))
            }
            delta = min(delta, window.remainingToLockIn)
            let xp = (durationMinutes * profile.baseXPPerMinute * config.windowSchedule.activeWindowXPMultiplier * intensity).rounded()
            return (xp, delta)
        }

        return (0, 0)
    }

    // MARK: - Strength Set Logging (With Equipment Variety Lockout)

    /// Logs a strength set on a specific piece of equipment/movement.
    /// Enforces per-window equipment variety lockout so you rotate movements (~3 exercises close the ring).
    public func logStrengthSet(
        _ setRecord: StrengthSetRecord,
        to state: inout PlayerState,
        at now: Date? = nil
    ) -> StrengthSetOutcome {
        let timestamp = now ?? setRecord.loggedAt
        _ = refresh(state: &state, at: timestamp)

        guard var window = state.windows[.strength], window.state.isActiveForTraining else {
            return .windowInCooldown
        }

        // Equipment variety lockout: each exercise can only credit once per Strength window.
        if window.lockedExercises.contains(setRecord.exercise) {
            return .exerciseLockedForWindow(setRecord.exercise)
        }

        var statProg = state.progress(for: .strength)
        let baseline = state.exerciseBaselines[setRecord.exercise] ?? 0
        let overloadMult = ProgressiveOverloadEngine.evaluateOverloadMultiplier(
            sessionEffort: setRecord.volumeScore,
            rollingBaseline: baseline,
            statLevel: statProg.level,
            config: config.progressiveOverload
        )

        // Update per-exercise rolling baseline for future progressive overload comparison
        state.exerciseBaselines[setRecord.exercise] = ProgressiveOverloadEngine.updatedBaseline(
            current: baseline,
            observed: setRecord.volumeScore,
            alpha: config.progressiveOverload.baselineSmoothingAlpha
        )

        let perExerciseShare = window.windowCap / Double(config.windowSchedule.distinctStrengthExercisesPerWindow)
        let rawDelta = perExerciseShare * overloadMult
        let appliedDelta = min(window.remainingToLockIn, rawDelta)

        window.sessionProgress += appliedDelta
        window.lockedExercises.insert(setRecord.exercise)
        if window.state == .open && window.sessionProgress > 0 {
            window.state = .inProgress
        }
        state.windows[.strength] = window

        statProg.overloadFactor = overloadMult
        statProg.lastTrainedAt = timestamp
        let setXP = (35.0 * overloadMult * config.windowSchedule.activeWindowXPMultiplier).rounded()
        statProg.totalXP += setXP
        state.stats[.strength] = statProg

        state.totalSetsLogged += setRecord.sets
        state.lastTrainedBySplit[setRecord.exercise.split] = max(
            state.lastTrainedBySplit[setRecord.exercise.split] ?? timestamp,
            timestamp
        )
        state.lastCompletedSplit = setRecord.exercise.split
        state.lastWorkoutAt = max(state.lastWorkoutAt ?? timestamp, timestamp)
        updateDailyStreak(state: &state, workoutDate: timestamp)

        var totalXP = setXP
        var windowLockedIn = false
        var statLeveledUp: ClosedRange<Int>?

        if window.hasCrossedTargetTick {
            if let locked = WindowScheduler.lockInWindow(for: .strength, state: &state, at: timestamp, config: config) {
                windowLockedIn = true
                statLeveledUp = locked.leveledUp
                totalXP += config.windowSchedule.windowLockInBonusXP
            }
        }

        applyPlayerXP(totalXP, to: &state)
        let unlocked = evaluateAndRewardAchievements(state: &state, at: timestamp)

        return .logged(
            ringProgressDelta: appliedDelta,
            xpGained: totalXP + unlocked.map(\.bonusXP).reduce(0, +),
            overloadMultiplier: overloadMult,
            windowLockedIn: windowLockedIn,
            statLeveledUp: statLeveledUp,
            newlyUnlockedAchievements: unlocked
        )
    }

    // MARK: - Applying a Completed Workout (Cardio, Strength, or Focus)

    /// Applies a real-world workout to `state`, updating the relevant stat's ring, window lock-in,
    /// progressive overload baseline, player XP, streaks, and achievements.
    public func applyWorkout(
        _ workout: WorkoutRecord,
        to state: inout PlayerState,
        at now: Date? = nil
    ) -> WorkoutRewardSummary {
        let timestamp = now ?? workout.endedAt

        // Deduplicate by HealthKit UUID
        if let hkID = workout.healthKitUUID, state.processedHealthKitUUIDs.contains(hkID) {
            return emptySummary(for: workout, state: state)
        }

        _ = refresh(state: &state, at: timestamp)

        let prevPlayerLevel = state.playerLevel
        let prevRank = state.playerRank
        let profile = config.profile(for: workout.activity)
        let stat = profile.primaryStat

        // Focus: permanent progress, no window, no cooldown, no decay
        if stat == .focus {
            return applyFocusWorkout(
                workout,
                profile: profile,
                to: &state,
                at: timestamp,
                prevPlayerLevel: prevPlayerLevel,
                prevRank: prevRank
            )
        }

        // Strength or Cardio: independent workout window with 33.3% slice and white-tick lock-in
        let resolvedSplit = workout.muscleSplit ?? workout.loggedSets.first?.exercise.split
        if stat == .strength, let resolvedSplit {
            state.lastTrainedBySplit[resolvedSplit] = max(
                state.lastTrainedBySplit[resolvedSplit] ?? timestamp,
                timestamp
            )
            state.lastCompletedSplit = resolvedSplit
        }

        // If Strength sets were already credited live during an active Watch session,
        // record the completed workout metadata & HealthKit UUID without double-crediting the ring.
        if stat == .strength && workout.setsAlreadyCreditedLive {
            state.totalWorkoutsCompleted += 1
            state.totalDurationSeconds += workout.durationSeconds
            state.activityCounts[workout.activity, default: 0] += 1
            state.lastWorkoutAt = max(state.lastWorkoutAt ?? timestamp, timestamp)
            if let hkID = workout.healthKitUUID {
                state.processedHealthKitUUIDs.insert(hkID)
            }
            let unlocked = evaluateAndRewardAchievements(state: &state, at: timestamp)
            let bonusXP = unlocked.map(\.bonusXP).reduce(0, +)
            let currentWindow = state.windows[.strength]
            let lockedIn = currentWindow?.state.showsLockedWhiteRing == true
            return WorkoutRewardSummary(
                workout: workout,
                primaryStat: .strength,
                ringProgressDelta: 0,
                totalXPGained: bonusXP,
                overloadMultiplier: state.progress(for: .strength).overloadFactor,
                wasInsideActiveWindow: true,
                windowLockedIn: lockedIn,
                needsFinishToLockIn: !lockedIn && (currentWindow?.sessionProgress ?? 0) > 0,
                hitActivityWindowCap: false,
                statLevelUp: nil,
                previousPlayerLevel: prevPlayerLevel,
                newPlayerLevel: state.playerLevel,
                previousRank: prevRank,
                newRank: state.playerRank,
                newlyUnlockedAchievements: unlocked,
                updatedWindow: currentWindow
            )
        }

        guard var window = state.windows[stat], window.state.isActiveForTraining else {
            // Resting in cooldown — still record deduplication & workout count, no window progress
            state.totalWorkoutsCompleted += 1
            state.totalDurationSeconds += workout.durationSeconds
            state.activityCounts[workout.activity, default: 0] += 1
            if let hkID = workout.healthKitUUID {
                state.processedHealthKitUUIDs.insert(hkID)
            }
            return WorkoutRewardSummary(
                workout: workout,
                primaryStat: stat,
                ringProgressDelta: 0,
                totalXPGained: 0,
                overloadMultiplier: 1.0,
                wasInsideActiveWindow: false,
                windowLockedIn: false,
                needsFinishToLockIn: false,
                hitActivityWindowCap: false,
                statLevelUp: nil,
                previousPlayerLevel: prevPlayerLevel,
                newPlayerLevel: state.playerLevel,
                previousRank: prevRank,
                newRank: state.playerRank,
                newlyUnlockedAchievements: [],
                updatedWindow: state.windows[stat]
            )
        }

        var statProg = state.progress(for: stat)
        let intensity: Double
        if stat == .cardio {
            intensity = HeartRateZoneScorer.cardioEffortMultiplier(
                durationMinutes: workout.durationMinutes,
                activeCalories: workout.activeCalories,
                averageHeartRate: workout.averageHeartRate,
                zoneBreakdown: workout.heartRateZones,
                config: config
            )
        } else {
            intensity = config.intensityMultiplier(averageHeartRate: workout.averageHeartRate)
        }
        let levelScale = config.progressiveOverload.levelDifficultyMultiplier(forLevel: statProg.level)

        // Compute normalized effort score (duration * intensity / baseMinutes)
        let sessionEffort = (workout.durationMinutes * intensity) / max(1.0, profile.baseMinutesForFullSlice)
        let overloadMult = ProgressiveOverloadEngine.evaluateOverloadMultiplier(
            sessionEffort: sessionEffort,
            rollingBaseline: statProg.rollingBaselineScore,
            statLevel: statProg.level,
            config: config.progressiveOverload
        )

        var rawDelta: Double
        if stat == .strength && !workout.loggedSets.isEmpty {
            // Credit each distinct non-locked exercise in loggedSets
            var setDelta = 0.0
            let perEx = window.windowCap / Double(config.windowSchedule.distinctStrengthExercisesPerWindow)
            for set in workout.loggedSets {
                if !window.lockedExercises.contains(set.exercise) {
                    window.lockedExercises.insert(set.exercise)
                    setDelta += perEx * overloadMult
                    state.totalSetsLogged += set.sets
                }
            }
            rawDelta = setDelta
        } else {
            let targetMinutes = profile.baseMinutesForFullSlice * levelScale
            let baseFraction = min(1.0, (workout.durationMinutes * intensity) / max(1.0, targetMinutes))
            rawDelta = baseFraction * window.windowCap * overloadMult
        }

        // Enforce per-activity window cap (e.g., Heavy Bag / Boxing caps at 50% of Cardio window)
        var hitCap = false
        if let maxShare = profile.maxWindowShare {
            let alreadyEarned = window.activityProgress[workout.activity] ?? 0
            let maxAllowedForActivity = window.windowCap * maxShare
            let allowedRemaining = max(0, maxAllowedForActivity - alreadyEarned)
            if rawDelta + 1e-4 >= allowedRemaining && allowedRemaining < window.remainingToLockIn {
                hitCap = true
                window.cappedActivities.insert(workout.activity)
            }
            rawDelta = min(rawDelta, allowedRemaining)
        }

        let appliedDelta = min(window.remainingToLockIn, max(0, rawDelta))
        window.sessionProgress += appliedDelta
        window.activityProgress[workout.activity, default: 0] += appliedDelta
        if !window.loggedWorkoutIDs.contains(workout.id) {
            window.loggedWorkoutIDs.append(workout.id)
        }
        if window.sessionProgress > 0 && window.state == .open {
            window.state = .inProgress
        }
        state.windows[stat] = window

        // Update stat rolling baseline & XP
        statProg.rollingBaselineScore = ProgressiveOverloadEngine.updatedBaseline(
            current: statProg.rollingBaselineScore,
            observed: sessionEffort,
            alpha: config.progressiveOverload.baselineSmoothingAlpha
        )
        statProg.overloadFactor = overloadMult
        statProg.lastTrainedAt = timestamp

        let streakMult = config.streak.xpMultiplier(forWindowStreak: state.streak.currentWindowStreak)
        let extraMult = workout.isBackfilled ? config.backfillXPMultiplier : 1.0
        let baseXP = (workout.durationMinutes * profile.baseXPPerMinute * config.windowSchedule.activeWindowXPMultiplier * streakMult * intensity * extraMult).rounded()
        statProg.totalXP += baseXP
        state.stats[stat] = statProg

        var totalXP = baseXP
        var windowLockedIn = false
        var statLevelUp: ClosedRange<Int>?

        if window.hasCrossedTargetTick {
            if let locked = WindowScheduler.lockInWindow(for: stat, state: &state, at: timestamp, config: config) {
                windowLockedIn = true
                statLevelUp = locked.leveledUp
                totalXP += config.windowSchedule.windowLockInBonusXP
            }
        }

        applyPlayerXP(totalXP, to: &state)
        state.totalWorkoutsCompleted += 1
        state.totalDurationSeconds += workout.durationSeconds
        state.activityCounts[workout.activity, default: 0] += 1
        state.lastWorkoutAt = max(state.lastWorkoutAt ?? timestamp, timestamp)
        updateDailyStreak(state: &state, workoutDate: timestamp)

        if let hkID = workout.healthKitUUID {
            state.processedHealthKitUUIDs.insert(hkID)
        }

        let unlocked = evaluateAndRewardAchievements(state: &state, at: timestamp)
        let finalXP = totalXP + unlocked.map(\.bonusXP).reduce(0, +)

        return WorkoutRewardSummary(
            workout: workout,
            primaryStat: stat,
            ringProgressDelta: appliedDelta,
            totalXPGained: finalXP,
            overloadMultiplier: overloadMult,
            wasInsideActiveWindow: true,
            windowLockedIn: windowLockedIn,
            needsFinishToLockIn: !windowLockedIn && appliedDelta > 0,
            hitActivityWindowCap: hitCap,
            statLevelUp: statLevelUp,
            previousPlayerLevel: prevPlayerLevel,
            newPlayerLevel: state.playerLevel,
            previousRank: prevRank,
            newRank: state.playerRank,
            newlyUnlockedAchievements: unlocked,
            updatedWindow: state.windows[stat]
        )
    }

    // MARK: - Historical HealthKit Backfill

    /// Chronologically imports historical Apple Health workouts to backfill stat progress,
    /// player level, and achievements without corrupting active windows.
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

            let profile = config.profile(for: raw.activity)
            let stat = profile.primaryStat
            var statProg = state.progress(for: stat)
            let intensity: Double
            if stat == .cardio {
                intensity = HeartRateZoneScorer.cardioEffortMultiplier(
                    durationMinutes: raw.durationMinutes,
                    activeCalories: raw.activeCalories,
                    averageHeartRate: raw.averageHeartRate,
                    zoneBreakdown: raw.heartRateZones,
                    config: config
                )
            } else {
                intensity = config.intensityMultiplier(averageHeartRate: raw.averageHeartRate)
            }

            if stat == .strength, let split = raw.muscleSplit ?? raw.loggedSets.first?.exercise.split {
                state.lastTrainedBySplit[split] = max(state.lastTrainedBySplit[split] ?? raw.endedAt, raw.endedAt)
                if state.lastWorkoutAt == nil || raw.endedAt >= (state.lastWorkoutAt ?? .distantPast) {
                    state.lastCompletedSplit = split
                }
            }

            let delta: Double
            if stat == .focus {
                var focusGain = raw.durationMinutes * profile.focusProgressPerMinute
                if let cap = profile.maxFocusProgressPerSession {
                    focusGain = min(focusGain, cap)
                }
                delta = focusGain
            } else {
                let levelScale = config.progressiveOverload.levelDifficultyMultiplier(forLevel: statProg.level)
                let targetMin = profile.baseMinutesForFullSlice * levelScale
                let frac = min(1.0, (raw.durationMinutes * intensity) / max(1.0, targetMin))
                delta = frac * config.windowSchedule.windowProgressCap
            }

            let insideCurrentActiveWindow: Bool
            if stat.hasWorkoutWindow,
               let active = state.windows[stat],
               active.state.isActiveForTraining,
               raw.endedAt >= active.openedAt && raw.endedAt <= active.expiresAt
            {
                insideCurrentActiveWindow = true
            } else {
                insideCurrentActiveWindow = false
            }

            let workoutXP = (raw.durationMinutes * profile.baseXPPerMinute * intensity * config.backfillXPMultiplier).rounded()

            if insideCurrentActiveWindow {
                let summary = applyWorkout(raw, to: &state, at: raw.endedAt)
                totalXP += summary.totalXPGained
                allUnlocked.append(contentsOf: summary.newlyUnlockedAchievements)
                imported += 1
                continue
            }

            // Historical workout outside current window: bank permanent progress & XP cleanly
            _ = LevelCurve.advanceStatProgress(&statProg, by: delta)
            statProg.totalXP += workoutXP
            if let prevTrained = statProg.lastTrainedAt {
                statProg.lastTrainedAt = max(prevTrained, raw.endedAt)
            } else {
                statProg.lastTrainedAt = raw.endedAt
            }
            state.stats[stat] = statProg

            // Keep open window's lockedStartProgress aligned if no session has started yet
            if stat.hasWorkoutWindow,
               let current = state.windows[stat],
               current.state == .open,
               current.sessionProgress < 1e-4
            {
                state.windows[stat] = WindowScheduler.openNewWindow(
                    for: stat,
                    index: current.index,
                    at: current.openedAt,
                    statProgress: statProg,
                    config: config
                )
            }

            applyPlayerXP(workoutXP, to: &state)
            state.totalWorkoutsCompleted += 1
            state.totalDurationSeconds += raw.durationSeconds
            state.activityCounts[raw.activity, default: 0] += 1
            state.lastWorkoutAt = max(state.lastWorkoutAt ?? raw.endedAt, raw.endedAt)
            if let hkID = raw.healthKitUUID {
                state.processedHealthKitUUIDs.insert(hkID)
            }

            let unlocked = evaluateAndRewardAchievements(state: &state, at: raw.endedAt)
            allUnlocked.append(contentsOf: unlocked)
            totalXP += workoutXP + unlocked.map(\.bonusXP).reduce(0, +)
            imported += 1
        }

        // Ensure windows exist for Strength and Cardio
        for stat in Stat.windowedStats where state.windows[stat] == nil {
            state.windows[stat] = WindowScheduler.openNewWindow(
                for: stat,
                index: 1,
                at: now,
                statProgress: state.progress(for: stat),
                config: config
            )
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

    private func applyFocusWorkout(
        _ workout: WorkoutRecord,
        profile: ActivityProfile,
        to state: inout PlayerState,
        at timestamp: Date,
        prevPlayerLevel: Int,
        prevRank: PlayerRank
    ) -> WorkoutRewardSummary {
        var focusProg = state.progress(for: .focus)
        var delta = workout.durationMinutes * profile.focusProgressPerMinute
        if let cap = profile.maxFocusProgressPerSession {
            delta = min(delta, cap)
        }

        let stressDrop = RecoveryEngine.evaluateStressDropBonus(
            startHeartRate: workout.startHeartRate,
            endHeartRate: workout.endHeartRate,
            config: config.recovery
        )
        if let stressDrop {
            delta += stressDrop.focusProgressBonus
        }

        let leveledUp = LevelCurve.advanceStatProgress(&focusProg, by: delta)
        let extraMult = workout.isBackfilled ? config.backfillXPMultiplier : 1.0
        let baseXP = (workout.durationMinutes * profile.baseXPPerMinute * extraMult).rounded()
            + (stressDrop?.xpBonus ?? 0)
        focusProg.totalXP += baseXP
        focusProg.lastTrainedAt = timestamp
        state.stats[.focus] = focusProg

        applyPlayerXP(baseXP, to: &state)
        state.totalWorkoutsCompleted += 1
        state.totalDurationSeconds += workout.durationSeconds
        state.activityCounts[workout.activity, default: 0] += 1
        state.lastWorkoutAt = max(state.lastWorkoutAt ?? timestamp, timestamp)
        updateDailyStreak(state: &state, workoutDate: timestamp)

        if let hkID = workout.healthKitUUID {
            state.processedHealthKitUUIDs.insert(hkID)
        }

        let unlocked = evaluateAndRewardAchievements(state: &state, at: timestamp)
        let finalXP = baseXP + unlocked.map(\.bonusXP).reduce(0, +)

        return WorkoutRewardSummary(
            workout: workout,
            primaryStat: .focus,
            ringProgressDelta: delta,
            totalXPGained: finalXP,
            overloadMultiplier: 1.0,
            wasInsideActiveWindow: false,
            windowLockedIn: false,
            needsFinishToLockIn: false,
            hitActivityWindowCap: false,
            statLevelUp: leveledUp,
            previousPlayerLevel: prevPlayerLevel,
            newPlayerLevel: state.playerLevel,
            previousRank: prevRank,
            newRank: state.playerRank,
            newlyUnlockedAchievements: unlocked,
            updatedWindow: nil,
            stressDropBonus: stressDrop
        )
    }

    private func emptySummary(for workout: WorkoutRecord, state: PlayerState) -> WorkoutRewardSummary {
        let stat = config.profile(for: workout.activity).primaryStat
        return WorkoutRewardSummary(
            workout: workout,
            primaryStat: stat,
            ringProgressDelta: 0,
            totalXPGained: 0,
            overloadMultiplier: 1.0,
            wasInsideActiveWindow: false,
            windowLockedIn: false,
            needsFinishToLockIn: false,
            hitActivityWindowCap: false,
            statLevelUp: nil,
            previousPlayerLevel: state.playerLevel,
            newPlayerLevel: state.playerLevel,
            previousRank: state.playerRank,
            newRank: state.playerRank,
            newlyUnlockedAchievements: [],
            updatedWindow: state.window(for: stat)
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
