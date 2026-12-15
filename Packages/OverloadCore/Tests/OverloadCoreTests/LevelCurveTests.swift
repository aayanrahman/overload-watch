import Foundation
import Testing
@testable import OverloadCore

@Suite("Level Curve, 3-Window Leveling & Ranks")
struct LevelCurveTests {
    @Test("Zero XP starts at Player Level 1 with zero progress")
    func zeroXPStartsAtLevelOne() {
        let curve = OverloadConfig.default.playerLevelCurve
        let eval = LevelCurve.evaluate(xp: 0, curve: curve)
        #expect(eval.level == 1)
        #expect(eval.xpIntoLevel == 0)
        #expect(eval.progress == 0)
    }

    @Test("Cumulative player XP matches exact level thresholds")
    func cumulativeXPMatchesEvaluation() {
        let curve = OverloadConfig.default.playerLevelCurve
        let xpForLv8 = LevelCurve.cumulativeXP(toReach: 8, curve: curve)
        let eval = LevelCurve.evaluate(xp: xpForLv8, curve: curve)
        #expect(eval.level == 8)
        #expect(eval.xpIntoLevel == 0)

        let justBefore = LevelCurve.evaluate(xp: xpForLv8 - 1, curve: curve)
        #expect(justBefore.level == 7)
    }

    @Test("Three completed 33.3% windows equal exactly +1 stat level")
    func threeWindowsEqualOneStatLevel() {
        var strength = StatProgress(stat: .strength, level: 1, maxLevel: 4, lockedLevelProgress: 0)
        let slice = 1.0 / 3.0

        let first = LevelCurve.advanceStatProgress(&strength, by: slice)
        #expect(first == nil)
        #expect(strength.level == 1)
        #expect(abs(strength.lockedLevelProgress - (1.0 / 3.0)) < 1e-4)

        let second = LevelCurve.advanceStatProgress(&strength, by: slice)
        #expect(second == nil)
        #expect(strength.level == 1)
        #expect(abs(strength.lockedLevelProgress - (2.0 / 3.0)) < 1e-4)

        let third = LevelCurve.advanceStatProgress(&strength, by: slice)
        #expect(third == 2...2)
        #expect(strength.level == 2)
        #expect(strength.lockedLevelProgress < 1e-3)
    }

    @Test("Stat progression caps cleanly at maxLevel (4/4 or 5/5 Peak)")
    func statProgressionRespectsMaxLevel() {
        var cardio = StatProgress(stat: .cardio, level: 4, maxLevel: 4, lockedLevelProgress: 0.8)
        let leveled = LevelCurve.advanceStatProgress(&cardio, by: 0.5)
        #expect(leveled == nil)
        #expect(cardio.level == 4)
        #expect(cardio.isAtMaxLevel)

        var peakStrength = StatProgress(stat: .strength, level: 4, maxLevel: 5, lockedLevelProgress: 0.8)
        let peakUp = LevelCurve.advanceStatProgress(&peakStrength, by: 0.35)
        #expect(peakUp == 5...5)
        #expect(peakStrength.level == 5)
    }

    @Test("Fractional stat decay can demote a level and wrap progress to 66.7%")
    func decayDemotesStatLevel() {
        var strength = StatProgress(stat: .strength, level: 2, maxLevel: 4, lockedLevelProgress: 0)
        let dropped = LevelCurve.decayStatProgress(&strength, by: 1.0 / 3.0, canDemoteLevel: true)
        #expect(dropped)
        #expect(strength.level == 1)
        #expect(abs(strength.lockedLevelProgress - (2.0 / 3.0)) < 1e-4)
    }

    @Test("Rank tiers map accurately to player levels")
    func rankTiersMapAccurately() {
        let config = OverloadConfig.default
        #expect(config.rank(forLevel: 1).title == "Rookie")
        #expect(config.rank(forLevel: 4).title == "Contender")
        #expect(config.rank(forLevel: 8).title == "Conditioned")
        #expect(config.rank(forLevel: 45).title == "Overlord")
    }
}
