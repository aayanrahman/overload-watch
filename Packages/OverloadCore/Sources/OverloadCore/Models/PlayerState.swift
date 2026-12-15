import Foundation

/// Per-stat progression, level, and progressive overload state.
public struct StatProgress: Codable, Sendable, Equatable, Hashable {
    public let stat: Stat
    public var totalXP: Double
    public var level: Int
    public var xpIntoLevel: Double
    public var xpForNextLevel: Double
    /// Progressive overload multiplier applied to this stat's window ring targets (>= minMultiplier).
    public var overloadFactor: Double
    /// Number of consecutive completed windows where this stat's ring was filled.
    public var consecutiveFilledWindows: Int
    public var lastTrainedAt: Date?

    public init(
        stat: Stat,
        totalXP: Double = 0,
        level: Int = 1,
        xpIntoLevel: Double = 0,
        xpForNextLevel: Double = 100,
        overloadFactor: Double = 1.0,
        consecutiveFilledWindows: Int = 0,
        lastTrainedAt: Date? = nil
    ) {
        self.stat = stat
        self.totalXP = max(0, totalXP)
        self.level = max(1, level)
        self.xpIntoLevel = max(0, xpIntoLevel)
        self.xpForNextLevel = max(1, xpForNextLevel)
        self.overloadFactor = max(0.5, overloadFactor)
        self.consecutiveFilledWindows = max(0, consecutiveFilledWindows)
        self.lastTrainedAt = lastTrainedAt
    }

    public var levelProgress: Double {
        min(max(xpIntoLevel / max(xpForNextLevel, 1), 0), 1.0)
    }

    /// Human-readable overload delta percentage, e.g. "+15%" or "-5%".
    public var overloadPercentDelta: Int {
        Int(((overloadFactor - 1.0) * 100.0).rounded())
    }
}

/// Overall player rank tier derived from Player Level.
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

/// Window completion and daily training streak tracking.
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
    public var totalXP: Double
    public var playerLevel: Int
    public var xpIntoPlayerLevel: Double
    public var xpForNextPlayerLevel: Double
    public var playerRank: PlayerRank
    public var streak: StreakState
    public var currentWindow: WorkoutWindow?
    public var windowHistory: [WindowHistoryEntry]
    public var unlockedAchievements: [UnlockedAchievement]
    public var activityCounts: [ActivityType: Int]
    public var totalWorkoutsCompleted: Int
    public var totalDurationSeconds: TimeInterval
    public var totalRingsClosed: Int
    public var totalWindowsCompleted: Int
    public var processedHealthKitUUIDs: Set<UUID>
    public var lastDecayEvaluatedAt: Date?
    public var lastWorkoutAt: Date?

    public init(
        stats: [Stat: StatProgress],
        totalXP: Double = 0,
        playerLevel: Int = 1,
        xpIntoPlayerLevel: Double = 0,
        xpForNextPlayerLevel: Double = 250,
        playerRank: PlayerRank,
        streak: StreakState = StreakState(),
        currentWindow: WorkoutWindow? = nil,
        windowHistory: [WindowHistoryEntry] = [],
        unlockedAchievements: [UnlockedAchievement] = [],
        activityCounts: [ActivityType: Int] = [:],
        totalWorkoutsCompleted: Int = 0,
        totalDurationSeconds: TimeInterval = 0,
        totalRingsClosed: Int = 0,
        totalWindowsCompleted: Int = 0,
        processedHealthKitUUIDs: Set<UUID> = [],
        lastDecayEvaluatedAt: Date? = nil,
        lastWorkoutAt: Date? = nil
    ) {
        self.stats = stats
        self.totalXP = totalXP
        self.playerLevel = playerLevel
        self.xpIntoPlayerLevel = xpIntoPlayerLevel
        self.xpForNextPlayerLevel = xpForNextPlayerLevel
        self.playerRank = playerRank
        self.streak = streak
        self.currentWindow = currentWindow
        self.windowHistory = windowHistory
        self.unlockedAchievements = unlockedAchievements
        self.activityCounts = activityCounts
        self.totalWorkoutsCompleted = totalWorkoutsCompleted
        self.totalDurationSeconds = totalDurationSeconds
        self.totalRingsClosed = totalRingsClosed
        self.totalWindowsCompleted = totalWindowsCompleted
        self.processedHealthKitUUIDs = processedHealthKitUUIDs
        self.lastDecayEvaluatedAt = lastDecayEvaluatedAt
        self.lastWorkoutAt = lastWorkoutAt
    }

    public var playerLevelProgress: Double {
        min(max(xpIntoPlayerLevel / max(xpForNextPlayerLevel, 1), 0), 1.0)
    }

    public func progress(for stat: Stat) -> StatProgress {
        stats[stat] ?? StatProgress(stat: stat)
    }

    public var unlockedAchievementIDs: Set<String> {
        Set(unlockedAchievements.map(\.id))
    }

    public static func fresh(config: OverloadConfig = .default, at now: Date? = nil) -> PlayerState {
        let statLevel = LevelCurve.evaluate(xp: 0, curve: config.statLevelCurve)
        let playerEval = LevelCurve.evaluate(xp: 0, curve: config.playerLevelCurve)
        let initialStats = Dictionary(uniqueKeysWithValues: Stat.allCases.map { stat in
            (
                stat,
                StatProgress(
                    stat: stat,
                    totalXP: 0,
                    level: statLevel.level,
                    xpIntoLevel: statLevel.xpIntoLevel,
                    xpForNextLevel: statLevel.xpForNextLevel,
                    overloadFactor: 1.0,
                    consecutiveFilledWindows: 0,
                    lastTrainedAt: nil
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
            state.currentWindow = WindowScheduler.openNewWindow(
                index: 1,
                at: now,
                stats: state.stats,
                config: config
            )
            state.lastDecayEvaluatedAt = now
        }
        return state
    }
}
