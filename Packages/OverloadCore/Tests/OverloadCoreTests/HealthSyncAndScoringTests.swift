import Foundation
import Testing
@testable import OverloadCore

@Suite("HealthKit Baselines, Recovery Bonus, Split Rotation, HR Zone Scoring & Dedupe")
struct HealthSyncAndScoringTests {
    private let engine = OverloadEngine(config: .default)
    private let anchor = Date(timeIntervalSince1970: 1_760_000_000)

    @Test("14-day resting HR and HRV baselines exclude stale samples outside the window")
    func rolling14DayBaselines() {
        let rhrSamples: [BiometricSample] = [
            BiometricSample(value: 80, recordedAt: anchor.addingTimeInterval(-86_400 * 20)), // stale (>14d)
            BiometricSample(value: 60, recordedAt: anchor.addingTimeInterval(-86_400 * 10)),
            BiometricSample(value: 58, recordedAt: anchor.addingTimeInterval(-86_400 * 5)),
            BiometricSample(value: 56, recordedAt: anchor.addingTimeInterval(-3600)),
        ]
        let hrvSamples: [BiometricSample] = [
            BiometricSample(value: 30, recordedAt: anchor.addingTimeInterval(-86_400 * 18)), // stale (>14d)
            BiometricSample(value: 50, recordedAt: anchor.addingTimeInterval(-86_400 * 7)),
            BiometricSample(value: 60, recordedAt: anchor.addingTimeInterval(-86_400 * 2)),
            BiometricSample(value: 70, recordedAt: anchor.addingTimeInterval(-1800)),
        ]

        let snapshot = RecoveryEngine.buildSnapshot(
            restingHRSamples: rhrSamples,
            hrvSamples: hrvSamples,
            respiratoryRateSamples: [BiometricSample(value: 14.2, recordedAt: anchor.addingTimeInterval(-1800))],
            sleepHours: 7.5,
            windowDays: 14,
            asOf: anchor
        )

        #expect(snapshot.restingHeartRateBPM == 56)
        #expect(abs((snapshot.restingHeartRateBaselineBPM ?? 0) - 58.0) < 0.001)
        #expect(snapshot.hrvSDNNMilliseconds == 70)
        #expect(abs((snapshot.hrvBaselineMilliseconds ?? 0) - 60.0) < 0.001)
        #expect(snapshot.respiratoryRateBrPM == 14.2)
        #expect(snapshot.sleepHoursLastNight == 7.5)
        #expect(snapshot.qualifiesForRestingHRBonus)
        #expect(snapshot.qualifiesForHRVBonus)
        #expect(snapshot.qualifiesForDailyRecoveryBonus)
    }

    @Test("Daily recovery bonus awards permanent Focus progress once per UTC day")
    func dailyRecoveryBonusOncePerDay() {
        var state = PlayerState.fresh(at: anchor)
        let goodSnapshot = RecoverySnapshot(
            restingHeartRateBPM: 55,
            restingHeartRateBaselineBPM: 58,
            hrvSDNNMilliseconds: 66,
            hrvBaselineMilliseconds: 59,
            sampledAt: anchor
        )

        let first = engine.applyRecoverySnapshot(goodSnapshot, to: &state, at: anchor)
        #expect(first.awarded)
        #expect(first.focusProgressDelta == engine.config.recovery.dailyRecoveryFocusBonus)
        #expect(first.xpGained >= engine.config.recovery.dailyRecoveryXPBonus)
        #expect(state.progress(for: .focus).lockedLevelProgress > 0)
        #expect(state.window(for: .focus) == nil)

        // Same day re-sync must not double-award
        let duplicate = engine.applyRecoverySnapshot(goodSnapshot, to: &state, at: anchor.addingTimeInterval(3600))
        #expect(!duplicate.awarded)
        #expect(duplicate.focusProgressDelta == 0)

        // Next UTC day awards again
        let nextDay = anchor.addingTimeInterval(86_400 + 60)
        let second = engine.applyRecoverySnapshot(goodSnapshot, to: &state, at: nextDay)
        #expect(second.awarded)
        #expect(second.focusProgressDelta == engine.config.recovery.dailyRecoveryFocusBonus)
    }

    @Test("Elevated resting HR and below-baseline HRV do not award daily recovery bonus")
    func poorRecoveryNoBonus() {
        var state = PlayerState.fresh(at: anchor)
        let elevated = RecoverySnapshot(
            restingHeartRateBPM: 64,
            restingHeartRateBaselineBPM: 58,
            hrvSDNNMilliseconds: 45,
            hrvBaselineMilliseconds: 55,
            sampledAt: anchor
        )
        let outcome = engine.applyRecoverySnapshot(elevated, to: &state, at: anchor)
        #expect(!outcome.awarded)
        #expect(state.progress(for: .focus).lockedLevelProgress == 0)
        #expect(state.latestRecovery == elevated)
    }

    @Test("Focus guided breathing awards stress-drop bonus when HR falls during session")
    func stressDropBonusInFocusSession() {
        var stateWithDrop = PlayerState.fresh(at: anchor)
        var stateNoDrop = PlayerState.fresh(at: anchor)

        let dropWorkout = WorkoutRecord(
            activity: .breathing,
            startedAt: anchor,
            endedAt: anchor.addingTimeInterval(300), // 5 min
            startHeartRate: 78,
            endHeartRate: 66
        )
        let steadyWorkout = WorkoutRecord(
            activity: .breathing,
            startedAt: anchor,
            endedAt: anchor.addingTimeInterval(300),
            startHeartRate: 70,
            endHeartRate: 69
        )

        let dropSummary = engine.applyWorkout(dropWorkout, to: &stateWithDrop, at: anchor.addingTimeInterval(300))
        let steadySummary = engine.applyWorkout(steadyWorkout, to: &stateNoDrop, at: anchor.addingTimeInterval(300))

        #expect(dropSummary.stressDropBonus != nil)
        #expect((dropSummary.stressDropBonus?.dropBPM ?? 0) == 12)
        #expect(steadySummary.stressDropBonus == nil)
        #expect(dropSummary.ringProgressDelta > steadySummary.ringProgressDelta)
        #expect(dropSummary.totalXPGained > steadySummary.totalXPGained)
    }

    @Test("Split rotation cycles Push -> Pull -> Legs -> Core and skips groups trained in the last 48h")
    func splitRotationAvoidsRecentGroups() {
        // Fresh user starts with Push
        let initial = SplitRotationEngine.suggestSplit(
            lastTrainedBySplit: [:],
            lastCompletedSplit: nil,
            at: anchor
        )
        #expect(initial.recommended == .push)

        // Trained Push 12h ago and Pull 20h ago -> skips Pull, recommends Legs
        let skipPull = SplitRotationEngine.suggestSplit(
            lastTrainedBySplit: [
                .push: anchor.addingTimeInterval(-12 * 3600),
                .pull: anchor.addingTimeInterval(-20 * 3600),
            ],
            lastCompletedSplit: .push,
            at: anchor
        )
        #expect(skipPull.recommended == .legs)
        #expect(skipPull.isResting(.push))
        #expect(skipPull.isResting(.pull))
        #expect(!skipPull.isResting(.legs))

        // All four trained within 48h -> picks the oldest (most rested) split
        let allRecent = SplitRotationEngine.suggestSplit(
            lastTrainedBySplit: [
                .push: anchor.addingTimeInterval(-10 * 3600),
                .pull: anchor.addingTimeInterval(-40 * 3600),
                .legs: anchor.addingTimeInterval(-24 * 3600),
                .core: anchor.addingTimeInterval(-5 * 3600),
            ],
            lastCompletedSplit: .core,
            at: anchor
        )
        #expect(allRecent.recommended == .pull)
        #expect(allRecent.eligibleSplits.isEmpty)
    }

    @Test("Live Strength session with setsAlreadyCreditedLive records split metadata without double-crediting ring")
    func liveStrengthSessionNoDoubleCredit() {
        var state = PlayerState.fresh(at: anchor)
        let set1 = StrengthSetRecord(exercise: .benchPress, sets: 3, reps: 8, weightKg: 60, loggedAt: anchor)
        let outcome = engine.logStrengthSet(set1, to: &state, at: anchor)
        guard case .logged(let setDelta, _, _, _, _, _) = outcome else {
            Issue.record("Expected logged outcome")
            return
        }
        let progressAfterSet = state.window(for: .strength)?.sessionProgress ?? 0
        #expect(progressAfterSet == setDelta)

        let hkID = UUID()
        let finishedSession = WorkoutRecord(
            healthKitUUID: hkID,
            activity: .strengthTraining,
            startedAt: anchor,
            endedAt: anchor.addingTimeInterval(1800),
            activeCalories: 240,
            averageHeartRate: 128,
            loggedSets: [set1],
            muscleSplit: .push,
            setsAlreadyCreditedLive: true
        )

        let summary = engine.applyWorkout(finishedSession, to: &state, at: anchor.addingTimeInterval(1800))
        #expect(summary.ringProgressDelta == 0)
        #expect(state.window(for: .strength)?.sessionProgress == progressAfterSet)
        #expect(state.lastCompletedSplit == .push)
        #expect(state.processedHealthKitUUIDs.contains(hkID))
    }

    @Test("HR Zone 2+ time and active energy scale Cardio ring progress higher than Zone 1 stroll")
    func heartRateZone2PlusCardioScoring() {
        let start = anchor
        let end = anchor.addingTimeInterval(1200) // 20 min

        let zone1Samples = [
            HeartRateSample(bpm: 102, timestamp: start),
            HeartRateSample(bpm: 105, timestamp: start.addingTimeInterval(600)),
        ]
        let zone3Samples = [
            HeartRateSample(bpm: 148, timestamp: start),
            HeartRateSample(bpm: 155, timestamp: start.addingTimeInterval(600)),
        ]

        let z1Breakdown = HeartRateZoneScorer.breakdown(samples: zone1Samples, workoutStart: start, workoutEnd: end, maxHeartRate: 190)
        let z3Breakdown = HeartRateZoneScorer.breakdown(samples: zone3Samples, workoutStart: start, workoutEnd: end, maxHeartRate: 190)

        #expect(z1Breakdown.zone2PlusSeconds == 0)
        #expect(z3Breakdown.zone2PlusSeconds == 1200)
        #expect(z3Breakdown.zone2PlusFraction == 1.0)

        var stateLow = PlayerState.fresh(at: anchor)
        var stateHigh = PlayerState.fresh(at: anchor)

        let lowRun = WorkoutRecord(
            activity: .running,
            startedAt: start,
            endedAt: end,
            activeCalories: 90,
            averageHeartRate: 104,
            heartRateZones: z1Breakdown
        )
        let highRun = WorkoutRecord(
            activity: .running,
            startedAt: start,
            endedAt: end,
            activeCalories: 260,
            averageHeartRate: 152,
            heartRateZones: z3Breakdown
        )

        let lowSummary = engine.applyWorkout(lowRun, to: &stateLow, at: end)
        let highSummary = engine.applyWorkout(highRun, to: &stateHigh, at: end)

        #expect(highSummary.ringProgressDelta > lowSummary.ringProgressDelta)
        #expect(highSummary.totalXPGained > lowSummary.totalXPGained)
    }

    @Test("HIIT, Elliptical, and Stairs auto-credit Cardio and HealthKit UUID dedupe blocks duplicate syncs")
    func cardioAutoDetectionTypesAndUUIDDedupe() {
        #expect(ActivityType.hiit.primaryStat == .cardio)
        #expect(ActivityType.elliptical.primaryStat == .cardio)
        #expect(ActivityType.stairClimbing.primaryStat == .cardio)

        var state = PlayerState.fresh(at: anchor)
        let sharedUUID = UUID()

        let hiitWorkout = WorkoutRecord(
            healthKitUUID: sharedUUID,
            activity: .hiit,
            startedAt: anchor,
            endedAt: anchor.addingTimeInterval(600), // 10 min
            activeCalories: 130,
            averageHeartRate: 158
        )

        let first = engine.applyWorkout(hiitWorkout, to: &state, at: anchor.addingTimeInterval(600))
        let second = engine.applyWorkout(hiitWorkout, to: &state, at: anchor.addingTimeInterval(660))

        #expect(first.primaryStat == .cardio)
        #expect(first.ringProgressDelta > 0)
        #expect(second.ringProgressDelta == 0)
        #expect(second.totalXPGained == 0)
        #expect(state.totalWorkoutsCompleted == 1)
    }
}
