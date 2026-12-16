import Foundation

/// Formula parameters for overall Player Level XP progression.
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

/// Cadence, slice cap, cooldown, and recovery shortcut parameters for independent stat windows.
public struct WindowScheduleConfig: Codable, Sendable, Equatable, Hashable {
    /// Maximum fraction of a level earnable per workout window (default 1/3 ≈ 0.3334 -> 3 windows = +1 level).
    public let windowProgressCap: Double
    /// How long an open workout window remains open before expiring (default 48h real time).
    public let windowDurationSeconds: TimeInterval
    /// Remaining time threshold that triggers the "Window closing soon..." warning (default 8h).
    public let closingWarningSeconds: TimeInterval
    /// Standard cooldown after crossing the white tick (default 24h / ~1 day real time, configurable).
    public let cooldownAfterCompletionSeconds: TimeInterval
    /// Cooldown reduction fraction when logging optional protein/recovery shortcut (e.g., 0.50 = 50% shorter).
    public let proteinRecoveryReductionFraction: Double
    /// Safety floor so recovery shortcuts never reduce cooldown below a healthy rest minimum (default 12h).
    public let minimumCooldownFloorSeconds: TimeInterval
    /// XP bonus multiplier applied to workouts logged inside an open/in-progress window.
    public let activeWindowXPMultiplier: Double
    /// Bonus overall Player XP awarded when locking in a window by crossing the white tick.
    public let windowLockInBonusXP: Double
    /// Number of distinct strength exercises (~3) needed at standard overload to fill a 33.3% Strength slice.
    public let distinctStrengthExercisesPerWindow: Int

    public init(
        windowProgressCap: Double = 1.0 / 3.0,
        windowDurationSeconds: TimeInterval = 48 * 3600,
        closingWarningSeconds: TimeInterval = 8 * 3600,
        cooldownAfterCompletionSeconds: TimeInterval = 24 * 3600,
        proteinRecoveryReductionFraction: Double = 0.50,
        minimumCooldownFloorSeconds: TimeInterval = 12 * 3600,
        activeWindowXPMultiplier: Double = 1.5,
        windowLockInBonusXP: Double = 150,
        distinctStrengthExercisesPerWindow: Int = 3
    ) {
        self.windowProgressCap = min(max(windowProgressCap, 0.10), 1.0)
        self.windowDurationSeconds = max(60, windowDurationSeconds)
        self.closingWarningSeconds = min(max(0, closingWarningSeconds), self.windowDurationSeconds)
        self.cooldownAfterCompletionSeconds = max(60, cooldownAfterCompletionSeconds)
        self.proteinRecoveryReductionFraction = min(max(proteinRecoveryReductionFraction, 0), 0.75)
        self.minimumCooldownFloorSeconds = min(max(0, minimumCooldownFloorSeconds), self.cooldownAfterCompletionSeconds)
        self.activeWindowXPMultiplier = max(1.0, activeWindowXPMultiplier)
        self.windowLockInBonusXP = max(0, windowLockInBonusXP)
        self.distinctStrengthExercisesPerWindow = max(1, distinctStrengthExercisesPerWindow)
    }
}

extension WindowScheduleConfig {
    /// Filming demo timing skips the 60-second product floors so scenes can run a 10-second cooldown.
    init(filmingDemoTimingFrom base: WindowScheduleConfig, windowDurationSeconds: TimeInterval, cooldownSeconds: TimeInterval, closingWarningSeconds: TimeInterval) {
        self.windowProgressCap = base.windowProgressCap
        self.windowDurationSeconds = windowDurationSeconds
        self.closingWarningSeconds = min(max(0, closingWarningSeconds), windowDurationSeconds)
        self.cooldownAfterCompletionSeconds = cooldownSeconds
        self.proteinRecoveryReductionFraction = base.proteinRecoveryReductionFraction
        self.minimumCooldownFloorSeconds = min(base.minimumCooldownFloorSeconds, cooldownSeconds)
        self.activeWindowXPMultiplier = base.activeWindowXPMultiplier
        self.windowLockInBonusXP = base.windowLockInBonusXP
        self.distinctStrengthExercisesPerWindow = base.distinctStrengthExercisesPerWindow
    }
}

/// Progressive overload and diminishing-returns scaling configuration.
public struct ProgressiveOverloadConfig: Codable, Sendable, Equatable, Hashable {
    /// Additional target effort required per stat level above 1 (e.g. 0.22 = +22% per level).
    public let targetScalingPerLevel: Double
    /// Ratio threshold above rolling baseline that qualifies as progressive overload PR (default 1.05).
    public let prThresholdRatio: Double
    /// Ratio threshold below rolling baseline where diminishing returns kick in (default 0.85).
    public let underloadThresholdRatio: Double
    /// Minimum multiplier applied to severely under-leveled workouts (default 0.35).
    public let minOverloadMultiplier: Double
    /// Maximum multiplier rewarding progressive overload PRs (closes the ring faster, default 1.25).
    public let maxOverloadMultiplier: Double
    /// EMA smoothing factor for updating rolling performance baseline (default 0.30).
    public let baselineSmoothingAlpha: Double

    public init(
        targetScalingPerLevel: Double = 0.22,
        prThresholdRatio: Double = 1.05,
        underloadThresholdRatio: Double = 0.85,
        minOverloadMultiplier: Double = 0.35,
        maxOverloadMultiplier: Double = 1.25,
        baselineSmoothingAlpha: Double = 0.30
    ) {
        self.targetScalingPerLevel = max(0, targetScalingPerLevel)
        self.prThresholdRatio = max(1.0, prThresholdRatio)
        self.underloadThresholdRatio = min(max(0.2, underloadThresholdRatio), 1.0)
        self.minOverloadMultiplier = min(max(0.1, minOverloadMultiplier), 1.0)
        self.maxOverloadMultiplier = max(1.0, maxOverloadMultiplier)
        self.baselineSmoothingAlpha = min(max(0.05, baselineSmoothingAlpha), 1.0)
    }

    public func levelDifficultyMultiplier(forLevel level: Int) -> Double {
        1.0 + Double(max(0, level - 1)) * targetScalingPerLevel
    }
}

/// Missed-window decay configuration (supports dropping a stat level).
public struct DecayConfig: Codable, Sendable, Equatable, Hashable {
    /// Consecutive missed windows required before deducting a decay step (1 = immediate on first miss; 2 = 1 grace window).
    public let missedWindowsBeforeDecay: Int
    /// Fraction of a level lost per decay step (default 1/3 ≈ 0.3334, matching one window slice).
    public let progressLostPerDecayStep: Double
    /// Whether decay can drop the stat below its current level threshold ("You lost a level").
    public let canDemoteStatLevel: Bool
    /// Gentle step-down to rolling baseline on decay so returning feels achievable.
    public let baselineEaseFractionOnDecay: Double

    public init(
        missedWindowsBeforeDecay: Int = 1,
        progressLostPerDecayStep: Double = 1.0 / 3.0,
        canDemoteStatLevel: Bool = true,
        baselineEaseFractionOnDecay: Double = 0.08
    ) {
        self.missedWindowsBeforeDecay = max(1, missedWindowsBeforeDecay)
        self.progressLostPerDecayStep = min(max(0.05, progressLostPerDecayStep), 1.0)
        self.canDemoteStatLevel = canDemoteStatLevel
        self.baselineEaseFractionOnDecay = min(max(0, baselineEaseFractionOnDecay), 0.5)
    }
}

/// Streak bonus configuration for overall Player XP.
public struct StreakConfig: Codable, Sendable, Equatable, Hashable {
    public let xpBonusPerWindowStreak: Double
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
    case windowsCompleted(count: Int)
    case windowStreak(count: Int)
    case statLevel(stat: Stat, level: Int)
    case playerLevel(level: Int)
    case activityCount(activity: ActivityType, count: Int)
    case strengthSetsLogged(count: Int)
    case allCoreStatsTrained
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

/// Focus recovery baseline, daily recovery bonus, and stress-drop bonus configuration.
public struct RecoveryBonusConfig: Codable, Sendable, Equatable, Hashable {
    /// Rolling window in days for resting HR & HRV baselines (default 14 days).
    public let baselineWindowDays: Int
    /// Permanent Focus ring progress awarded once per day when RHR <= baseline or HRV > baseline.
    public let dailyRecoveryFocusBonus: Double
    /// Player & Focus XP awarded with the daily recovery bonus.
    public let dailyRecoveryXPBonus: Double
    /// Minimum HR drop (BPM) during a Focus session to qualify for the stress-drop bonus.
    public let minimumStressDropBPM: Double
    /// Maximum extra Focus ring progress from a session stress-drop bonus.
    public let maxStressDropFocusBonus: Double
    /// Maximum extra XP from a session stress-drop bonus.
    public let maxStressDropXPBonus: Double
    /// Default estimated max heart rate (BPM) used for HR Zone 2+ Cardio scoring.
    public let estimatedMaxHeartRate: Double

    public init(
        baselineWindowDays: Int = 14,
        dailyRecoveryFocusBonus: Double = 0.08,
        dailyRecoveryXPBonus: Double = 60,
        minimumStressDropBPM: Double = 3.0,
        maxStressDropFocusBonus: Double = 0.06,
        maxStressDropXPBonus: Double = 40,
        estimatedMaxHeartRate: Double = 190
    ) {
        self.baselineWindowDays = max(1, baselineWindowDays)
        self.dailyRecoveryFocusBonus = min(max(dailyRecoveryFocusBonus, 0), 0.5)
        self.dailyRecoveryXPBonus = max(0, dailyRecoveryXPBonus)
        self.minimumStressDropBPM = max(1, minimumStressDropBPM)
        self.maxStressDropFocusBonus = min(max(maxStressDropFocusBonus, 0), 0.3)
        self.maxStressDropXPBonus = max(0, maxStressDropXPBonus)
        self.estimatedMaxHeartRate = max(120, estimatedMaxHeartRate)
    }
}

/// Root data-driven configuration for the entire Overload engine.
public struct OverloadConfig: Codable, Sendable, Equatable {
    public let schemaVersion: Int
    public let defaultMaxStatLevel: Int
    public let peakMaxStatLevel: Int
    public let playerLevelCurve: LevelCurveConfig
    public let ranks: [PlayerRank]
    public let activityProfiles: [ActivityType: ActivityProfile]
    public let windowSchedule: WindowScheduleConfig
    public let progressiveOverload: ProgressiveOverloadConfig
    public let decay: DecayConfig
    public let streak: StreakConfig
    public let recovery: RecoveryBonusConfig
    public let achievements: [AchievementDefinition]
    public let heartRateIntensityFloor: Double
    public let heartRateIntensityCeiling: Double
    public let maxHeartRateIntensityBonus: Double
    public let backfillXPMultiplier: Double

    public func replacingWindowSchedule(_ schedule: WindowScheduleConfig) -> OverloadConfig {
        OverloadConfig(
            schemaVersion: schemaVersion,
            defaultMaxStatLevel: defaultMaxStatLevel,
            peakMaxStatLevel: peakMaxStatLevel,
            playerLevelCurve: playerLevelCurve,
            ranks: ranks,
            activityProfiles: activityProfiles,
            windowSchedule: schedule,
            progressiveOverload: progressiveOverload,
            decay: decay,
            streak: streak,
            recovery: recovery,
            achievements: achievements,
            heartRateIntensityFloor: heartRateIntensityFloor,
            heartRateIntensityCeiling: heartRateIntensityCeiling,
            maxHeartRateIntensityBonus: maxHeartRateIntensityBonus,
            backfillXPMultiplier: backfillXPMultiplier
        )
    }

    public init(
        schemaVersion: Int = 3,
        defaultMaxStatLevel: Int = 4,
        peakMaxStatLevel: Int = 5,
        playerLevelCurve: LevelCurveConfig,
        ranks: [PlayerRank],
        activityProfiles: [ActivityType: ActivityProfile],
        windowSchedule: WindowScheduleConfig,
        progressiveOverload: ProgressiveOverloadConfig,
        decay: DecayConfig,
        streak: StreakConfig,
        recovery: RecoveryBonusConfig = RecoveryBonusConfig(),
        achievements: [AchievementDefinition],
        heartRateIntensityFloor: Double = 115,
        heartRateIntensityCeiling: Double = 175,
        maxHeartRateIntensityBonus: Double = 0.35,
        backfillXPMultiplier: Double = 1.0
    ) {
        self.schemaVersion = schemaVersion
        self.defaultMaxStatLevel = max(1, defaultMaxStatLevel)
        self.peakMaxStatLevel = max(self.defaultMaxStatLevel, peakMaxStatLevel)
        self.playerLevelCurve = playerLevelCurve
        self.ranks = ranks.sorted { $0.minimumLevel < $1.minimumLevel }
        self.activityProfiles = activityProfiles
        self.windowSchedule = windowSchedule
        self.progressiveOverload = progressiveOverload
        self.decay = decay
        self.streak = streak
        self.recovery = recovery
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
            primaryStat: activity.primaryStat,
            baseMinutesForFullSlice: 25,
            baseXPPerMinute: 10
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

    // MARK: - Default Tuning Preset (Aligned with docs/DESIGN-SPEC.md)

    public static let `default` = OverloadConfig(
        schemaVersion: 2,
        defaultMaxStatLevel: 4,
        peakMaxStatLevel: 5,
        playerLevelCurve: LevelCurveConfig(baseXP: 250, exponent: 1.38, linearXP: 60, maxLevel: 100),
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
        PlayerRank(title: "Contender", minimumLevel: 4, badgeSymbol: "flame.fill"),
        PlayerRank(title: "Conditioned", minimumLevel: 8, badgeSymbol: "bolt.shield.fill"),
        PlayerRank(title: "Relentless", minimumLevel: 14, badgeSymbol: "figure.strengthtraining.functional"),
        PlayerRank(title: "Heavyweight", minimumLevel: 22, badgeSymbol: "trophy.fill"),
        PlayerRank(title: "Apex", minimumLevel: 32, badgeSymbol: "crown.fill"),
        PlayerRank(title: "Overlord", minimumLevel: 45, badgeSymbol: "star.circle.fill"),
    ]

    public static let defaultActivityProfiles: [ActivityType: ActivityProfile] = [
        // Cardio (Stamina & Endurance)
        .running: ActivityProfile(
            activity: .running,
            primaryStat: .cardio,
            baseMinutesForFullSlice: 22,
            baseXPPerMinute: 12
        ),
        .walking: ActivityProfile(
            activity: .walking,
            primaryStat: .cardio,
            baseMinutesForFullSlice: 40,
            baseXPPerMinute: 7
        ),
        .cycling: ActivityProfile(
            activity: .cycling,
            primaryStat: .cardio,
            baseMinutesForFullSlice: 26,
            baseXPPerMinute: 11
        ),
        .swimming: ActivityProfile(
            activity: .swimming,
            primaryStat: .cardio,
            baseMinutesForFullSlice: 20,
            baseXPPerMinute: 13
        ),
        .boxing: ActivityProfile(
            activity: .boxing,
            primaryStat: .cardio,
            baseMinutesForFullSlice: 18,
            maxWindowShare: 0.50, // Heavy bag caps halfway through a Cardio window
            baseXPPerMinute: 14
        ),
        .rowing: ActivityProfile(
            activity: .rowing,
            primaryStat: .cardio,
            baseMinutesForFullSlice: 22,
            baseXPPerMinute: 12
        ),
        .hiit: ActivityProfile(
            activity: .hiit,
            primaryStat: .cardio,
            baseMinutesForFullSlice: 18,
            baseXPPerMinute: 14
        ),
        .elliptical: ActivityProfile(
            activity: .elliptical,
            primaryStat: .cardio,
            baseMinutesForFullSlice: 24,
            baseXPPerMinute: 10
        ),
        .stairClimbing: ActivityProfile(
            activity: .stairClimbing,
            primaryStat: .cardio,
            baseMinutesForFullSlice: 20,
            baseXPPerMinute: 12
        ),
        // Strength (Health & Muscle)
        .strengthTraining: ActivityProfile(
            activity: .strengthTraining,
            primaryStat: .strength,
            baseMinutesForFullSlice: 24,
            baseXPPerMinute: 11
        ),
        .functionalStrength: ActivityProfile(
            activity: .functionalStrength,
            primaryStat: .strength,
            baseMinutesForFullSlice: 22,
            baseXPPerMinute: 12
        ),
        // Focus (Permanent, No Window)
        .breathing: ActivityProfile(
            activity: .breathing,
            primaryStat: .focus,
            baseMinutesForFullSlice: 5,
            baseXPPerMinute: 10,
            focusProgressPerMinute: 0.015,
            maxFocusProgressPerSession: 0.25
        ),
        .meditation: ActivityProfile(
            activity: .meditation,
            primaryStat: .focus,
            baseMinutesForFullSlice: 10,
            baseXPPerMinute: 8,
            focusProgressPerMinute: 0.012, // 10 min = +12% Focus
            maxFocusProgressPerSession: 0.25
        ),
        .yoga: ActivityProfile(
            activity: .yoga,
            primaryStat: .focus,
            baseMinutesForFullSlice: 25,
            baseXPPerMinute: 7,
            focusProgressPerMinute: 0.004,
            maxFocusProgressPerSession: 0.15
        ),
        .otherWorkout: ActivityProfile(
            activity: .otherWorkout,
            primaryStat: .cardio,
            baseMinutesForFullSlice: 40,
            maxWindowShare: 0.50,
            baseXPPerMinute: 6
        ),
        .skillSport: ActivityProfile(
            activity: .skillSport,
            primaryStat: .focus,
            baseMinutesForFullSlice: 30,
            baseXPPerMinute: 8,
            focusProgressPerMinute: 0.0035,
            maxFocusProgressPerSession: 0.15
        ),
    ]

    public static let defaultAchievements: [AchievementDefinition] = [
        AchievementDefinition(
            id: "first_session",
            title: "First Session",
            subtitle: "Log your first workout in Overload",
            symbolName: "bolt.fill",
            rewardTitle: "Initiated",
            bonusXP: 50,
            criteria: .workoutsCompleted(count: 1)
        ),
        AchievementDefinition(
            id: "first_lock_in",
            title: "Locked In",
            subtitle: "Cross the white tick to complete a workout window",
            symbolName: "checkmark.seal.fill",
            rewardTitle: "Consistent",
            bonusXP: 100,
            criteria: .windowsCompleted(count: 1)
        ),
        AchievementDefinition(
            id: "streak_3",
            title: "Three-Peat",
            subtitle: "Complete 3 workout windows in a row",
            symbolName: "flame.fill",
            rewardTitle: "Dialed",
            bonusXP: 180,
            criteria: .windowStreak(count: 3)
        ),
        AchievementDefinition(
            id: "streak_7",
            title: "Relentless",
            subtitle: "Complete 7 workout windows in a row",
            symbolName: "flame.circle.fill",
            rewardTitle: "Relentless",
            bonusXP: 350,
            criteria: .windowStreak(count: 7)
        ),
        AchievementDefinition(
            id: "strength_lv2",
            title: "Rising Force",
            subtitle: "Reach Strength Level 2/4",
            symbolName: "heart.fill",
            bonusXP: 120,
            criteria: .statLevel(stat: .strength, level: 2)
        ),
        AchievementDefinition(
            id: "strength_lv4",
            title: "Iron Regime",
            subtitle: "Reach Strength Level 4/4",
            symbolName: "heart.circle.fill",
            rewardTitle: "Iron",
            bonusXP: 300,
            criteria: .statLevel(stat: .strength, level: 4)
        ),
        AchievementDefinition(
            id: "cardio_lv2",
            title: "Second Wind",
            subtitle: "Reach Cardio Level 2/4",
            symbolName: "bolt.fill",
            bonusXP: 120,
            criteria: .statLevel(stat: .cardio, level: 2)
        ),
        AchievementDefinition(
            id: "cardio_lv4",
            title: "Engine Regime",
            subtitle: "Reach Cardio Level 4/4",
            symbolName: "bolt.circle.fill",
            rewardTitle: "Engine",
            bonusXP: 300,
            criteria: .statLevel(stat: .cardio, level: 4)
        ),
        AchievementDefinition(
            id: "focus_lv2",
            title: "Clear Mind",
            subtitle: "Reach Focus Level 2/4",
            symbolName: "eye.fill",
            bonusXP: 120,
            criteria: .statLevel(stat: .focus, level: 2)
        ),
        AchievementDefinition(
            id: "balanced_trio",
            title: "Triple Pillar",
            subtitle: "Earn progress in Strength, Cardio, and Focus",
            symbolName: "circle.hexagongrid.fill",
            rewardTitle: "Balanced",
            bonusXP: 200,
            criteria: .allCoreStatsTrained
        ),
        AchievementDefinition(
            id: "heavy_bag_5",
            title: "Heavy Hitter",
            subtitle: "Complete 5 Boxing / Heavy Bag sessions",
            symbolName: "figure.boxing",
            bonusXP: 150,
            criteria: .activityCount(activity: .boxing, count: 5)
        ),
        AchievementDefinition(
            id: "sets_15",
            title: "Circuit Builder",
            subtitle: "Log 15 strength sets across exercises",
            symbolName: "dumbbell.fill",
            bonusXP: 160,
            criteria: .strengthSetsLogged(count: 15)
        ),
    ]
}
