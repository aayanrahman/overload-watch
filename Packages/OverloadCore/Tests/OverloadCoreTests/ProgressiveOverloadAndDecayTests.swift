import Foundation
import Testing
@testable import OverloadCore

@Suite("Strength Variety Lockout, Progressive Overload & Missed-Window Decay")
struct ProgressiveOverloadAndDecayTests {
    private let baseDate = Date(timeIntervalSince1970: 1_760_000_000)

    @Test("Equipment variety lockout blocks repeating the same exercise in one Strength window")
    func equipmentVarietyLockoutEnforced() {
        let engine = OverloadEngine()
        var state = PlayerState.fresh(config: .default, at: baseDate)

        let bench1 = StrengthSetRecord(exercise: .benchPress, sets: 3, reps: 8, weightKg: 60, loggedAt: baseDate)
        let first = engine.logStrengthSet(bench1, to: &state, at: baseDate)
        if case .logged(let delta, _, _, let lockedIn, _, _) = first {
            #expect(delta > 0.10)
            #expect(!lockedIn)
        } else {
            Issue.record("Expected first Bench Press set to log successfully")
        }

        // Repeating Bench Press inside the same window must be padlocked
        let bench2 = StrengthSetRecord(exercise: .benchPress, sets: 3, reps: 8, weightKg: 60, loggedAt: baseDate.addingTimeInterval(120))
        let repeatResult = engine.logStrengthSet(bench2, to: &state, at: bench2.loggedAt)
        #expect(repeatResult == .exerciseLockedForWindow(.benchPress))
        #expect(state.window(for: .strength)?.lockedExercises.contains(.benchPress) == true)

        // Switching to Squat and Deadlift completes the 3-exercise Strength window
        let squat = StrengthSetRecord(exercise: .squat, sets: 3, reps: 8, weightKg: 80, loggedAt: baseDate.addingTimeInterval(300))
        _ = engine.logStrengthSet(squat, to: &state, at: squat.loggedAt)

        let deadlift = StrengthSetRecord(exercise: .deadlift, sets: 3, reps: 5, weightKg: 100, loggedAt: baseDate.addingTimeInterval(600))
        let third = engine.logStrengthSet(deadlift, to: &state, at: deadlift.loggedAt)
        if case .logged(_, _, _, let lockedIn, _, _) = third {
            #expect(lockedIn)
            #expect(state.window(for: .strength)?.state == .completed)
            #expect(state.window(for: .strength)?.state.showsLockedWhiteRing == true)
        } else {
            Issue.record("Expected third distinct exercise to lock in Strength window")
        }

        // Trying to log another set during cooldown returns windowInCooldown
        let curls = StrengthSetRecord(exercise: .bicepCurl, sets: 3, reps: 10, weightKg: 16, loggedAt: baseDate.addingTimeInterval(900))
        let duringRest = engine.logStrengthSet(curls, to: &state, at: curls.loggedAt)
        #expect(duringRest == .windowInCooldown)
    }

    @Test("Progressive overload rewards beating rolling baseline and gives diminishing returns on under-load")
    func overloadRewardsPRAndPenalizesUnderload() {
        let cfg = OverloadConfig.default.progressiveOverload
        let prMult = ProgressiveOverloadEngine.evaluateOverloadMultiplier(
            sessionEffort: 1200,
            rollingBaseline: 1000,
            statLevel: 2,
            config: cfg
        )
        #expect(prMult > 1.05)
        #expect(prMult <= cfg.maxOverloadMultiplier)

        let underMult = ProgressiveOverloadEngine.evaluateOverloadMultiplier(
            sessionEffort: 400,
            rollingBaseline: 1000,
            statLevel: 3,
            config: cfg
        )
        #expect(underMult < 0.85)
        #expect(underMult >= cfg.minOverloadMultiplier)
    }

    @Test("Missing a window clears unbanked gains, decays progress, and can drop a level")
    func missedWindowDecaysAndDropsLevel() {
        let engine = OverloadEngine()
        var state = PlayerState.fresh(config: .default, at: baseDate)

        // Put Strength at Level 2 with 0% progress and partial unbanked session
        state.stats[.strength]?.level = 2
        state.stats[.strength]?.lockedLevelProgress = 0
        state.windows[.strength]?.sessionProgress = 0.15
        state.windows[.strength]?.state = .inProgress
        state.streak.currentWindowStreak = 3

        let afterExpiry = state.window(for: .strength)!.expiresAt.addingTimeInterval(60)
        let report = engine.refresh(state: &state, at: afterExpiry)

        #expect(report.abandonedUnbankedStats.contains(.strength))
        #expect(report.missedWindows.contains(where: { $0.stat == .strength && $0.lostLevel }))
        #expect(report.lostLevelStats.contains(.strength))
        #expect(state.progress(for: .strength).level == 1)
        #expect(abs(state.progress(for: .strength).lockedLevelProgress - (2.0 / 3.0)) < 1e-3)
        #expect(state.streak.currentWindowStreak == 0)
    }

    @Test("Rest / Injury Freeze pauses window expiry and prevents decay")
    func restFreezePreventsDecay() {
        let engine = OverloadEngine()
        var state = PlayerState.fresh(config: .default, at: baseDate)
        state.stats[.cardio]?.level = 3
        state.stats[.cardio]?.lockedLevelProgress = 0.33

        let fiveDaysLater = baseDate.addingTimeInterval(5 * 86_400)
        engine.setRestFreeze(until: fiveDaysLater.addingTimeInterval(86_400), state: &state)

        let report = engine.refresh(state: &state, at: fiveDaysLater)
        #expect(report.missedWindows.isEmpty)
        #expect(report.decayOutcomes.isEmpty)
        #expect(state.progress(for: .cardio).level == 3)
        #expect(state.readiness(at: fiveDaysLater, config: engine.config) == .freezeActive)
    }

    @Test("Focus progress is permanent and never decays across missed windows")
    func focusNeverDecays() {
        let engine = OverloadEngine()
        var state = PlayerState.fresh(config: .default, at: baseDate)

        let meditation = WorkoutRecord(
            activity: .meditation,
            startedAt: baseDate,
            endedAt: baseDate.addingTimeInterval(15 * 60)
        )
        _ = engine.applyWorkout(meditation, to: &state, at: meditation.endedAt)
        let focusBefore = state.progress(for: .focus).lockedLevelProgress
        #expect(focusBefore > 0.15)

        // Advance 30 days without training
        let thirtyDaysLater = baseDate.addingTimeInterval(30 * 86_400)
        let report = engine.refresh(state: &state, at: thirtyDaysLater)
        #expect(!report.decayOutcomes.contains(where: { $0.stat == .focus }))
        #expect(state.progress(for: .focus).lockedLevelProgress == focusBefore)
    }
}
