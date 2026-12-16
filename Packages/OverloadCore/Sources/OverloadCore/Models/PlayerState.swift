import Foundation

/// Per-stat progression, level (1...4 or 5 Peak), banked ring progress, and progressive overload state.
public struct StatProgress: Codable, Sendable, Equatable, Hashable {
    public let stat: Stat
    /// Current stat level (`1...maxLevel`, default `1...4`, naturally unlockable to `5`).
    public var level: Int
    public var maxLevel: Int
    /// Banked progress toward the next level (`0.0..<1.0`, or `1.0` when capped at max level).
    public var lockedLevelProgress: Double
    /// Lifetime XP accumulated in this stat.
    public var totalXP: Double
    /// Progressive overload multiplier (`>= minMultiplier`, scales up as performance beats baseline).
    public var overloadFactor: Double
    /// Rolling performance baseline (EMA of recent session effort scores) used for overload & diminishing returns.
    public var rollingBaselineScore: Double
    public var consecutiveCompletedWindows: Int
    public var consecutiveMissedWindows: Int
    public var lastTrainedAt: Date?

    public init(
        stat: Stat,
        level: Int = 1,
        maxLevel: Int = 4,
        lockedLevelProgress: Double = 0,
        totalXP: Double = 0,
        overloadFactor: Double = 1.0,
        rollingBaselineScore: Double = 0,
        consecutiveCompletedWindows: Int = 0,
        consecutiveMissedWindows: Int = 0,
        lastTrainedAt: Date? = nil
    ) {
        self.stat = stat
        self.maxLevel = max(1, maxLevel)
        self.level = min(max(1, level), self.maxLevel)
        self.lockedLevelProgress = min(max(lockedLevelProgress, 0), 1.0)
        self.totalXP = max(0, totalXP)
        self.overloadFactor = max(0.35, overloadFactor)
        self.rollingBaselineScore = max(0, rollingBaselineScore)
        self.consecutiveCompletedWindows = max(0, consecutiveCompletedWindows)
        self.consecutiveMissedWindows = max(0, consecutiveMissedWindows)
        self.lastTrainedAt = lastTrainedAt
    }

    public var isAtMaxLevel: Bool {
        level >= maxLevel && lockedLevelProgress >= 0.9999
    }

    /// True when at Level 1 with zero banked progress (nothing at risk of decay yet).
    public var isUnstartedBaseline: Bool {
        level == 1 && lockedLevelProgress < 1e-4
    }

    public var levelLabel: String {
        "Level \(level)/\(maxLevel)"
    }

    public var overloadPercentDelta: Int {
        Int(((overloadFactor - 1.0) * 100.0).rounded())
    }
}

/// Overall player rank tier derived from overall Player Level.
public struct PlayerRank: Codable, Sendable, Equatable, Hashable {
    public let title: String
    public let minimumLevel: Int
    public let badgeSymbol: String

    public init(title: String, minimumLevel: Int, badgeSymbol: String) {
        self.title = title
        self.minimumLevel = minimumLevel
        self.badgeSymbol = badgeSymbol
    }
}

/// High-level readiness label shown in the app header (original Overload wording).
public enum ReadinessStatus: String, Codable, Sendable, Equatable, Hashable {
    case ready
    case recovering
    case windowClosing
    case freezeActive

    public var displayTitle: String {
        switch self {
        case .ready: "Ready"
        case .recovering: "Recovering"
        case .windowClosing: "Window Closing"
        case .freezeActive: "Rest Freeze"
        }
    }
}

/// Window completion and daily activity streak tracking.
public struct StreakState: Codable, Sendable, Equatable, Hashable {
    public var currentWindowStreak: Int
    public var longestWindowStreak: Int
    public var currentDailyStreak: Int
    public var longestDailyStreak: Int
    public var lastCompletedWindowAt: Date?
    public var lastActiveDay: Date?

    public init(
        currentWindowStreak: Int = 0,
        longestWindowStreak: Int = 0,
        currentDailyStreak: Int = 0,
        longestDailyStreak: Int = 0,
        lastCompletedWindowAt: Date? = nil,
        lastActiveDay: Date? = nil
    ) {
        self.currentWindowStreak = max(0, currentWindowStreak)
        self.longestWindowStreak = max(0, longestWindowStreak)
        self.currentDailyStreak = max(0, currentDailyStreak)
        self.longestDailyStreak = max(0, longestDailyStreak)
        self.lastCompletedWindowAt = lastCompletedWindowAt
        self.lastActiveDay = lastActiveDay
    }
}

/// Record of an unlocked achievement and when it was earned.
public struct UnlockedAchievement: Codable, Sendable, Equatable, Hashable, Identifiable {
    public let id: String
    public let unlockedAt: Date

    public init(id: String, unlockedAt: Date) {
        self.id = id
        self.unlockedAt = unlockedAt
    }
}

/// Complete serializable state of a player's Overload profile.
public struct PlayerState: Codable, Sendable, Equatable {
    public var stats: [Stat: StatProgress]
    /// Independent workout windows for `.strength` and `.cardio` (`.focus` never has a window).
    public var windows: [Stat: WorkoutWindow]
    /// Per-exercise rolling volume baselines for progressive overload on logged strength sets.
    public var exerciseBaselines: [StrengthExercise: Double]
    /// Most recent training timestamp per muscle-group split (for 48h split rotation).
    public var lastTrainedBySplit: [MuscleSplit: Date]
    /// Most recently trained muscle-group split.
    public var lastCompletedSplit: MuscleSplit?
    /// Latest HealthKit recovery biometrics snapshot (resting HR, HRV SDNN, respiratory rate, sleep).
    public var latestRecovery: RecoverySnapshot?
    /// UTC calendar day key (`YYYY-MM-DD`) when the daily Focus recovery bonus was last awarded.
    public var lastRecoveryBonusDayKey: String?
    /// Timestamp of the last completed Apple Health sync.
    public var lastHealthSyncAt: Date?
    /// Optional Rest / Injury Freeze end date that pauses window expiry and decay.
    public var freezeUntil: Date?
    /// Windows that already fired their one-time closing-soon warning (cleared once the window ends).
    public var closingWarnedWindowIDs: Set<UUID>

    public var totalXP: Double
    public var playerLevel: Int
    public var xpIntoPlayerLevel: Double
    public var xpForNextPlayerLevel: Double
    public var playerRank: PlayerRank
    public var streak: StreakState
    public var windowHistory: [WindowHistoryEntry]
    public var unlockedAchievements: [UnlockedAchievement]
    public var activityCounts: [ActivityType: Int]
    public var totalWorkoutsCompleted: Int
    public var totalSetsLogged: Int
    public var totalDurationSeconds: TimeInterval
    public var totalWindowsCompleted: Int
    public var processedHealthKitUUIDs: Set<UUID>
    public var lastWorkoutAt: Date?

    public init(
        stats: [Stat: StatProgress],
        windows: [Stat: WorkoutWindow] = [:],
        exerciseBaselines: [StrengthExercise: Double] = [:],
        lastTrainedBySplit: [MuscleSplit: Date] = [:],
        lastCompletedSplit: MuscleSplit? = nil,
        latestRecovery: RecoverySnapshot? = nil,
        lastRecoveryBonusDayKey: String? = nil,
        lastHealthSyncAt: Date? = nil,
        freezeUntil: Date? = nil,
        closingWarnedWindowIDs: Set<UUID> = [],
        totalXP: Double = 0,
        playerLevel: Int = 1,
        xpIntoPlayerLevel: Double = 0,
        xpForNextPlayerLevel: Double = 250,
        playerRank: PlayerRank,
        streak: StreakState = StreakState(),
        windowHistory: [WindowHistoryEntry] = [],
        unlockedAchievements: [UnlockedAchievement] = [],
        activityCounts: [ActivityType: Int] = [:],
        totalWorkoutsCompleted: Int = 0,
        totalSetsLogged: Int = 0,
        totalDurationSeconds: TimeInterval = 0,
        totalWindowsCompleted: Int = 0,
        processedHealthKitUUIDs: Set<UUID> = [],
        lastWorkoutAt: Date? = nil
    ) {
        self.stats = stats
        self.windows = windows
        self.exerciseBaselines = exerciseBaselines
        self.lastTrainedBySplit = lastTrainedBySplit
        self.lastCompletedSplit = lastCompletedSplit
        self.latestRecovery = latestRecovery
        self.lastRecoveryBonusDayKey = lastRecoveryBonusDayKey
        self.lastHealthSyncAt = lastHealthSyncAt
        self.freezeUntil = freezeUntil
        self.closingWarnedWindowIDs = closingWarnedWindowIDs
        self.totalXP = totalXP
        self.playerLevel = playerLevel
        self.xpIntoPlayerLevel = xpIntoPlayerLevel
        self.xpForNextPlayerLevel = xpForNextPlayerLevel
        self.playerRank = playerRank
        self.streak = streak
        self.windowHistory = windowHistory
        self.unlockedAchievements = unlockedAchievements
        self.activityCounts = activityCounts
        self.totalWorkoutsCompleted = totalWorkoutsCompleted
        self.totalSetsLogged = totalSetsLogged
        self.totalDurationSeconds = totalDurationSeconds
        self.totalWindowsCompleted = totalWindowsCompleted
        self.processedHealthKitUUIDs = processedHealthKitUUIDs
        self.lastWorkoutAt = lastWorkoutAt
    }

    private enum CodingKeys: String, CodingKey {
        case stats, windows, exerciseBaselines, lastTrainedBySplit, lastCompletedSplit
        case latestRecovery, lastRecoveryBonusDayKey, lastHealthSyncAt, freezeUntil, closingWarnedWindowIDs
        case totalXP, playerLevel, xpIntoPlayerLevel, xpForNextPlayerLevel, playerRank
        case streak, windowHistory, unlockedAchievements, activityCounts
        case totalWorkoutsCompleted, totalSetsLogged, totalDurationSeconds
        case totalWindowsCompleted, processedHealthKitUUIDs, lastWorkoutAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.stats = try c.decode([Stat: StatProgress].self, forKey: .stats)
        self.windows = try c.decodeIfPresent([Stat: WorkoutWindow].self, forKey: .windows) ?? [:]
        self.exerciseBaselines = try c.decodeIfPresent([StrengthExercise: Double].self, forKey: .exerciseBaselines) ?? [:]
        self.lastTrainedBySplit = try c.decodeIfPresent([MuscleSplit: Date].self, forKey: .lastTrainedBySplit) ?? [:]
        self.lastCompletedSplit = try c.decodeIfPresent(MuscleSplit.self, forKey: .lastCompletedSplit)
        self.latestRecovery = try c.decodeIfPresent(RecoverySnapshot.self, forKey: .latestRecovery)
        self.lastRecoveryBonusDayKey = try c.decodeIfPresent(String.self, forKey: .lastRecoveryBonusDayKey)
        self.lastHealthSyncAt = try c.decodeIfPresent(Date.self, forKey: .lastHealthSyncAt)
        self.freezeUntil = try c.decodeIfPresent(Date.self, forKey: .freezeUntil)
        self.closingWarnedWindowIDs = try c.decodeIfPresent(Set<UUID>.self, forKey: .closingWarnedWindowIDs) ?? []
        self.totalXP = try c.decodeIfPresent(Double.self, forKey: .totalXP) ?? 0
        self.playerLevel = try c.decodeIfPresent(Int.self, forKey: .playerLevel) ?? 1
        self.xpIntoPlayerLevel = try c.decodeIfPresent(Double.self, forKey: .xpIntoPlayerLevel) ?? 0
        self.xpForNextPlayerLevel = try c.decodeIfPresent(Double.self, forKey: .xpForNextPlayerLevel) ?? 250
        self.playerRank = try c.decode(PlayerRank.self, forKey: .playerRank)
        self.streak = try c.decodeIfPresent(StreakState.self, forKey: .streak) ?? StreakState()
        self.windowHistory = try c.decodeIfPresent([WindowHistoryEntry].self, forKey: .windowHistory) ?? []
        self.unlockedAchievements = try c.decodeIfPresent([UnlockedAchievement].self, forKey: .unlockedAchievements) ?? []
        self.activityCounts = try c.decodeIfPresent([ActivityType: Int].self, forKey: .activityCounts) ?? [:]
        self.totalWorkoutsCompleted = try c.decodeIfPresent(Int.self, forKey: .totalWorkoutsCompleted) ?? 0
        self.totalSetsLogged = try c.decodeIfPresent(Int.self, forKey: .totalSetsLogged) ?? 0
        self.totalDurationSeconds = try c.decodeIfPresent(TimeInterval.self, forKey: .totalDurationSeconds) ?? 0
        self.totalWindowsCompleted = try c.decodeIfPresent(Int.self, forKey: .totalWindowsCompleted) ?? 0
        self.processedHealthKitUUIDs = try c.decodeIfPresent(Set<UUID>.self, forKey: .processedHealthKitUUIDs) ?? []
        self.lastWorkoutAt = try c.decodeIfPresent(Date.self, forKey: .lastWorkoutAt)
    }

    public var playerLevelProgress: Double {
        min(max(xpIntoPlayerLevel / max(xpForNextPlayerLevel, 1), 0), 1.0)
    }

    public func progress(for stat: Stat) -> StatProgress {
        stats[stat] ?? StatProgress(stat: stat)
    }

    public func window(for stat: Stat) -> WorkoutWindow? {
        guard stat.hasWorkoutWindow else { return nil }
        return windows[stat]
    }

    public func isFrozen(at now: Date) -> Bool {
        guard let freezeUntil else { return false }
        return now < freezeUntil
    }

    public func readiness(at now: Date, config: OverloadConfig = .default) -> ReadinessStatus {
        if isFrozen(at: now) { return .freezeActive }
        for stat in Stat.windowedStats {
            if let w = windows[stat],
               w.isClosingSoon(at: now, warningThreshold: config.windowSchedule.closingWarningSeconds),
               !progress(for: stat).isUnstartedBaseline
            {
                return .windowClosing
            }
        }
        let allResting = Stat.windowedStats.allSatisfy { windows[$0]?.state.showsLockedWhiteRing == true }
        return allResting ? .recovering : .ready
    }

    /// True if the Strength or Cardio card should display the draining `Workout window` sub-card.
    /// Level 1 at 0% (unstarted baseline) with no session progress omits the decay bar until trained.
    public func shouldShowWindowCountdownBar(for stat: Stat) -> Bool {
        guard stat.hasWorkoutWindow, let w = windows[stat], w.state.isActiveForTraining else {
            return false
        }
        let prog = progress(for: stat)
        if prog.isUnstartedBaseline && w.sessionProgress < 1e-4 {
            return false
        }
        return true
    }

    public var unlockedAchievementIDs: Set<String> {
        Set(unlockedAchievements.map(\.id))
    }

    public static func fresh(config: OverloadConfig = .default, at now: Date? = nil) -> PlayerState {
        let playerEval = LevelCurve.evaluate(xp: 0, curve: config.playerLevelCurve)
        let initialStats = Dictionary(uniqueKeysWithValues: Stat.allCases.map { stat in
            (
                stat,
                StatProgress(
                    stat: stat,
                    level: 1,
                    maxLevel: config.defaultMaxStatLevel,
                    lockedLevelProgress: 0,
                    totalXP: 0,
                    overloadFactor: 1.0
                )
            )
        })

        var state = PlayerState(
            stats: initialStats,
            totalXP: 0,
            playerLevel: playerEval.level,
            xpIntoPlayerLevel: playerEval.xpIntoLevel,
            xpForNextPlayerLevel: playerEval.xpForNextLevel,
            playerRank: config.rank(forLevel: playerEval.level)
        )

        if let now {
            for stat in Stat.windowedStats {
                state.windows[stat] = WindowScheduler.openNewWindow(
                    for: stat,
                    index: 1,
                    at: now,
                    statProgress: state.progress(for: stat),
                    config: config
                )
            }
        }
        return state
    }
}
