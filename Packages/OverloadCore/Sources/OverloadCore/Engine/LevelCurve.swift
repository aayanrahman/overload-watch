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

/// Pure XP-to-level calculation engine driven by `LevelCurveConfig`.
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

    /// Evaluates a player's or stat's total XP into level, progress within level, and next threshold.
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
}
