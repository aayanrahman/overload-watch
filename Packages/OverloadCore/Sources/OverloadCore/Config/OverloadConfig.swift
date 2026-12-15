import Foundation

/// Formula parameters for XP-to-level progression.
/// Level `L` requires `baseXP * pow(Double(L), exponent) + linearXP * Double(L - 1)` XP to reach `L + 1`.
public struct LevelCurveConfig: Codable, Sendable, Equatable, Hashable {
    public let baseXP: Double
    public let exponent: Double
    public let linearXP: Double
    public let maxLevel: Int

    public init(
        baseXP: Double,
        exponent: Double,
        linearXP: Double = 0,
        maxLevel: Int = 100
    ) {
        self.baseXP = max(10, baseXP)
        self.exponent = max(1.0, exponent)
        self.linearXP = max(0, linearXP)
        self.maxLevel = max(1, maxLevel)
    }
}

/// Template defining one ring (circle) spawned inside every workout window.
public struct WindowGoalTemplate: Codable, Sendable, Equatable, Hashable {
    public let id: String
    public let stat: Stat
    public let title: String
    /// Baseline effort points required at stat level 1 and overload factor 1.0.
    public let baseTargetPoints: Double

    public init(
        id: String? = nil,
        stat: Stat,
        title: String? = nil,
        baseTargetPoints: Double
    ) {
        self.id = id ?? stat.rawValue
        self.stat = stat
        self.title = title ?? stat.displayName
        self.baseTargetPoints = max(5, baseTargetPoints)
    }
}

/// Cadence and bonus configuration for workout windows and cooldowns.
public struct WindowScheduleConfig: Codable, Sendable, Equatable, Hashable {
    /// How long a workout window remains open to fill its circles (seconds).
    public let windowDurationSeconds: TimeInterval
    /// Cooldown wait after completing a window before the next window opens (seconds).
    public let cooldownAfterCompletionSeconds: TimeInterval
    /// Cooldown wait after missing a window before the next window opens (seconds).
    public let cooldownAfterMissSeconds: TimeInterval
    /// XP multiplier applied to workouts logged during an open/in-progress window.
    public let activeWindowXPMultiplier: Double
    /// XP multiplier applied to workouts logged during cooldown / off-window.
    public let offWindowXPMultiplier: Double
    /// Bonus XP awarded each time an individual circle (ring) is closed.
    public let ringCompletionBonusXP: Double
    /// Bonus XP awarded when all circles in a window are completed.
    public let windowCompletionBonusXP: Double
    /// If true, filling all circles automatically marks the window completed.
    public let autoCompleteWhenAllRingsFilled: Bool
    /// The set of circles/rings generated for each workout window.
    public let goalTemplates: [WindowGoalTemplate]

    public init(
        windowDurationSeconds: TimeInterval = 4 * 3600,
        cooldownAfterCompletionSeconds: TimeInterval = 8 * 3600,
        cooldownAfterMissSeconds: TimeInterval = 4 * 3600,
        activeWindowXPMultiplier: Double = 1.5,
        offWindowXPMultiplier: Double = 0.6,
        ringCompletionBonusXP: Double = 40,
        windowCompletionBonusXP: Double = 150,
        autoCompleteWhenAllRingsFilled: Bool = true,
        goalTemplates: [WindowGoalTemplate] = WindowScheduleConfig.defaultGoalTemplates
    ) {
        self.windowDurationSeconds = max(60, windowDurationSeconds)
        self.cooldownAfterCompletionSeconds = max(60, cooldownAfterCompletionSeconds)
        self.cooldownAfterMissSeconds = max(60, cooldownAfterMissSeconds)
        self.activeWindowXPMultiplier = max(1.0, activeWindowXPMultiplier)
        self.offWindowXPMultiplier = max(0.0, offWindowXPMultiplier)
        self.ringCompletionBonusXP = max(0, ringCompletionBonusXP)
        self.windowCompletionBonusXP = max(0, windowCompletionBonusXP)
        self.autoCompleteWhenAllRingsFilled = autoCompleteWhenAllRingsFilled
        self.goalTemplates = goalTemplates.isEmpty ? Self.defaultGoalTemplates : goalTemplates
    }

    public static let defaultGoalTemplates: [WindowGoalTemplate] = [
        WindowGoalTemplate(stat: .cardio, baseTargetPoints: 100),
        WindowGoalTemplate(stat: .endurance, baseTargetPoints: 100),
        WindowGoalTemplate(stat: .strength, baseTargetPoints: 100),
    ]
}

/// Progressive overload scaling configuration — targets ramp up as you improve.
public struct ProgressiveOverloadConfig: Codable, Sendable, Equatable, Hashable {
    /// Additional overload factor gained each time a stat's ring is filled in a completed window.
    public let stepUpPerFilledWindow: Double
    /// Additional target multiplier added per stat level above 1 (e.g. 0.03 = +3% per level).
    public let levelScalingPerLevel: Double
    /// Gentle step-down to overload factor when a window is missed.
    public let stepDownOnMissedWindow: Double
    /// Minimum overload factor floor (so targets can gently ease back during a slump).
    public let minMultiplier: Double
    /// Maximum overload factor ceiling to keep targets achievable.
    public let maxMultiplier: Double

    public init(
        stepUpPerFilledWindow: Double = 0.05,
        levelScalingPerLevel: Double = 0.03,
        stepDownOnMissedWindow: Double = 0.04,
        minMultiplier: Double = 0.75,
        maxMultiplier: Double = 2.50
    ) {
        self.stepUpPerFilledWindow = max(0, stepUpPerFilledWindow)
        self.levelScalingPerLevel = max(0, levelScalingPerLevel)
        self.stepDownOnMissedWindow = max(0, stepDownOnMissedWindow)
        self.minMultiplier = max(0.5, minMultiplier)
        self.maxMultiplier = max(self.minMultiplier, maxMultiplier)
    }
}

/// Gentle inactivity decay configuration.
public struct DecayConfig: Codable, Sendable, Equatable, Hashable {
    /// Hours of inactivity after the last workout on a stat before gentle decay begins.
    public let gracePeriodHours: Double
    /// Fraction of current level's XP requirement decayed per 24 hours past grace period (e.g. 0.04 = 4%/day).
    public let dailyXPLossFractionOfLevel: Double
    /// Reduction in overloadFactor per 24 hours past grace period (so targets ease back gently).
    public let dailyOverloadStepDown: Double
    /// If false, XP decay floors at the start of the stat's current level (never demotes earned levels).
    public let canDemoteStatLevel: Bool

    public init(
        gracePeriodHours: Double = 48,
        dailyXPLossFractionOfLevel: Double = 0.04,
        dailyOverloadStepDown: Double = 0.03,
        canDemoteStatLevel: Bool = false
    ) {
        self.gracePeriodHours = max(0, gracePeriodHours)
        self.dailyXPLossFractionOfLevel = min(max(0, dailyXPLossFractionOfLevel), 0.5)
        self.dailyOverloadStepDown = max(0, dailyOverloadStepDown)
        self.canDemoteStatLevel = canDemoteStatLevel
    }
}

/// Streak bonus configuration.
public struct StreakConfig: Codable, Sendable, Equatable, Hashable {
    /// Extra XP multiplier added per consecutive completed window (e.g. 0.05 = +5% per streak).
    public let xpBonusPerWindowStreak: Double
    /// Maximum streak XP bonus (e.g. 0.50 = +50% cap).
    public let maxStreakXPBonus: Double

    public init(
        xpBonusPerWindowStreak: Double = 0.05,
        maxStreakXPBonus: Double = 0.50
    ) {
        self.xpBonusPerWindowStreak = max(0, xpBonusPerWindowStreak)
        self.maxStreakXPBonus = max(0, maxStreakXPBonus)
    }

    public func xpMultiplier(forWindowStreak streak: Int) -> Double {
        let bonus = min(Double(max(0, streak)) * xpBonusPerWindowStreak, maxStreakXPBonus)
        return 1.0 + bonus
    }
}

/// Criteria for data-driven achievement unlocks.
public enum AchievementCriteria: Codable, Sendable, Equatable, Hashable {
    case workoutsCompleted(count: Int)
    case ringsClosed(count: Int)
    case windowsCompleted(count: Int)
    case windowStreak(count: Int)
    case statLevel(stat: Stat, level: Int)
    case playerLevel(level: Int)
    case activityCount(activity: ActivityType, count: Int)
    case overloadFactorReached(factor: Double)
    case allActivitiesSampled
}

/// Data-driven achievement and unlock definition.
public struct AchievementDefinition: Codable, Sendable, Equatable, Hashable, Identifiable {
    public let id: String
    public let title: String
    public let subtitle: String
    public let symbolName: String
    public let rewardTitle: String?
    public let bonusXP: Double
    public let criteria: AchievementCriteria

    public init(
        id: String,
        title: String,
        subtitle: String,
        symbolName: String,
        rewardTitle: String? = nil,
        bonusXP: Double = 0,
        criteria: AchievementCriteria
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.symbolName = symbolName
        self.rewardTitle = rewardTitle
        self.bonusXP = max(0, bonusXP)
        self.criteria = criteria
    }
}

/// Root data-driven configuration for the entire Overload engine.
/// Retune values here (or decode from JSON) once docs/DESIGN-SPEC.md lands.
public struct OverloadConfig: Codable, Sendable, Equatable {
    public let schemaVersion: Int
    public let statLevelCurve: LevelCurveConfig
    public let playerLevelCurve: LevelCurveConfig
    public let ranks: [PlayerRank]
    public let activityProfiles: [ActivityType: ActivityProfile]
    public let windowSchedule: WindowScheduleConfig
    public let progressiveOverload: ProgressiveOverloadConfig
    public let decay: DecayConfig
    public let streak: StreakConfig
    public let achievements: [AchievementDefinition]
    /// Heart rate baseline for intensity bonus scaling (BPM).
    public let heartRateIntensityFloor: Double
    /// Heart rate ceiling for maximum intensity bonus scaling (BPM).
    public let heartRateIntensityCeiling: Double
    /// Maximum heart-rate intensity multiplier bonus (e.g., 0.35 = up to +35% XP/ring fill).
    public let maxHeartRateIntensityBonus: Double
    /// Multiplier applied to historical workouts imported from HealthKit backfill.
    public let backfillXPMultiplier: Double

    public init(
        schemaVersion: Int = 1,
        statLevelCurve: LevelCurveConfig,
        playerLevelCurve: LevelCurveConfig,
        ranks: [PlayerRank],
        activityProfiles: [ActivityType: ActivityProfile],
        windowSchedule: WindowScheduleConfig,
        progressiveOverload: ProgressiveOverloadConfig,
        decay: DecayConfig,
        streak: StreakConfig,
        achievements: [AchievementDefinition],
        heartRateIntensityFloor: Double = 115,
        heartRateIntensityCeiling: Double = 175,
        maxHeartRateIntensityBonus: Double = 0.35,
        backfillXPMultiplier: Double = 1.0
    ) {
        self.schemaVersion = schemaVersion
        self.statLevelCurve = statLevelCurve
        self.playerLevelCurve = playerLevelCurve
        self.ranks = ranks.sorted { $0.minimumLevel < $1.minimumLevel }
        self.activityProfiles = activityProfiles
        self.windowSchedule = windowSchedule
        self.progressiveOverload = progressiveOverload
        self.decay = decay
        self.streak = streak
        self.achievements = achievements
        self.heartRateIntensityFloor = heartRateIntensityFloor
        self.heartRateIntensityCeiling = max(heartRateIntensityFloor + 1, heartRateIntensityCeiling)
        self.maxHeartRateIntensityBonus = max(0, maxHeartRateIntensityBonus)
        self.backfillXPMultiplier = max(0, backfillXPMultiplier)
    }

    public func profile(for activity: ActivityType) -> ActivityProfile {
        if let profile = activityProfiles[activity] {
            return profile
        }
        return Self.defaultActivityProfiles[activity] ?? ActivityProfile(
            activity: activity,
            statWeights: [.cardio: 0.34, .endurance: 0.33, .strength: 0.33],
            baseXPPerMinute: 10,
            baseRingPointsPerMinute: 4,
            xpPerKilocalorie: 0.2,
            xpPerKilometer: 0
        )
    }

    public func rank(forLevel level: Int) -> PlayerRank {
        let sorted = ranks.sorted { $0.minimumLevel < $1.minimumLevel }
        return sorted.last(where: { level >= $0.minimumLevel })
            ?? sorted.first
            ?? PlayerRank(title: "Rookie", minimumLevel: 1, badgeSymbol: "shield.fill")
    }

    public func intensityMultiplier(averageHeartRate: Double?) -> Double {
        guard let hr = averageHeartRate, hr > heartRateIntensityFloor else {
            return 1.0
        }
        let span = heartRateIntensityCeiling - heartRateIntensityFloor
        let normalized = min(max((hr - heartRateIntensityFloor) / span, 0), 1.0)
        return 1.0 + normalized * maxHeartRateIntensityBonus
    }

    public static func decodeJSON(_ data: Data) throws -> OverloadConfig {
        try JSONDecoder().decode(OverloadConfig.self, from: data)
    }

    public func encodeJSON() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(self)
    }

    // MARK: - Default V1 Tuning Preset

    public static let `default` = OverloadConfig(
        schemaVersion: 1,
        statLevelCurve: LevelCurveConfig(baseXP: 120, exponent: 1.35, linearXP: 35, maxLevel: 100),
        playerLevelCurve: LevelCurveConfig(baseXP: 250, exponent: 1.40, linearXP: 75, maxLevel: 100),
        ranks: defaultRanks,
        activityProfiles: defaultActivityProfiles,
        windowSchedule: WindowScheduleConfig(),
        progressiveOverload: ProgressiveOverloadConfig(),
        decay: DecayConfig(),
        streak: StreakConfig(),
        achievements: defaultAchievements
    )

    public static let defaultRanks: [PlayerRank] = [
        PlayerRank(title: "Rookie", minimumLevel: 1, badgeSymbol: "shield.fill"),
        PlayerRank(title: "Contender", minimumLevel: 5, badgeSymbol: "flame.fill"),
        PlayerRank(title: "Hustler", minimumLevel: 10, badgeSymbol: "bolt.shield.fill"),
        PlayerRank(title: "Grinder", minimumLevel: 18, badgeSymbol: "figure.strengthtraining.functional"),
        PlayerRank(title: "Heavyweight", minimumLevel: 28, badgeSymbol: "trophy.fill"),
        PlayerRank(title: "Apex", minimumLevel: 42, badgeSymbol: "crown.fill"),
        PlayerRank(title: "Overlord", minimumLevel: 60, badgeSymbol: "star.circle.fill"),
    ]

    public static let defaultActivityProfiles: [ActivityType: ActivityProfile] = [
        .running: ActivityProfile(
            activity: .running,
            statWeights: [.cardio: 0.60, .endurance: 0.35, .strength: 0.05],
            baseXPPerMinute: 12,
            baseRingPointsPerMinute: 6.5,
            xpPerKilocalorie: 0.25,
            xpPerKilometer: 18
        ),
        .walking: ActivityProfile(
            activity: .walking,
            statWeights: [.endurance: 0.60, .cardio: 0.35, .strength: 0.05],
            baseXPPerMinute: 7,
            baseRingPointsPerMinute: 4.5,
            xpPerKilocalorie: 0.20,
            xpPerKilometer: 12
        ),
        .cycling: ActivityProfile(
            activity: .cycling,
            statWeights: [.cardio: 0.45, .endurance: 0.35, .strength: 0.20],
            baseXPPerMinute: 11,
            baseRingPointsPerMinute: 6.0,
            xpPerKilocalorie: 0.22,
            xpPerKilometer: 7
        ),
        .swimming: ActivityProfile(
            activity: .swimming,
            statWeights: [.endurance: 0.45, .cardio: 0.35, .strength: 0.20],
            baseXPPerMinute: 13,
            baseRingPointsPerMinute: 7.0,
            xpPerKilocalorie: 0.28,
            xpPerKilometer: 45
        ),
        .boxing: ActivityProfile(
            activity: .boxing,
            statWeights: [.cardio: 0.45, .strength: 0.35, .endurance: 0.20],
            baseXPPerMinute: 14,
            baseRingPointsPerMinute: 7.5,
            xpPerKilocalorie: 0.30,
            xpPerKilometer: 0
        ),
        .strengthTraining: ActivityProfile(
            activity: .strengthTraining,
            statWeights: [.strength: 0.70, .endurance: 0.20, .cardio: 0.10],
            baseXPPerMinute: 11,
            baseRingPointsPerMinute: 6.5,
            xpPerKilocalorie: 0.25,
            xpPerKilometer: 0
        ),
    ]

    public static let defaultAchievements: [AchievementDefinition] = [
        AchievementDefinition(
            id: "first_blood",
            title: "First Rep",
            subtitle: "Complete your first workout in Overload",
            symbolName: "bolt.fill",
            rewardTitle: "Initiated",
            bonusXP: 50,
            criteria: .workoutsCompleted(count: 1)
        ),
        AchievementDefinition(
            id: "first_ring",
            title: "Ring Closer",
            subtitle: "Fill your first stat circle inside a workout window",
            symbolName: "circle.inset.filled",
            rewardTitle: "Closer",
            bonusXP: 60,
            criteria: .ringsClosed(count: 1)
        ),
        AchievementDefinition(
            id: "full_sweep",
            title: "Full Sweep",
            subtitle: "Fill all three stat circles to clear a workout window",
            symbolName: "target",
            rewardTitle: "Sweeper",
            bonusXP: 120,
            criteria: .windowsCompleted(count: 1)
        ),
        AchievementDefinition(
            id: "streak_3",
            title: "Locked In",
            subtitle: "Clear 3 workout windows in a row",
            symbolName: "flame.fill",
            rewardTitle: "Dialed",
            bonusXP: 180,
            criteria: .windowStreak(count: 3)
        ),
        AchievementDefinition(
            id: "streak_7",
            title: "Unstoppable",
            subtitle: "Clear 7 workout windows in a row",
            symbolName: "flame.circle.fill",
            rewardTitle: "Relentless",
            bonusXP: 400,
            criteria: .windowStreak(count: 7)
        ),
        AchievementDefinition(
            id: "cardio_lv5",
            title: "Redline Engine",
            subtitle: "Reach Cardio Level 5",
            symbolName: "bolt.heart.fill",
            bonusXP: 150,
            criteria: .statLevel(stat: .cardio, level: 5)
        ),
        AchievementDefinition(
            id: "endurance_lv5",
            title: "Iron Lungs",
            subtitle: "Reach Endurance Level 5",
            symbolName: "lungs.fill",
            bonusXP: 150,
            criteria: .statLevel(stat: .endurance, level: 5)
        ),
        AchievementDefinition(
            id: "strength_lv5",
            title: "Heavy Metal",
            subtitle: "Reach Strength Level 5",
            symbolName: "dumbbell.fill",
            bonusXP: 150,
            criteria: .statLevel(stat: .strength, level: 5)
        ),
        AchievementDefinition(
            id: "player_lv10",
            title: "Hustler Status",
            subtitle: "Reach overall Player Level 10",
            symbolName: "crown.fill",
            rewardTitle: "Hustler",
            bonusXP: 300,
            criteria: .playerLevel(level: 10)
        ),
        AchievementDefinition(
            id: "boxing_5",
            title: "Prize Fighter",
            subtitle: "Log 5 Boxing sessions",
            symbolName: "figure.boxing",
            bonusXP: 150,
            criteria: .activityCount(activity: .boxing, count: 5)
        ),
        AchievementDefinition(
            id: "all_rounder",
            title: "Hybrid Athlete",
            subtitle: "Log at least one session in every activity",
            symbolName: "star.circle.fill",
            rewardTitle: "Hybrid",
            bonusXP: 350,
            criteria: .allActivitiesSampled
        ),
        AchievementDefinition(
            id: "overload_surge",
            title: "Overload Surge",
            subtitle: "Push any stat's progressive overload multiplier to 1.25x",
            symbolName: "arrow.up.right.circle.fill",
            rewardTitle: "Overloaded",
            bonusXP: 250,
            criteria: .overloadFactorReached(factor: 1.25)
        ),
    ]
}
