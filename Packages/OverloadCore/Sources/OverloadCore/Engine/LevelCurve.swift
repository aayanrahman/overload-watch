import Foundation

/// Evaluation snapshot of XP against a level curve.
public struct LevelEvaluation: Sendable, Equatable {
    public let level: Int
    public let xpIntoLevel: Double
    public let xpForNextLevel: Double
    public let totalXPAtCurrentLevelStart: Double

    public var progress: Double {
        min(max(xpIntoLevel / max(xpForNextLevel, 1), 0), 1.0)
    }
}

/// Pure XP-to-level calculation engine plus fractional stat-ring level advancement/demotion.
public enum LevelCurve {
    /// XP required to advance from `level` to `level + 1`.
    public static func xpRequired(toAdvanceFrom level: Int, curve: LevelCurveConfig) -> Double {
        let clampedLevel = max(1, level)
        let raw = curve.baseXP * pow(Double(clampedLevel), curve.exponent)
            + curve.linearXP * Double(clampedLevel - 1)
        return max(10, raw.rounded())
    }

    /// Cumulative total XP required to reach `targetLevel` (level 1 starts at 0 XP).
    public static func cumulativeXP(toReach targetLevel: Int, curve: LevelCurveConfig) -> Double {
        let clamped = min(max(1, targetLevel), curve.maxLevel)
        guard clamped > 1 else { return 0 }
        var sum = 0.0
        for lvl in 1..<clamped {
            sum += xpRequired(toAdvanceFrom: lvl, curve: curve)
        }
        return sum
    }

    /// Evaluates total XP into level, progress within level, and next threshold.
    public static func evaluate(xp: Double, curve: LevelCurveConfig) -> LevelEvaluation {
        let safeXP = max(0, xp)
        var currentLevel = 1
        var accumulated = 0.0

        while currentLevel < curve.maxLevel {
            let needed = xpRequired(toAdvanceFrom: currentLevel, curve: curve)
            if safeXP + 1e-9 >= accumulated + needed {
                accumulated += needed
                currentLevel += 1
            } else {
                return LevelEvaluation(
                    level: currentLevel,
                    xpIntoLevel: max(0, safeXP - accumulated),
                    xpForNextLevel: needed,
                    totalXPAtCurrentLevelStart: accumulated
                )
            }
        }

        let capThreshold = xpRequired(toAdvanceFrom: curve.maxLevel, curve: curve)
        return LevelEvaluation(
            level: curve.maxLevel,
            xpIntoLevel: capThreshold,
            xpForNextLevel: capThreshold,
            totalXPAtCurrentLevelStart: accumulated
        )
    }

    /// Advances a stat's fractional ring progress (`0.0..<1.0`), wrapping into `level + 1` at `1.0`.
    /// Returns the range of newly gained levels, if any.
    @discardableResult
    public static func advanceStatProgress(
        _ statProgress: inout StatProgress,
        by delta: Double
    ) -> ClosedRange<Int>? {
        guard delta > 0 else { return nil }
        let startLevel = statProgress.level
        var remaining = statProgress.lockedLevelProgress + delta

        while remaining + 1e-4 >= 1.0 && statProgress.level < statProgress.maxLevel {
            remaining = max(0, remaining - 1.0)
            statProgress.level += 1
        }

        if statProgress.level >= statProgress.maxLevel {
            statProgress.lockedLevelProgress = min(1.0, remaining)
        } else {
            statProgress.lockedLevelProgress = min(max(remaining, 0), 0.9999)
        }

        return statProgress.level > startLevel ? (startLevel + 1)...statProgress.level : nil
    }

    /// Deducts fractional ring progress on missed-window decay, optionally dropping a level.
    /// Returns `true` if the stat dropped a level.
    @discardableResult
    public static func decayStatProgress(
        _ statProgress: inout StatProgress,
        by step: Double,
        canDemoteLevel: Bool
    ) -> Bool {
        guard step > 0 else { return false }
        let previousLevel = statProgress.level

        if statProgress.lockedLevelProgress + 1e-4 >= step {
            statProgress.lockedLevelProgress = max(0, statProgress.lockedLevelProgress - step)
            return false
        }

        if canDemoteLevel && statProgress.level > 1 {
            let overflow = step - statProgress.lockedLevelProgress
            statProgress.level -= 1
            statProgress.lockedLevelProgress = max(0, 1.0 - overflow)
            return statProgress.level < previousLevel
        }

        statProgress.lockedLevelProgress = 0
        return false
    }
}
