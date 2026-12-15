import Foundation

/// Outcome of evaluating missed-window decay for a single stat.
public struct StatDecayOutcome: Sendable, Equatable {
    public let stat: Stat
    public let progressLost: Double
    public let previousLevel: Int
    public let newLevel: Int

    public var didLoseLevel: Bool {
        newLevel < previousLevel
    }
}

/// Computes progressive overload multipliers, diminishing returns on light effort,
/// and missed-window decay (including level drops).
public enum ProgressiveOverloadEngine {
    /// Computes the overload multiplier (`minOverloadMultiplier...maxOverloadMultiplier`) comparing
    /// `sessionEffort` against the player's rolling baseline and current level difficulty floor.
    public static func evaluateOverloadMultiplier(
        sessionEffort: Double,
        rollingBaseline: Double,
        statLevel: Int,
        config: ProgressiveOverloadConfig
    ) -> Double {
        guard sessionEffort > 0 else { return config.minOverloadMultiplier }
        let levelFloor = config.levelDifficultyMultiplier(forLevel: statLevel)
        let reference = max(rollingBaseline, levelFloor)
        guard reference > 0 else { return 1.0 }

        let ratio = sessionEffort / reference
        if ratio >= config.prThresholdRatio {
            let bonus = (ratio - 1.0) * 0.5
            return min(config.maxOverloadMultiplier, max(1.05, 1.0 + bonus))
        } else if ratio >= config.underloadThresholdRatio {
            return 1.0
        } else {
            let fraction = ratio / max(0.01, config.underloadThresholdRatio)
            let scaled = config.minOverloadMultiplier + fraction * (1.0 - config.minOverloadMultiplier)
            return min(0.99, max(config.minOverloadMultiplier, scaled))
        }
    }

    /// Updates an exponential moving average baseline after a session or logged set.
    public static func updatedBaseline(
        current: Double,
        observed: Double,
        alpha: Double
    ) -> Double {
        guard observed > 0 else { return current }
        if current <= 0 {
            return observed
        }
        return current * (1.0 - alpha) + observed * alpha
    }

    /// Applies one missed-window decay step to a stat (if `consecutiveMissedWindows >= threshold`).
    public static func applyMissedWindowDecay(
        to statProgress: inout StatProgress,
        config: OverloadConfig
    ) -> StatDecayOutcome? {
        guard statProgress.stat.canDecay else { return nil }
        let decay = config.decay
        guard statProgress.consecutiveMissedWindows >= decay.missedWindowsBeforeDecay else {
            return nil
        }
        guard !statProgress.isUnstartedBaseline else { return nil }

        let prevLevel = statProgress.level
        let prevTotal = Double(prevLevel - 1) + statProgress.lockedLevelProgress

        _ = LevelCurve.decayStatProgress(
            &statProgress,
            by: decay.progressLostPerDecayStep,
            canDemoteLevel: decay.canDemoteStatLevel
        )

        let newTotal = Double(statProgress.level - 1) + statProgress.lockedLevelProgress
        let lost = max(0, prevTotal - newTotal)

        // Ease rolling baseline & overload factor gently so returning feels welcoming
        if statProgress.rollingBaselineScore > 0 {
            statProgress.rollingBaselineScore *= (1.0 - decay.baselineEaseFractionOnDecay)
        }
        statProgress.overloadFactor = max(
            config.progressiveOverload.minOverloadMultiplier,
            statProgress.overloadFactor - 0.05
        )
        statProgress.consecutiveCompletedWindows = 0

        return StatDecayOutcome(
            stat: statProgress.stat,
            progressLost: lost,
            previousLevel: prevLevel,
            newLevel: statProgress.level
        )
    }
}
