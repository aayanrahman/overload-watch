import Foundation
import OverloadCore

/// Deterministic demo scenes launched via `-overload-demo-scene <id>` (or `OVERLOAD_DEMO_SCENE`)
/// for simulator screenshot capture and visual verification without touching user data or HealthKit.
public enum DemoScene: String, Sendable, CaseIterable {
    /// Watch Home: Strength open window (target band + white tick + draining bar), Cardio in rest cooldown, Focus permanent.
    case watchOpen = "watch-open"
    /// Watch Strength detail: in-progress partial fill inside the 33.3% slice + early-exit lock-in prompt.
    case watchInProgress = "watch-in-progress"
    /// Watch Cardio detail: completed resting white ring (#F2F4F8) + gray "Session complete. Rest and recover." card.
    case watchRest = "watch-rest"
    /// Watch Focus detail: permanent lavender (#B799FF) ring, eye icon, no window or cooldown.
    case watchFocus = "watch-focus"

    /// iPhone Companion Profile: Strength window open, Cardio completed/white rest state, Focus permanent.
    case companionOpenRest = "companion-open-rest"
    /// iPhone Companion Profile: Strength in-progress warning, Cardio closing-soon warning, Focus permanent.
    case companionInProgress = "companion-in-progress"
    /// iPhone Companion History: Swift Charts stat progression bars, window history, and session log.
    case companionHistory = "companion-history"

    public static var current: DemoScene? {
        let args = ProcessInfo.processInfo.arguments
        if let idx = args.firstIndex(of: "-overload-demo-scene"), idx + 1 < args.count {
            return DemoScene(rawValue: args[idx + 1])
        }
        if let env = ProcessInfo.processInfo.environment["OVERLOAD_DEMO_SCENE"] {
            return DemoScene(rawValue: env)
        }
        return nil
    }

    /// When non-nil on watchOS, launches directly into that stat's detail view for crisp single-state capture.
    public var watchDetailStat: Stat? {
        switch self {
        case .watchInProgress: .strength
        case .watchRest: .cardio
        case .watchFocus: .focus
        default: nil
        }
    }

    /// Initial tab index for iPhone Companion (`0` = Profile, `1` = History, `2` = Unlocks).
    public var companionInitialTab: Int {
        switch self {
        case .companionHistory: 1
        default: 0
        }
    }

    public func makePlayerState(config: OverloadConfig = .default, at now: Date = .now) -> PlayerState {
        let oneThird = 1.0 / 3.0
        let openDuration = config.windowSchedule.windowDurationSeconds
        let cooldownDuration = config.windowSchedule.cooldownAfterCompletionSeconds

        let strengthProgress = StatProgress(
            stat: .strength,
            level: 2,
            maxLevel: config.defaultMaxStatLevel,
            lockedLevelProgress: oneThird,
            totalXP: 820,
            overloadFactor: 1.08,
            rollingBaselineScore: 185,
            consecutiveCompletedWindows: 4,
            lastTrainedAt: now.addingTimeInterval(-3600 * 18)
        )

        let cardioProgress = StatProgress(
            stat: .cardio,
            level: 2,
            maxLevel: config.defaultMaxStatLevel,
            lockedLevelProgress: oneThird * 2.0,
            totalXP: 960,
            overloadFactor: 1.12,
            rollingBaselineScore: 210,
            consecutiveCompletedWindows: 5,
            lastTrainedAt: now.addingTimeInterval(-3600 * 2)
        )

        let focusProgress = StatProgress(
            stat: .focus,
            level: 3,
            maxLevel: config.defaultMaxStatLevel,
            lockedLevelProgress: 0.58,
            totalXP: 1140,
            overloadFactor: 1.0,
            rollingBaselineScore: 120,
            consecutiveCompletedWindows: 0,
            lastTrainedAt: now.addingTimeInterval(-3600 * 6)
        )

        let strengthWindow: WorkoutWindow
        let cardioWindow: WorkoutWindow

        switch self {
        case .watchOpen, .companionOpenRest, .watchRest, .watchFocus, .companionHistory:
            // Strength: Open window (~68% time remaining), earned 33.3%, target band 33.3% -> 66.7% + white tick
            let strOpened = now.addingTimeInterval(-openDuration * 0.32)
            let strExpires = strOpened.addingTimeInterval(openDuration)
            strengthWindow = WorkoutWindow(
                stat: .strength,
                index: 5,
                openedAt: strOpened,
                expiresAt: strExpires,
                cooldownEndsAt: strExpires.addingTimeInterval(cooldownDuration),
                state: .open,
                lockedStartProgress: oneThird,
                windowCap: oneThird,
                sessionProgress: 0
            )

            // Cardio: Completed / Resting white ring (#F2F4F8) with gray "Session complete. Rest and recover." card
            let crdCompleted = now.addingTimeInterval(-3600 * 2)
            let crdOpened = crdCompleted.addingTimeInterval(-3600 * 5)
            cardioWindow = WorkoutWindow(
                stat: .cardio,
                index: 6,
                openedAt: crdOpened,
                expiresAt: crdOpened.addingTimeInterval(openDuration),
                cooldownStartedAt: crdCompleted,
                cooldownEndsAt: crdCompleted.addingTimeInterval(cooldownDuration),
                completedAt: crdCompleted,
                state: .cooldown,
                lockedStartProgress: oneThird,
                windowCap: oneThird,
                sessionProgress: oneThird
            )

        case .watchInProgress, .companionInProgress:
            // Strength: In progress — 19% logged inside the 33.3% slice, approaching the white tick at 66.7%
            let strOpened = now.addingTimeInterval(-openDuration * 0.45)
            let strExpires = strOpened.addingTimeInterval(openDuration)
            strengthWindow = WorkoutWindow(
                stat: .strength,
                index: 5,
                openedAt: strOpened,
                expiresAt: strExpires,
                cooldownEndsAt: strExpires.addingTimeInterval(cooldownDuration),
                state: .inProgress,
                lockedStartProgress: oneThird,
                windowCap: oneThird,
                sessionProgress: 0.19,
                lockedExercises: [.benchPress, .squat]
            )

            // Cardio: Window closing soon (~3h left, inside 8h warning threshold)
            let crdExpires = now.addingTimeInterval(3600 * 3)
            let crdOpened = crdExpires.addingTimeInterval(-openDuration)
            cardioWindow = WorkoutWindow(
                stat: .cardio,
                index: 6,
                openedAt: crdOpened,
                expiresAt: crdExpires,
                cooldownEndsAt: crdExpires.addingTimeInterval(cooldownDuration),
                state: .open,
                lockedStartProgress: oneThird * 2.0,
                windowCap: oneThird,
                sessionProgress: 0
            )
        }

        let history: [WindowHistoryEntry] = [
            WindowHistoryEntry(
                id: UUID(),
                stat: .strength,
                index: 3,
                openedAt: now.addingTimeInterval(-86_400 * 5),
                closedAt: now.addingTimeInterval(-86_400 * 4.5),
                finalState: .completed,
                sliceCompletion: 1.0
            ),
            WindowHistoryEntry(
                id: UUID(),
                stat: .cardio,
                index: 4,
                openedAt: now.addingTimeInterval(-86_400 * 4),
                closedAt: now.addingTimeInterval(-86_400 * 3.4),
                finalState: .completed,
                sliceCompletion: 1.0
            ),
            WindowHistoryEntry(
                id: UUID(),
                stat: .strength,
                index: 4,
                openedAt: now.addingTimeInterval(-86_400 * 2.5),
                closedAt: now.addingTimeInterval(-86_400 * 2.0),
                finalState: .completed,
                sliceCompletion: 1.0
            ),
            WindowHistoryEntry(
                id: UUID(),
                stat: .cardio,
                index: 5,
                openedAt: now.addingTimeInterval(-86_400 * 1.4),
                closedAt: now.addingTimeInterval(-3600 * 2),
                finalState: .completed,
                sliceCompletion: 1.0
            ),
        ]

        let totalXP = 2920.0
        let playerEval = LevelCurve.evaluate(xp: totalXP, curve: config.playerLevelCurve)

        let seededRecovery = RecoverySnapshot(
            restingHeartRateBPM: 56,
            restingHeartRateBaselineBPM: 59,
            hrvSDNNMilliseconds: 64,
            hrvBaselineMilliseconds: 55,
            respiratoryRateBrPM: 13.8,
            sleepHoursLastNight: 7.6,
            sampledAt: now.addingTimeInterval(-300)
        )

        return PlayerState(
            stats: [
                .strength: strengthProgress,
                .cardio: cardioProgress,
                .focus: focusProgress,
            ],
            windows: [
                .strength: strengthWindow,
                .cardio: cardioWindow,
            ],
            lastTrainedBySplit: [
                .pull: now.addingTimeInterval(-26 * 3600),
                .legs: now.addingTimeInterval(-72 * 3600),
                .core: now.addingTimeInterval(-96 * 3600),
            ],
            lastCompletedSplit: .pull,
            latestRecovery: seededRecovery,
            lastRecoveryBonusDayKey: RecoveryEngine.utcDayKey(for: now),
            lastHealthSyncAt: now.addingTimeInterval(-240),
            totalXP: totalXP,
            playerLevel: playerEval.level,
            xpIntoPlayerLevel: playerEval.xpIntoLevel,
            xpForNextPlayerLevel: playerEval.xpForNextLevel,
            playerRank: config.rank(forLevel: playerEval.level),
            streak: StreakState(
                currentWindowStreak: 5,
                longestWindowStreak: 7,
                currentDailyStreak: 6,
                longestDailyStreak: 9,
                lastCompletedWindowAt: now.addingTimeInterval(-3600 * 2),
                lastActiveDay: now
            ),
            windowHistory: history,
            unlockedAchievements: [
                UnlockedAchievement(id: "first_session", unlockedAt: now.addingTimeInterval(-86_400 * 10)),
                UnlockedAchievement(id: "first_window", unlockedAt: now.addingTimeInterval(-86_400 * 9)),
                UnlockedAchievement(id: "window_streak_5", unlockedAt: now.addingTimeInterval(-3600 * 2)),
            ],
            activityCounts: [
                .running: 6,
                .strengthTraining: 8,
                .boxing: 2,
                .meditation: 5,
            ],
            totalWorkoutsCompleted: 21,
            totalSetsLogged: 42,
            totalDurationSeconds: 28_400,
            totalWindowsCompleted: 9,
            lastWorkoutAt: now.addingTimeInterval(-3600 * 2)
        )
    }

    public func makeDemoWorkouts(at now: Date = .now) -> [PersistedWorkout] {
        [
            PersistedWorkout(
                workoutID: UUID(),
                activityRaw: ActivityType.running.rawValue,
                primaryStatRaw: Stat.cardio.rawValue,
                startedAt: now.addingTimeInterval(-3600 * 2.5),
                endedAt: now.addingTimeInterval(-3600 * 2.0),
                activeCalories: 365,
                distanceMeters: 5200,
                averageHeartRate: 162,
                ringProgressDelta: 0.333,
                totalXPGained: 280,
                overloadMultiplier: 1.12,
                windowLockedIn: true,
                isBackfilled: false
            ),
            PersistedWorkout(
                workoutID: UUID(),
                activityRaw: ActivityType.meditation.rawValue,
                primaryStatRaw: Stat.focus.rawValue,
                startedAt: now.addingTimeInterval(-3600 * 6.3),
                endedAt: now.addingTimeInterval(-3600 * 6.0),
                activeCalories: 18,
                distanceMeters: 0,
                averageHeartRate: nil,
                ringProgressDelta: 0.216,
                totalXPGained: 145,
                overloadMultiplier: 1.0,
                windowLockedIn: false,
                isBackfilled: false
            ),
            PersistedWorkout(
                workoutID: UUID(),
                activityRaw: ActivityType.strengthTraining.rawValue,
                primaryStatRaw: Stat.strength.rawValue,
                startedAt: now.addingTimeInterval(-86_400 * 1.1),
                endedAt: now.addingTimeInterval(-86_400 * 1.04),
                activeCalories: 295,
                distanceMeters: 0,
                averageHeartRate: 134,
                ringProgressDelta: 0.333,
                totalXPGained: 265,
                overloadMultiplier: 1.08,
                windowLockedIn: true,
                isBackfilled: false
            ),
            PersistedWorkout(
                workoutID: UUID(),
                activityRaw: ActivityType.boxing.rawValue,
                primaryStatRaw: Stat.cardio.rawValue,
                startedAt: now.addingTimeInterval(-86_400 * 2.2),
                endedAt: now.addingTimeInterval(-86_400 * 2.15),
                activeCalories: 310,
                distanceMeters: 0,
                averageHeartRate: 158,
                ringProgressDelta: 0.167,
                totalXPGained: 190,
                overloadMultiplier: 1.04,
                windowLockedIn: false,
                isBackfilled: true
            ),
        ]
    }
}
