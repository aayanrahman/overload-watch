import Foundation
import Testing
@testable import OverloadCore

@Suite("Level Curve & Rank Progression")
struct LevelCurveTests {
    @Test("Zero XP starts at level 1 with zero progress")
    func zeroXPStartsAtLevelOne() {
        let curve = OverloadConfig.default.statLevelCurve
        let eval = LevelCurve.evaluate(xp: 0, curve: curve)
        #expect(eval.level == 1)
        #expect(eval.xpIntoLevel == 0)
        #expect(eval.xpForNextLevel == LevelCurve.xpRequired(toAdvanceFrom: 1, curve: curve))
        #expect(eval.progress == 0)
    }

    @Test("Exact threshold XP advances to next level")
    func exactThresholdAdvancesLevel() {
        let curve = LevelCurveConfig(baseXP: 100, exponent: 1.2, linearXP: 20, maxLevel: 50)
        let level1Req = LevelCurve.xpRequired(toAdvanceFrom: 1, curve: curve)
        let eval = LevelCurve.evaluate(xp: level1Req, curve: curve)
        #expect(eval.level == 2)
        #expect(eval.xpIntoLevel == 0)
        #expect(eval.totalXPAtCurrentLevelStart == level1Req)
    }

    @Test("Cumulative XP matches repeated level evaluation")
    func cumulativeXPMatchesEvaluation() {
        let curve = OverloadConfig.default.playerLevelCurve
        let xpForLevel10 = LevelCurve.cumulativeXP(toReach: 10, curve: curve)
        let evalAt10 = LevelCurve.evaluate(xp: xpForLevel10, curve: curve)
        #expect(evalAt10.level == 10)
        #expect(evalAt10.xpIntoLevel == 0)

        let justBefore10 = LevelCurve.evaluate(xp: xpForLevel10 - 1, curve: curve)
        #expect(justBefore10.level == 9)
        #expect(justBefore10.xpIntoLevel > 0)
    }

    @Test("XP requirements strictly increase per level")
    func monotonicallyIncreasingCurve() {
        let curve = OverloadConfig.default.statLevelCurve
        for level in 1..<25 {
            let current = LevelCurve.xpRequired(toAdvanceFrom: level, curve: curve)
            let next = LevelCurve.xpRequired(toAdvanceFrom: level + 1, curve: curve)
            #expect(next > current)
        }
    }

    @Test("Max level cap is respected")
    func respectsMaxLevelCap() {
        let curve = LevelCurveConfig(baseXP: 100, exponent: 1.1, linearXP: 0, maxLevel: 5)
        let eval = LevelCurve.evaluate(xp: 1_000_000, curve: curve)
        #expect(eval.level == 5)
        #expect(eval.progress == 1.0)
    }

    @Test("Rank tiers map accurately to player levels")
    func rankTiersMapAccurately() {
        let config = OverloadConfig.default
        #expect(config.rank(forLevel: 1).title == "Rookie")
        #expect(config.rank(forLevel: 4).title == "Rookie")
        #expect(config.rank(forLevel: 5).title == "Contender")
        #expect(config.rank(forLevel: 10).title == "Hustler")
        #expect(config.rank(forLevel: 60).title == "Overlord")
        #expect(config.rank(forLevel: 99).title == "Overlord")
    }
}
