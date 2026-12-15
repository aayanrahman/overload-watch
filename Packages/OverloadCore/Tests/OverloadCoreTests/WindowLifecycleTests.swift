import Foundation
import Testing
@testable import OverloadCore

@Suite("Independent Workout Windows, 33.3% Slice, Lock-In & Recovery")
struct WindowLifecycleTests {
    private let baseDate = Date(timeIntervalSince1970: 1_760_000_000)

    @Test("Fresh player has independent Strength & Cardio windows and NO Focus window")
    func independentWindowsAndNoFocusWindow() {
        let state = PlayerState.fresh(config: .default, at: baseDate)
        #expect(state.window(for: .strength)?.state == .open)
        #expect(state.window(for: .cardio)?.state == .open)
        #expect(state.window(for: .focus) == nil)
        #expect(Stat.strength.accentHex == "#FBB4D0")
        #expect(Stat.cardio.accentHex == "#85ECDA")
        #expect(Stat.focus.accentHex == "#B799FF")
        #expect(!Stat.focus.hasWorkoutWindow)
        #expect(!Stat.focus.canDecay)
        // Level 1 at 0% omits the countdown bar until the player has progress at stake
        #expect(!state.shouldShowWindowCountdownBar(for: .strength))
        #expect(!state.shouldShowWindowCountdownBar(for: .cardio))
    }

    @Test("Partial Cardio workout sets inProgress, triggers early-exit warning, and leaves Strength untouched")
    func partialCardioTriggersLockInWarningWithoutTouchingStrength() {
        let engine = OverloadEngine()
        var state = PlayerState.fresh(config: .default, at: baseDate)

        let shortRun = WorkoutRecord(
            activity: .running,
            startedAt: baseDate.addingTimeInterval(60),
            endedAt: baseDate.addingTimeInterval(60 + 8 * 60),
            activeCalories: 95,
            distanceMeters: 1_400,
            averageHeartRate: 145
        )
        let summary = engine.applyWorkout(shortRun, to: &state, at: shortRun.endedAt)
        #expect(summary.primaryStat == .cardio)
        #expect(summary.wasInsideActiveWindow)
        #expect(!summary.windowLockedIn)
        #expect(summary.needsFinishToLockIn)
        #expect(state.window(for: .cardio)?.state == .inProgress)
        #expect(state.window(for: .strength)?.state == .open)
        #expect(state.shouldShowWindowCountdownBar(for: .cardio))
        #expect(engine.earlyExitWarning(for: .cardio, state: state) != nil)
        #expect(engine.earlyExitWarning(for: .strength, state: state) == nil)
    }

    @Test("Crossing the white tick locks in gains, turns ring white, starts ~24h cooldown, and reopens next window")
    func crossingWhiteTickLocksInAndStartsCooldown() {
        let engine = OverloadEngine()
        var state = PlayerState.fresh(config: .default, at: baseDate)

        let fullRun = WorkoutRecord(
            activity: .running,
            startedAt: baseDate,
            endedAt: baseDate.addingTimeInterval(26 * 60),
            activeCalories: 320,
            distanceMeters: 4_500,
            averageHeartRate: 160
        )
        let summary = engine.applyWorkout(fullRun, to: &state, at: fullRun.endedAt)
        #expect(summary.windowLockedIn)
        #expect(!summary.needsFinishToLockIn)
        #expect(state.window(for: .cardio)?.state == .completed)
        #expect(state.window(for: .cardio)?.state.showsLockedWhiteRing == true)
        #expect(abs(state.progress(for: .cardio).lockedLevelProgress - (1.0 / 3.0)) < 1e-3)
        // Strength window remains completely independent and open
        #expect(state.window(for: .strength)?.state == .open)

        // Acknowledge completion -> resting cooldown
        let entered = engine.acknowledgeWindowTransition(for: .cardio, state: &state, at: fullRun.endedAt.addingTimeInterval(5))
        #expect(entered)
        #expect(state.window(for: .cardio)?.state == .cooldown)
        #expect(state.window(for: .cardio)?.state.showsLockedWhiteRing == true)

        // Cooldown lasts ~24h by default
        let expectedEnd = fullRun.endedAt.addingTimeInterval(engine.config.windowSchedule.cooldownAfterCompletionSeconds)
        #expect(state.window(for: .cardio)?.cooldownEndsAt == expectedEnd)

        // Halfway through cooldown: still resting
        _ = engine.refresh(state: &state, at: fullRun.endedAt.addingTimeInterval(12 * 3600))
        #expect(state.window(for: .cardio)?.state == .cooldown)

        // After cooldown elapses: Window #2 opens with lockedStartProgress = 33.3% and white tick at 66.7%
        let report = engine.refresh(state: &state, at: expectedEnd.addingTimeInterval(1))
        #expect(report.openedWindows.contains(where: { $0.stat == .cardio && $0.index == 2 }))
        let nextWindow = state.window(for: .cardio)
        #expect(nextWindow?.state == .open)
        #expect(abs((nextWindow?.lockedStartProgress ?? 0) - (1.0 / 3.0)) < 1e-3)
        #expect(abs((nextWindow?.targetTickProgress ?? 0) - (2.0 / 3.0)) < 1e-3)
    }

    @Test("Optional protein / recovery shortcut halves cooldown down to safety floor and applies once")
    func recoveryShortcutReducesCooldownOnce() {
        let engine = OverloadEngine()
        var state = PlayerState.fresh(config: .default, at: baseDate)

        let fullRun = WorkoutRecord(
            activity: .running,
            startedAt: baseDate,
            endedAt: baseDate.addingTimeInterval(26 * 60),
            activeCalories: 320,
            averageHeartRate: 162
        )
        _ = engine.applyWorkout(fullRun, to: &state, at: fullRun.endedAt)
        #expect(state.window(for: .cardio)?.state == .completed)

        let savedSeconds = engine.applyRecoveryShortcut(
            for: .cardio,
            state: &state,
            at: fullRun.endedAt.addingTimeInterval(300)
        )
        // Default 24h cooldown cut by 50% -> 12h (saves 12h = 43,200s)
        #expect(abs((savedSeconds ?? 0) - 12 * 3600) < 1e-6)
        #expect(state.window(for: .cardio)?.proteinRecoveryApplied == true)

        // Cannot apply a second time in the same cooldown
        let secondTry = engine.applyRecoveryShortcut(
            for: .cardio,
            state: &state,
            at: fullRun.endedAt.addingTimeInterval(600)
        )
        #expect(secondTry == nil)
    }

    @Test("Window closing soon warning triggers inside configured threshold")
    func closingSoonWarningTriggersNearExpiry() {
        let engine = OverloadEngine()
        var state = PlayerState.fresh(config: .default, at: baseDate)

        // Give Cardio banked progress so countdown warning applies
        state.stats[.cardio]?.lockedLevelProgress = 1.0 / 3.0
        let expiresAt = state.window(for: .cardio)!.expiresAt

        // 4 hours before expiry (default warning threshold is 8h)
        let nearExpiry = expiresAt.addingTimeInterval(-4 * 3600)
        let report = engine.refresh(state: &state, at: nearExpiry)
        #expect(report.closingSoonStats.contains(.cardio))
        #expect(state.readiness(at: nearExpiry, config: engine.config) == .windowClosing)
    }

    @Test("Completing 3 consecutive Cardio windows levels Cardio from Level 1/4 to Level 2/4")
    func threeConsecutiveWindowsLevelUpStat() {
        let engine = OverloadEngine()
        var state = PlayerState.fresh(config: .default, at: baseDate)
        var cursor = baseDate

        for windowNum in 1...3 {
            let run = WorkoutRecord(
                activity: .running,
                startedAt: cursor,
                endedAt: cursor.addingTimeInterval(30 * 60),
                activeCalories: 360,
                distanceMeters: 5_000,
                averageHeartRate: 165
            )
            let summary = engine.applyWorkout(run, to: &state, at: run.endedAt)
            #expect(summary.windowLockedIn)
            if windowNum == 3 {
                #expect(summary.statLevelUp == 2...2)
            }
            // Jump past cooldown to open next window
            cursor = state.window(for: .cardio)!.cooldownEndsAt.addingTimeInterval(60)
            _ = engine.refresh(state: &state, at: cursor)
        }

        #expect(state.progress(for: .cardio).level == 2)
        #expect(state.progress(for: .cardio).levelLabel == "Level 2/4")
    }

    @Test("Level 1 unstarted baseline rolls over cleanly without missed-window decay")
    func unstartedBaselineRollsWithoutDecay() {
        let engine = OverloadEngine()
        var state = PlayerState.fresh(config: .default, at: baseDate)
        let afterExpiry = state.window(for: .strength)!.expiresAt.addingTimeInterval(60)
        let report = engine.refresh(state: &state, at: afterExpiry)
        #expect(report.missedWindows.isEmpty)
        #expect(report.decayOutcomes.isEmpty)
        #expect(state.window(for: .strength)?.state == .open)
        #expect(state.window(for: .strength)?.index == 2)
    }

    @Test("Open window draining capsule fraction tracks 1.0 to 0.0 accurately")
    func drainingCapsuleFraction() {
        let state = PlayerState.fresh(config: .default, at: baseDate)
        let window = state.window(for: .cardio)!
        #expect(abs(window.openTimeFractionRemaining(at: baseDate) - 1.0) < 1e-6)
        let halfway = baseDate.addingTimeInterval(24 * 3600)
        #expect(abs(window.openTimeFractionRemaining(at: halfway) - 0.5) < 1e-6)
        let expired = baseDate.addingTimeInterval(49 * 3600)
        #expect(window.openTimeFractionRemaining(at: expired) == 0.0)
    }
}
