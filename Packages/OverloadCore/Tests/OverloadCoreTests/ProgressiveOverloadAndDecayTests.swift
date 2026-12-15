import Foundation
import Testing
@testable import OverloadCore

@Suite("Progressive Overload & Gentle Inactivity Decay")
struct ProgressiveOverloadAndDecayTests {
    private let baseDate = Date(timeIntervalSince1970: 1_760_000_000)

    @Test("Completing a window ramps up progressive overload targets for the next window")
    func targetsRampUpAfterCompletedWindow() {
        let engine = OverloadEngine()
        var state = PlayerState.fresh(config: .default, at: baseDate)
        let initialCardioTarget = state.currentWindow!.goal(for: .cardio)!.targetPoints

        // Heavy session fills all 3 rings
        let workout = WorkoutRecord(
            activity: .boxing,
            startedAt: baseDate,
            endedAt: baseDate.addingTimeInterval(60 * 60),
            activeCalories: 750,
            averageHeartRate: 172
        )
        let summary = engine.applyWorkout(workout, to: &state, at: workout.endedAt)
        #expect(summary.windowCompleted)

        // Advance past cooldown to spawn Window #2
        let nextWindowTime = state.currentWindow!.cooldownEndsAt.addingTimeInterval(5)
        _ = engine.refresh(state: &state, at: nextWindowTime)

        let nextCardioTarget = state.currentWindow!.goal(for: .cardio)!.targetPoints
        #expect(nextCardioTarget > initialCardioTarget)
        #expect(state.progress(for: .cardio).overloadFactor > 1.0)
        #expect(state.progress(for: .cardio).consecutiveFilledWindows == 1)
    }

    @Test("Missing a window gently eases overload factor downward without going below floor")
    func missedWindowEasesOverloadDown() {
        let engine = OverloadEngine()
        var state = PlayerState.fresh(config: .default, at: baseDate)
        state.stats[.cardio]?.overloadFactor = 1.20

        let afterExpiry = state.currentWindow!.expiresAt.addingTimeInterval(10)
        _ = engine.refresh(state: &state, at: afterExpiry)

        let updatedFactor = state.progress(for: .cardio).overloadFactor
        #expect(updatedFactor < 1.20)
        #expect(updatedFactor >= engine.config.progressiveOverload.minMultiplier)
    }

    @Test("Inactivity inside grace period causes zero decay")
    func gracePeriodProtectsFromDecay() {
        let engine = OverloadEngine()
        var state = PlayerState.fresh(config: .default, at: baseDate)
        let run = WorkoutRecord(
            activity: .running,
            startedAt: baseDate,
            endedAt: baseDate.addingTimeInterval(25 * 60),
            activeCalories: 280,
            distanceMeters: 4_000
        )
        _ = engine.applyWorkout(run, to: &state, at: run.endedAt)
        let xpBefore = state.progress(for: .cardio).totalXP

        // 24 hours later (default grace period is 48h)
        let report = ProgressiveOverloadEngine.applyGentleDecay(
            to: &state,
            at: run.endedAt.addingTimeInterval(24 * 3600),
            config: engine.config
        )
        #expect(!report.didDecay)
        #expect(state.progress(for: .cardio).totalXP == xpBefore)
    }

    @Test("Inactivity past grace period gently decays XP and overload without demoting stat level by default")
    func decayPastGracePeriodRespectsLevelFloor() {
        let engine = OverloadEngine()
        var state = PlayerState.fresh(config: .default, at: baseDate)

        // Push Cardio to level 3 with partial XP into level 3
        let xpForLv3 = LevelCurve.cumulativeXP(toReach: 3, curve: engine.config.statLevelCurve)
        let startingXP = xpForLv3 + 60
        let eval = LevelCurve.evaluate(xp: startingXP, curve: engine.config.statLevelCurve)
        state.stats[.cardio] = StatProgress(
            stat: .cardio,
            totalXP: startingXP,
            level: eval.level,
            xpIntoLevel: eval.xpIntoLevel,
            xpForNextLevel: eval.xpForNextLevel,
            overloadFactor: 1.30,
            consecutiveFilledWindows: 5,
            lastTrainedAt: baseDate
        )
        state.lastDecayEvaluatedAt = baseDate

        // 10 days of inactivity (8 days past 48h grace)
        let tenDaysLater = baseDate.addingTimeInterval(10 * 86_400)
        let report = ProgressiveOverloadEngine.applyGentleDecay(
            to: &state,
            at: tenDaysLater,
            config: engine.config
        )

        #expect(report.didDecay)
        #expect((report.xpLostByStat[.cardio] ?? 0) > 0)
        // Level floor prevents demoting below level 3
        #expect(state.progress(for: .cardio).level == 3)
        #expect(state.progress(for: .cardio).totalXP >= xpForLv3)
        // Overload eased down gently
        #expect(state.progress(for: .cardio).overloadFactor < 1.30)
        #expect(state.progress(for: .cardio).overloadFactor >= engine.config.progressiveOverload.minMultiplier)

        // Re-running decay at the exact same timestamp is idempotent
        let secondReport = ProgressiveOverloadEngine.applyGentleDecay(
            to: &state,
            at: tenDaysLater,
            config: engine.config
        )
        #expect(!secondReport.didDecay)
    }

    @Test("Enabling canDemoteStatLevel allows decay below current level threshold")
    func decayCanDemoteWhenConfigured() {
        let decayConfig = DecayConfig(
            gracePeriodHours: 24,
            dailyXPLossFractionOfLevel: 0.25,
            dailyOverloadStepDown: 0.05,
            canDemoteStatLevel: true
        )
        let config = OverloadConfig(
            statLevelCurve: OverloadConfig.default.statLevelCurve,
            playerLevelCurve: OverloadConfig.default.playerLevelCurve,
            ranks: OverloadConfig.defaultRanks,
            activityProfiles: OverloadConfig.defaultActivityProfiles,
            windowSchedule: OverloadConfig.default.windowSchedule,
            progressiveOverload: OverloadConfig.default.progressiveOverload,
            decay: decayConfig,
            streak: OverloadConfig.default.streak,
            achievements: OverloadConfig.defaultAchievements
        )
        var state = PlayerState.fresh(config: config, at: baseDate)
        let xpForLv3 = LevelCurve.cumulativeXP(toReach: 3, curve: config.statLevelCurve)
        let eval = LevelCurve.evaluate(xp: xpForLv3 + 5, curve: config.statLevelCurve)
        state.stats[.strength] = StatProgress(
            stat: .strength,
            totalXP: xpForLv3 + 5,
            level: eval.level,
            xpIntoLevel: eval.xpIntoLevel,
            xpForNextLevel: eval.xpForNextLevel,
            overloadFactor: 1.0,
            consecutiveFilledWindows: 0,
            lastTrainedAt: baseDate
        )
        state.lastDecayEvaluatedAt = baseDate

        let report = ProgressiveOverloadEngine.applyGentleDecay(
            to: &state,
            at: baseDate.addingTimeInterval(4 * 86_400),
            config: config
        )
        #expect(report.didDecay)
        #expect(state.progress(for: .strength).level < 3)
    }
}
