import Foundation
import Testing
@testable import OverloadCore

@Suite("Activities, Heavy Bag Cap, Focus Permanence & HealthKit Backfill")
struct ActivityAndBackfillTests {
    private let baseDate = Date(timeIntervalSince1970: 1_760_000_000)

    @Test("Heavy Bag / Boxing caps halfway through a Cardio window so another activity finishes the ring")
    func heavyBagCapsMidWindow() {
        let engine = OverloadEngine()
        var state = PlayerState.fresh(config: .default, at: baseDate)

        let heavyBag = WorkoutRecord(
            activity: .boxing,
            startedAt: baseDate,
            endedAt: baseDate.addingTimeInterval(35 * 60),
            activeCalories: 420,
            averageHeartRate: 165
        )
        let bagSummary = engine.applyWorkout(heavyBag, to: &state, at: heavyBag.endedAt)
        #expect(bagSummary.primaryStat == .cardio)
        #expect(bagSummary.hitActivityWindowCap)
        #expect(!bagSummary.windowLockedIn)
        #expect(state.window(for: .cardio)?.cappedActivities.contains(.boxing) == true)
        #expect(abs((state.window(for: .cardio)?.sliceCompletionFraction ?? 0) - 0.50) < 0.02)

        // Follow up with a short run to cross the white tick and lock in Cardio!
        let run = WorkoutRecord(
            activity: .running,
            startedAt: heavyBag.endedAt.addingTimeInterval(60),
            endedAt: heavyBag.endedAt.addingTimeInterval(60 + 15 * 60),
            activeCalories: 180,
            distanceMeters: 2_600,
            averageHeartRate: 158
        )
        let runSummary = engine.applyWorkout(run, to: &state, at: run.endedAt)
        #expect(runSummary.windowLockedIn)
        #expect(state.window(for: .cardio)?.state == .completed)
    }

    @Test("Every activity has a profile on the stat it belongs to")
    func everyActivityHasMatchingProfile() {
        for activity in ActivityType.allCases {
            #expect(OverloadConfig.default.profile(for: activity).primaryStat == activity.primaryStat)
        }
    }

    @Test("Other Apple Health workouts are capped at half a Cardio window and never offered in pickers")
    func otherWorkoutIsCappedAndImportOnly() {
        let engine = OverloadEngine()
        var state = PlayerState.fresh(config: .default, at: baseDate)

        let long = WorkoutRecord(
            activity: .otherWorkout,
            startedAt: baseDate,
            endedAt: baseDate.addingTimeInterval(120 * 60),
            activeCalories: 500,
            averageHeartRate: 150
        )
        let summary = engine.applyWorkout(long, to: &state, at: long.endedAt)
        #expect(summary.primaryStat == .cardio)
        #expect(summary.hitActivityWindowCap)
        #expect(state.window(for: .cardio)?.cappedActivities.contains(.otherWorkout) == true)
        #expect(abs((state.window(for: .cardio)?.sliceCompletionFraction ?? 0) - 0.50) < 0.02)

        #expect(!ActivityType.activities(for: .cardio).contains(.otherWorkout))
        #expect(ActivityType.otherWorkout.isImportOnly)
    }

    @Test("Focus meditation awards permanent +1.2% per minute with no window or cooldown")
    func focusMeditationIsPermanent() {
        let engine = OverloadEngine()
        var state = PlayerState.fresh(config: .default, at: baseDate)

        let session = WorkoutRecord(
            activity: .meditation,
            startedAt: baseDate,
            endedAt: baseDate.addingTimeInterval(10 * 60)
        )
        let summary = engine.applyWorkout(session, to: &state, at: session.endedAt)
        #expect(summary.primaryStat == .focus)
        #expect(abs(summary.ringProgressDelta - 0.12) < 1e-4)
        #expect(abs(state.progress(for: .focus).lockedLevelProgress - 0.12) < 1e-4)
        #expect(state.window(for: .focus) == nil)
        #expect(summary.updatedWindow == nil)
    }

    @Test("Higher average heart rate increases Cardio yield via intensity multiplier")
    func heartRateIntensityScalesYield() {
        let engine = OverloadEngine()
        var lowState = PlayerState.fresh(config: .default, at: baseDate)
        var highState = PlayerState.fresh(config: .default, at: baseDate)

        let lowHR = WorkoutRecord(
            activity: .cycling,
            startedAt: baseDate,
            endedAt: baseDate.addingTimeInterval(12 * 60),
            activeCalories: 110,
            averageHeartRate: 110
        )
        let highHR = WorkoutRecord(
            activity: .cycling,
            startedAt: baseDate,
            endedAt: baseDate.addingTimeInterval(12 * 60),
            activeCalories: 110,
            averageHeartRate: 175
        )

        let lowSummary = engine.applyWorkout(lowHR, to: &lowState, at: lowHR.endedAt)
        let highSummary = engine.applyWorkout(highHR, to: &highState, at: highHR.endedAt)
        #expect(highSummary.ringProgressDelta > lowSummary.ringProgressDelta)
        #expect(highSummary.totalXPGained > lowSummary.totalXPGained)
    }

    @Test("HealthKit backfill imports historical workouts across all 3 stats and deduplicates retries")
    func backfillImportsAndDeduplicates() {
        let engine = OverloadEngine()
        var state = PlayerState.fresh(config: .default, at: baseDate)

        let pastWorkouts = [
            WorkoutRecord(
                healthKitUUID: UUID(),
                activity: .running,
                startedAt: baseDate.addingTimeInterval(-3 * 86_400),
                endedAt: baseDate.addingTimeInterval(-3 * 86_400 + 25 * 60),
                activeCalories: 310,
                distanceMeters: 4_500,
                averageHeartRate: 158
            ),
            WorkoutRecord(
                healthKitUUID: UUID(),
                activity: .strengthTraining,
                startedAt: baseDate.addingTimeInterval(-2 * 86_400),
                endedAt: baseDate.addingTimeInterval(-2 * 86_400 + 30 * 60),
                activeCalories: 240,
                averageHeartRate: 132
            ),
            WorkoutRecord(
                healthKitUUID: UUID(),
                activity: .meditation,
                startedAt: baseDate.addingTimeInterval(-1 * 86_400),
                endedAt: baseDate.addingTimeInterval(-1 * 86_400 + 10 * 60)
            ),
        ]

        let firstPass = engine.backfillWorkouts(pastWorkouts, into: &state, at: baseDate)
        #expect(firstPass.importedCount == 3)
        #expect(firstPass.skippedDuplicateCount == 0)
        #expect(state.progress(for: .cardio).lockedLevelProgress > 0.25)
        #expect(state.progress(for: .strength).lockedLevelProgress > 0.25)
        #expect(state.progress(for: .focus).lockedLevelProgress >= 0.12)
        #expect(state.unlockedAchievementIDs.contains("balanced_trio"))

        let xpAfterFirst = state.totalXP
        let secondPass = engine.backfillWorkouts(pastWorkouts, into: &state, at: baseDate)
        #expect(secondPass.importedCount == 0)
        #expect(secondPass.skippedDuplicateCount == 3)
        #expect(state.totalXP == xpAfterFirst)
    }

    @Test("Duplicate HealthKit UUID is ignored on live applyWorkout")
    func duplicateHealthKitUUIDIgnoredOnLiveApply() {
        let engine = OverloadEngine()
        var state = PlayerState.fresh(config: .default, at: baseDate)
        let id = UUID()
        let run = WorkoutRecord(
            healthKitUUID: id,
            activity: .running,
            startedAt: baseDate,
            endedAt: baseDate.addingTimeInterval(15 * 60),
            activeCalories: 180
        )

        let first = engine.applyWorkout(run, to: &state, at: run.endedAt)
        #expect(first.totalXPGained > 0)
        let xpAfter = state.totalXP

        let dup = engine.applyWorkout(run, to: &state, at: run.endedAt.addingTimeInterval(5))
        #expect(dup.totalXPGained == 0)
        #expect(state.totalXP == xpAfter)
    }

    @Test("Live preview estimate produces positive ring delta without mutating state")
    func livePreviewEstimateIsPure() {
        let engine = OverloadEngine()
        let state = PlayerState.fresh(config: .default, at: baseDate)
        let est = engine.estimateLiveGain(
            activity: .running,
            durationSeconds: 12 * 60,
            activeCalories: 150,
            averageHeartRate: 155,
            state: state
        )
        #expect(est.estimatedXP > 0)
        #expect(est.estimatedRingDelta > 0)
        #expect(est.estimatedRingDelta <= engine.config.windowSchedule.windowProgressCap)
    }
}
