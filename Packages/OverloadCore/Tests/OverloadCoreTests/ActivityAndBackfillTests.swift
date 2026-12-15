import Foundation
import Testing
@testable import OverloadCore

@Suite("Activity Mappings, Intensity & HealthKit Backfill")
struct ActivityAndBackfillTests {
    private let baseDate = Date(timeIntervalSince1970: 1_760_000_000)

    @Test("Every supported activity has normalized stat weights summing to 1.0")
    func allActivitiesHaveValidWeights() {
        let config = OverloadConfig.default
        for activity in ActivityType.allCases {
            let profile = config.profile(for: activity)
            let sum = profile.normalizedWeights.values.reduce(0, +)
            #expect(abs(sum - 1.0) < 1e-6)
        }
    }

    @Test("Strength training allocates majority of XP and ring fill to Strength")
    func strengthTrainingFavorsStrength() {
        let engine = OverloadEngine()
        var state = PlayerState.fresh(config: .default, at: baseDate)
        let workout = WorkoutRecord(
            activity: .strengthTraining,
            startedAt: baseDate,
            endedAt: baseDate.addingTimeInterval(30 * 60),
            activeCalories: 220
        )
        let summary = engine.applyWorkout(workout, to: &state, at: workout.endedAt)
        let strXP = summary.xpGainedByStat[.strength] ?? 0
        let crdXP = summary.xpGainedByStat[.cardio] ?? 0
        let endXP = summary.xpGainedByStat[.endurance] ?? 0
        #expect(strXP > endXP)
        #expect(strXP > crdXP)
    }

    @Test("Higher average heart rate increases XP yield via intensity multiplier")
    func heartRateIntensityScalesYield() {
        let engine = OverloadEngine()
        var lowState = PlayerState.fresh(config: .default, at: baseDate)
        var highState = PlayerState.fresh(config: .default, at: baseDate)

        let lowHR = WorkoutRecord(
            activity: .cycling,
            startedAt: baseDate,
            endedAt: baseDate.addingTimeInterval(20 * 60),
            activeCalories: 200,
            distanceMeters: 6_000,
            averageHeartRate: 110
        )
        let highHR = WorkoutRecord(
            activity: .cycling,
            startedAt: baseDate,
            endedAt: baseDate.addingTimeInterval(20 * 60),
            activeCalories: 200,
            distanceMeters: 6_000,
            averageHeartRate: 175
        )

        let lowSummary = engine.applyWorkout(lowHR, to: &lowState, at: lowHR.endedAt)
        let highSummary = engine.applyWorkout(highHR, to: &highState, at: highHR.endedAt)

        #expect(lowSummary.intensityMultiplierApplied == 1.0)
        #expect(highSummary.intensityMultiplierApplied > 1.3)
        #expect(highSummary.baseXP > lowSummary.baseXP)
    }

    @Test("HealthKit backfill imports historical workouts once and deduplicates retries")
    func backfillImportsAndDeduplicates() {
        let engine = OverloadEngine()
        var state = PlayerState.fresh(config: .default, at: baseDate)

        let hkID1 = UUID()
        let hkID2 = UUID()
        let pastWorkouts = [
            WorkoutRecord(
                healthKitUUID: hkID1,
                activity: .running,
                startedAt: baseDate.addingTimeInterval(-3 * 86_400),
                endedAt: baseDate.addingTimeInterval(-3 * 86_400 + 30 * 60),
                activeCalories: 350,
                distanceMeters: 5_000,
                averageHeartRate: 158
            ),
            WorkoutRecord(
                healthKitUUID: hkID2,
                activity: .swimming,
                startedAt: baseDate.addingTimeInterval(-1 * 86_400),
                endedAt: baseDate.addingTimeInterval(-1 * 86_400 + 40 * 60),
                activeCalories: 420,
                distanceMeters: 1_500,
                averageHeartRate: 145
            ),
        ]

        let firstPass = engine.backfillWorkouts(pastWorkouts, into: &state, at: baseDate)
        #expect(firstPass.importedCount == 2)
        #expect(firstPass.skippedDuplicateCount == 0)
        #expect(firstPass.totalXPGained > 0)
        #expect(state.totalWorkoutsCompleted == 2)
        #expect(state.playerLevel >= 2)

        // Second pass with identical UUIDs must be a complete no-op
        let xpAfterFirst = state.totalXP
        let secondPass = engine.backfillWorkouts(pastWorkouts, into: &state, at: baseDate)
        #expect(secondPass.importedCount == 0)
        #expect(secondPass.skippedDuplicateCount == 2)
        #expect(state.totalXP == xpAfterFirst)
    }

    @Test("Live preview estimate produces positive ring points without mutating state")
    func livePreviewEstimateIsPure() {
        let engine = OverloadEngine()
        let state = PlayerState.fresh(config: .default, at: baseDate)

        let estimate = engine.estimateLiveGain(
            activity: .boxing,
            durationSeconds: 15 * 60,
            activeCalories: 210,
            distanceMeters: 0,
            averageHeartRate: 160,
            state: state
        )
        #expect(estimate.estimatedXP > 0)
        #expect((estimate.ringPointsByStat[.cardio] ?? 0) > 0)
        #expect((estimate.ringPointsByStat[.strength] ?? 0) > 0)
    }

    @Test("Backfill workout timestamped inside active window fills its rings")
    func backfillInsideActiveWindowFillsRings() {
        let engine = OverloadEngine()
        var state = PlayerState.fresh(config: .default, at: baseDate)
        let insideRun = WorkoutRecord(
            healthKitUUID: UUID(),
            activity: .running,
            startedAt: baseDate.addingTimeInterval(300),
            endedAt: baseDate.addingTimeInterval(300 + 25 * 60),
            activeCalories: 310,
            distanceMeters: 4_500,
            averageHeartRate: 162
        )

        let summary = engine.backfillWorkouts([insideRun], into: &state, at: insideRun.endedAt.addingTimeInterval(60))
        #expect(summary.importedCount == 1)
        #expect(state.currentWindow?.state == .inProgress)
        #expect((state.currentWindow?.goal(for: .cardio)?.currentPoints ?? 0) > 0)
    }

    @Test("Duplicate HealthKit UUID is ignored by applyWorkout")
    func duplicateHealthKitUUIDIgnoredOnLiveApply() {
        let engine = OverloadEngine()
        var state = PlayerState.fresh(config: .default, at: baseDate)
        let hkUUID = UUID()
        let workout = WorkoutRecord(
            healthKitUUID: hkUUID,
            activity: .running,
            startedAt: baseDate,
            endedAt: baseDate.addingTimeInterval(15 * 60),
            activeCalories: 180
        )

        let first = engine.applyWorkout(workout, to: &state, at: workout.endedAt)
        #expect(first.totalXPGained > 0)
        let xpAfterFirst = state.totalXP

        let duplicate = engine.applyWorkout(workout, to: &state, at: workout.endedAt.addingTimeInterval(5))
        #expect(duplicate.totalXPGained == 0)
        #expect(state.totalXP == xpAfterFirst)
        #expect(state.totalWorkoutsCompleted == 1)
    }
}
