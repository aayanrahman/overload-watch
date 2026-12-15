import Foundation
import Testing
@testable import OverloadCore

@Suite("Workout Window, Circle-Filling & Cooldown Loop")
struct WindowLifecycleTests {
    private let baseDate = Date(timeIntervalSince1970: 1_760_000_000)

    @Test("Fresh player opens Window #1 in open state with three stat circles")
    func freshPlayerStartsWithOpenWindow() {
        let state = PlayerState.fresh(config: .default, at: baseDate)
        let window = state.currentWindow
        #expect(window != nil)
        #expect(window?.index == 1)
        #expect(window?.state == .open)
        #expect(window?.goals.count == 3)
        #expect(window?.filledGoalsCount == 0)
        #expect(window?.countdownTarget == window?.expiresAt)
    }

    @Test("Partial workout moves window from open to inProgress and fills circles")
    func partialWorkoutMovesToInProgress() {
        let engine = OverloadEngine()
        var state = PlayerState.fresh(config: .default, at: baseDate)

        let shortRun = WorkoutRecord(
            activity: .running,
            startedAt: baseDate.addingTimeInterval(60),
            endedAt: baseDate.addingTimeInterval(60 + 10 * 60),
            activeCalories: 110,
            distanceMeters: 1_800,
            averageHeartRate: 150
        )

        let summary = engine.applyWorkout(shortRun, to: &state, at: shortRun.endedAt)
        #expect(summary.wasInsideActiveWindow)
        #expect(!summary.windowCompleted)
        #expect(state.currentWindow?.state == .inProgress)
        #expect((state.currentWindow?.goal(for: .cardio)?.currentPoints ?? 0) > 0)
        #expect((state.currentWindow?.goal(for: .endurance)?.currentPoints ?? 0) > 0)
        #expect(summary.windowMultiplierApplied == engine.config.windowSchedule.activeWindowXPMultiplier)
    }

    @Test("Filling all three circles completes the window, awards bonus XP, and enters cooldown")
    func fillingAllCirclesCompletesWindowAndStartsCooldown() {
        let engine = OverloadEngine()
        var state = PlayerState.fresh(config: .default, at: baseDate)

        // Cardio + Endurance heavy run
        let run = WorkoutRecord(
            activity: .running,
            startedAt: baseDate.addingTimeInterval(60),
            endedAt: baseDate.addingTimeInterval(60 + 45 * 60),
            activeCalories: 520,
            distanceMeters: 8_000,
            averageHeartRate: 165
        )
        let firstSummary = engine.applyWorkout(run, to: &state, at: run.endedAt)
        #expect(firstSummary.ringsClosedThisWorkout.contains(.cardio))
        #expect(firstSummary.ringsClosedThisWorkout.contains(.endurance))
        #expect(!firstSummary.windowCompleted)
        #expect(state.currentWindow?.state == .inProgress)

        // Strength session to close the final circle
        let liftStart = run.endedAt.addingTimeInterval(300)
        let lift = WorkoutRecord(
            activity: .strengthTraining,
            startedAt: liftStart,
            endedAt: liftStart.addingTimeInterval(35 * 60),
            activeCalories: 260,
            averageHeartRate: 135
        )
        let secondSummary = engine.applyWorkout(lift, to: &state, at: lift.endedAt)
        #expect(secondSummary.ringsClosedThisWorkout.contains(.strength))
        #expect(secondSummary.windowCompleted)
        #expect(state.currentWindow?.state == .completed)
        #expect(state.totalWindowsCompleted == 1)
        #expect(state.streak.currentWindowStreak == 1)
        #expect(state.windowHistory.count == 1)
        #expect(state.windowHistory.first?.finalState == .completed)

        // Transition into explicit cooldown state and verify countdown target
        let entered = engine.beginCooldown(state: &state, at: lift.endedAt.addingTimeInterval(5))
        #expect(entered)
        #expect(state.currentWindow?.state == .cooldown)

        let expectedCooldownEnd = lift.endedAt.addingTimeInterval(
            engine.config.windowSchedule.cooldownAfterCompletionSeconds
        )
        #expect(state.currentWindow?.cooldownEndsAt == expectedCooldownEnd)
        #expect(state.currentWindow?.countdownTarget == expectedCooldownEnd)

        // Before cooldown ends, window remains in cooldown
        let midCooldown = lift.endedAt.addingTimeInterval(3600)
        _ = engine.refresh(state: &state, at: midCooldown)
        #expect(state.currentWindow?.state == .cooldown)
        #expect((state.currentWindow?.timeRemaining(at: midCooldown) ?? 0) > 0)

        // Once cooldown elapses, Window #2 opens automatically with ramped targets
        let afterCooldown = expectedCooldownEnd.addingTimeInterval(1)
        let (event, _) = engine.refresh(state: &state, at: afterCooldown)
        #expect(event.openedNewWindow?.index == 2)
        #expect(state.currentWindow?.index == 2)
        #expect(state.currentWindow?.state == .open)
    }

    @Test("Off-window workout during cooldown earns reduced XP and does not fill circles")
    func offWindowWorkoutDuringCooldown() {
        let engine = OverloadEngine()
        var state = PlayerState.fresh(config: .default, at: baseDate)

        // Force window into cooldown
        let completed = WorkoutRecord(
            activity: .boxing,
            startedAt: baseDate,
            endedAt: baseDate.addingTimeInterval(60 * 60),
            activeCalories: 700,
            averageHeartRate: 170
        )
        _ = engine.applyWorkout(completed, to: &state, at: completed.endedAt)
        _ = engine.beginCooldown(state: &state, at: completed.endedAt.addingTimeInterval(10))
        #expect(state.currentWindow?.state == .cooldown)

        let cooldownWalk = WorkoutRecord(
            activity: .walking,
            startedAt: completed.endedAt.addingTimeInterval(600),
            endedAt: completed.endedAt.addingTimeInterval(600 + 20 * 60),
            activeCalories: 90,
            distanceMeters: 1_500
        )
        let offSummary = engine.applyWorkout(cooldownWalk, to: &state, at: cooldownWalk.endedAt)
        #expect(!offSummary.wasInsideActiveWindow)
        #expect(offSummary.windowMultiplierApplied == engine.config.windowSchedule.offWindowXPMultiplier)
        #expect(offSummary.totalXPGained > 0)
        #expect(offSummary.ringPointsGainedByStat.isEmpty)
        #expect(state.currentWindow?.state == .cooldown)
    }

    @Test("Expiring an incomplete window transitions to missed, breaks streak, and schedules cooldown")
    func expiringIncompleteWindowBecomesMissed() {
        let engine = OverloadEngine()
        var state = PlayerState.fresh(config: .default, at: baseDate)
        state.streak.currentWindowStreak = 4
        state.streak.longestWindowStreak = 4

        let expiresAt = state.currentWindow!.expiresAt
        // Check 1 minute after expiry (still inside missed cooldown)
        let afterExpiry = expiresAt.addingTimeInterval(60)
        let (event, _) = engine.refresh(state: &state, at: afterExpiry)

        #expect(event.missedWindow?.finalState == .missed)
        #expect(state.currentWindow?.state == .missed)
        #expect(state.streak.currentWindowStreak == 0)
        #expect(state.streak.longestWindowStreak == 4)

        // Acknowledge missed banner -> cooldown
        let entered = engine.beginCooldown(state: &state, at: afterExpiry.addingTimeInterval(10))
        #expect(entered)
        #expect(state.currentWindow?.state == .cooldown)

        // After missed cooldown finishes -> opens Window #2
        let afterMissedCooldown = state.currentWindow!.cooldownEndsAt.addingTimeInterval(1)
        let (nextEvent, _) = engine.refresh(state: &state, at: afterMissedCooldown)
        #expect(nextEvent.openedNewWindow?.index == 2)
        #expect(state.currentWindow?.state == .open)
    }

    @Test("Manual window completion respects autoCompleteWhenAllRingsFilled = false")
    func manualWindowCompletion() {
        var schedule = WindowScheduleConfig(autoCompleteWhenAllRingsFilled: false)
        schedule = WindowScheduleConfig(
            windowDurationSeconds: 3600,
            cooldownAfterCompletionSeconds: 3600,
            autoCompleteWhenAllRingsFilled: false
        )
        let config = OverloadConfig(
            statLevelCurve: OverloadConfig.default.statLevelCurve,
            playerLevelCurve: OverloadConfig.default.playerLevelCurve,
            ranks: OverloadConfig.defaultRanks,
            activityProfiles: OverloadConfig.defaultActivityProfiles,
            windowSchedule: schedule,
            progressiveOverload: OverloadConfig.default.progressiveOverload,
            decay: OverloadConfig.default.decay,
            streak: OverloadConfig.default.streak,
            achievements: OverloadConfig.defaultAchievements
        )
        let engine = OverloadEngine(config: config)
        var state = PlayerState.fresh(config: config, at: baseDate)

        let hugeBoxing = WorkoutRecord(
            activity: .boxing,
            startedAt: baseDate,
            endedAt: baseDate.addingTimeInterval(55 * 60),
            activeCalories: 700,
            averageHeartRate: 170
        )
        let summary = engine.applyWorkout(hugeBoxing, to: &state, at: hugeBoxing.endedAt)
        #expect(!summary.windowCompleted)
        #expect(state.currentWindow?.allGoalsFilled == true)
        #expect(state.currentWindow?.state == .inProgress)

        let finish = engine.finishActiveWindow(state: &state, at: hugeBoxing.endedAt.addingTimeInterval(5))
        #expect(finish.completed)
        #expect(finish.bonusXP == schedule.windowCompletionBonusXP)
        #expect(state.currentWindow?.state == .completed)
    }
}
