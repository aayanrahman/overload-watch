import Foundation
import Testing
@testable import OverloadCore

@Suite("Sleep & recovery signals feeding Focus")
struct SleepAndRecoveryFocusTests {
    private let baseDate = Date(timeIntervalSince1970: 1_800_000_000)

    @Test("Sleep of 7h+ or 6h+ with 1.5h+ deep/REM qualifies for the daily Focus recovery bonus")
    func sleepQualifiesForPermanentFocusBonus() {
        let engine = OverloadEngine()
        var state = PlayerState.fresh(config: .default, at: baseDate)

        let goodSleep = RecoveryEngine.buildSnapshot(
            restingHRSamples: [],
            hrvSamples: [],
            sleepHours: 7.5,
            restorativeSleepHours: 1.8,
            asOf: baseDate
        )
        #expect(goodSleep.qualifiesForSleepBonus)
        #expect(goodSleep.qualifiesForDailyRecoveryBonus)

        let outcome = engine.applyRecoverySnapshot(goodSleep, to: &state, at: baseDate)
        #expect(outcome.awarded)
        #expect(abs(outcome.focusProgressDelta - OverloadConfig.default.recovery.dailyRecoveryFocusBonus) < 1e-6)
        #expect(outcome.reason?.contains("7.5h sleep") == true)

        // Focus never decays even after many days with no activity.
        let focusAfterBonus = state.progress(for: .focus).lockedLevelProgress
        let later = baseDate.addingTimeInterval(30 * 86_400)
        _ = engine.refresh(state: &state, at: later)
        #expect(abs(state.progress(for: .focus).lockedLevelProgress - focusAfterBonus) < 1e-6)
    }

    @Test("Short sleep without enough restorative stages does not qualify")
    func shortSleepDoesNotQualify() {
        let shortSleep = RecoveryEngine.buildSnapshot(
            restingHRSamples: [],
            hrvSamples: [],
            sleepHours: 5.5,
            restorativeSleepHours: 1.0,
            asOf: baseDate
        )
        #expect(!shortSleep.qualifiesForSleepBonus)
        #expect(!shortSleep.qualifiesForDailyRecoveryBonus)
    }

    @Test("Respiratory rate and sleeping wrist temperature baselines can qualify and stay capped to once per day")
    func respiratoryAndWristTempStayCappedOncePerDay() {
        let engine = OverloadEngine()
        var state = PlayerState.fresh(config: .default, at: baseDate)

        let respSamples = (1...5).map { day in
            BiometricSample(value: 14.0, recordedAt: baseDate.addingTimeInterval(-Double(day) * 86_400))
        } + [BiometricSample(value: 14.2, recordedAt: baseDate)]

        let wristSamples = (1...5).map { day in
            BiometricSample(value: 36.4, recordedAt: baseDate.addingTimeInterval(-Double(day) * 86_400))
        } + [BiometricSample(value: 36.5, recordedAt: baseDate)]

        let snapshot = RecoveryEngine.buildSnapshot(
            restingHRSamples: [],
            hrvSamples: [],
            respiratoryRateSamples: respSamples,
            wristTemperatureSamples: wristSamples,
            sleepHours: 7.2,
            asOf: baseDate
        )
        #expect(snapshot.qualifiesForRespiratoryBonus)
        #expect(snapshot.qualifiesForWristTempBonus)
        #expect(snapshot.qualifiesForSleepBonus)

        // First application awards exactly the single capped daily bonus (no stacking across signals).
        let first = engine.applyRecoverySnapshot(snapshot, to: &state, at: baseDate)
        #expect(first.awarded)
        #expect(abs(first.focusProgressDelta - OverloadConfig.default.recovery.dailyRecoveryFocusBonus) < 1e-6)

        // Re-applying later the same UTC day awards nothing.
        let second = engine.applyRecoverySnapshot(snapshot, to: &state, at: baseDate.addingTimeInterval(3_600))
        #expect(!second.awarded)
        #expect(second.focusProgressDelta == 0)
    }
}
