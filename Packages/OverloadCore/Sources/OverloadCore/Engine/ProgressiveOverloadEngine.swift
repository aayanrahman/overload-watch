import Foundation

/// Summary of gentle decay applied after a period of inactivity.
public struct DecayReport: Sendable, Equatable {
    public let xpLostByStat: [Stat: Double]
    public let overloadFactorDeltaByStat: [Stat: Double]
    public let totalXPLost: Double
    public let evaluatedAt: Date

    public var didDecay: Bool {
        totalXPLost > 0 || overloadFactorDeltaByStat.values.contains(where: { $0 < 0 })
    }
}

/// Computes progressive overload ring targets and gentle inactivity decay.
public enum ProgressiveOverloadEngine {
    /// Calculates the ring target points for a stat inside a new workout window.
    public static func ringTarget(
        baseTargetPoints: Double,
        statProgress: StatProgress,
        config: ProgressiveOverloadConfig
    ) -> (targetPoints: Double, effectiveMultiplier: Double) {
        let clampedOverload = min(max(statProgress.overloadFactor, config.minMultiplier), config.maxMultiplier)
        let levelBonus = 1.0 + Double(max(0, statProgress.level - 1)) * config.levelScalingPerLevel
        let effectiveMultiplier = clampedOverload * levelBonus
        let target = (baseTargetPoints * effectiveMultiplier).rounded()
        return (max(10, target), clampedOverload)
    }

    /// Increases overload factor for stats whose rings were filled in a completed window.
    public static func applyWindowCompletionOverload(
        window: WorkoutWindow,
        stats: inout [Stat: StatProgress],
        config: ProgressiveOverloadConfig
    ) {
        for goal in window.goals where goal.isFilled {
            guard var progress = stats[goal.stat] else { continue }
            progress.consecutiveFilledWindows += 1
            let nextFactor = progress.overloadFactor + config.stepUpPerFilledWindow
            progress.overloadFactor = min(nextFactor, config.maxMultiplier)
            stats[goal.stat] = progress
        }
    }

    /// Gently eases overload targets down when a window expires missed.
    public static func applyMissedWindowEaseOff(
        window: WorkoutWindow,
        stats: inout [Stat: StatProgress],
        config: ProgressiveOverloadConfig
    ) {
        for goal in window.goals where !goal.isFilled {
            guard var progress = stats[goal.stat] else { continue }
            progress.consecutiveFilledWindows = 0
            let nextFactor = progress.overloadFactor - config.stepDownOnMissedWindow
            progress.overloadFactor = max(nextFactor, config.minMultiplier)
            stats[goal.stat] = progress
        }
    }

    /// Applies gentle inactivity decay across stats that have exceeded the grace period.
    public static func applyGentleDecay(
        to state: inout PlayerState,
        at now: Date,
        config: OverloadConfig
    ) -> DecayReport {
        let decayConfig = config.decay
        let overloadConfig = config.progressiveOverload
        let graceSeconds = decayConfig.gracePeriodHours * 3600.0

        var xpLostByStat: [Stat: Double] = [:]
        var overloadDeltaByStat: [Stat: Double] = [:]
        var totalLost = 0.0

        for stat in Stat.allCases {
            guard var progress = state.stats[stat],
                  let lastTrained = progress.lastTrainedAt
            else { continue }

            let decayStart = lastTrained.addingTimeInterval(graceSeconds)
            guard now > decayStart else { continue }

            let effectiveSince = max(decayStart, state.lastDecayEvaluatedAt ?? decayStart)
            let elapsedSeconds = now.timeIntervalSince(effectiveSince)
            guard elapsedSeconds > 0 else { continue }

            let elapsedDays = elapsedSeconds / 86_400.0

            // 1. Gentle XP decay
            let currentEval = LevelCurve.evaluate(xp: progress.totalXP, curve: config.statLevelCurve)
            let rawLoss = currentEval.xpForNextLevel * decayConfig.dailyXPLossFractionOfLevel * elapsedDays
            let floorXP = decayConfig.canDemoteStatLevel ? 0.0 : currentEval.totalXPAtCurrentLevelStart
            let newXP = max(floorXP, progress.totalXP - rawLoss)
            let actualXPLoss = max(0, progress.totalXP - newXP)

            if actualXPLoss > 0 {
                progress.totalXP = newXP
                let updatedEval = LevelCurve.evaluate(xp: newXP, curve: config.statLevelCurve)
                progress.level = updatedEval.level
                progress.xpIntoLevel = updatedEval.xpIntoLevel
                progress.xpForNextLevel = updatedEval.xpForNextLevel
                xpLostByStat[stat] = actualXPLoss
                totalLost += actualXPLoss
            }

            // 2. Gentle overload target ease-off so returning feels welcoming
            let oldFactor = progress.overloadFactor
            let factorLoss = decayConfig.dailyOverloadStepDown * elapsedDays
            let newFactor = max(overloadConfig.minMultiplier, oldFactor - factorLoss)
            if newFactor < oldFactor {
                progress.overloadFactor = newFactor
                progress.consecutiveFilledWindows = 0
                overloadDeltaByStat[stat] = newFactor - oldFactor
            }

            state.stats[stat] = progress
        }

        state.lastDecayEvaluatedAt = now

        return DecayReport(
            xpLostByStat: xpLostByStat,
            overloadFactorDeltaByStat: overloadDeltaByStat,
            totalXPLost: totalLost,
            evaluatedAt: now
        )
    }
}
