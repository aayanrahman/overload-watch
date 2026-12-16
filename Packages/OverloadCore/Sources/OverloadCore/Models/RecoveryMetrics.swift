import Foundation

/// A single timestamped biometric sample read from Apple Health (e.g., resting HR, HRV, respiratory rate).
public struct BiometricSample: Codable, Sendable, Equatable, Hashable {
    public let value: Double
    public let recordedAt: Date

    public init(value: Double, recordedAt: Date) {
        self.value = value
        self.recordedAt = recordedAt
    }
}

/// Snapshot of recovery biometrics compared against rolling 14-day personal baselines.
public struct RecoverySnapshot: Codable, Sendable, Equatable, Hashable {
    public let restingHeartRateBPM: Double?
    public let restingHeartRateBaselineBPM: Double?
    public let hrvSDNNMilliseconds: Double?
    public let hrvBaselineMilliseconds: Double?
    public let respiratoryRateBrPM: Double?
    public let respiratoryRateBaselineBrPM: Double?
    public let wristTemperatureCelsius: Double?
    public let wristTemperatureBaselineCelsius: Double?
    public let sleepHoursLastNight: Double?
    public let restorativeSleepHoursLastNight: Double?
    public let sampledAt: Date

    public init(
        restingHeartRateBPM: Double? = nil,
        restingHeartRateBaselineBPM: Double? = nil,
        hrvSDNNMilliseconds: Double? = nil,
        hrvBaselineMilliseconds: Double? = nil,
        respiratoryRateBrPM: Double? = nil,
        respiratoryRateBaselineBrPM: Double? = nil,
        wristTemperatureCelsius: Double? = nil,
        wristTemperatureBaselineCelsius: Double? = nil,
        sleepHoursLastNight: Double? = nil,
        restorativeSleepHoursLastNight: Double? = nil,
        sampledAt: Date = .now
    ) {
        self.restingHeartRateBPM = restingHeartRateBPM
        self.restingHeartRateBaselineBPM = restingHeartRateBaselineBPM
        self.hrvSDNNMilliseconds = hrvSDNNMilliseconds
        self.hrvBaselineMilliseconds = hrvBaselineMilliseconds
        self.respiratoryRateBrPM = respiratoryRateBrPM
        self.respiratoryRateBaselineBrPM = respiratoryRateBaselineBrPM
        self.wristTemperatureCelsius = wristTemperatureCelsius
        self.wristTemperatureBaselineCelsius = wristTemperatureBaselineCelsius
        self.sleepHoursLastNight = sleepHoursLastNight
        self.restorativeSleepHoursLastNight = restorativeSleepHoursLastNight
        self.sampledAt = sampledAt
    }

    /// Difference from 14-day resting HR baseline (negative or zero indicates good recovery).
    public var restingHRDeltaBPM: Double? {
        guard let current = restingHeartRateBPM, let baseline = restingHeartRateBaselineBPM else {
            return nil
        }
        return current - baseline
    }

    /// Difference from 14-day HRV SDNN baseline (positive indicates strong recovery).
    public var hrvDeltaMilliseconds: Double? {
        guard let current = hrvSDNNMilliseconds, let baseline = hrvBaselineMilliseconds else {
            return nil
        }
        return current - baseline
    }

    /// True when latest resting HR is at or below the 14-day baseline.
    public var qualifiesForRestingHRBonus: Bool {
        guard let current = restingHeartRateBPM, let baseline = restingHeartRateBaselineBPM else {
            return false
        }
        return current <= baseline + 1e-6
    }

    /// True when latest HRV (SDNN) is strictly above the 14-day baseline.
    public var qualifiesForHRVBonus: Bool {
        guard let current = hrvSDNNMilliseconds, let baseline = hrvBaselineMilliseconds else {
            return false
        }
        return current > baseline + 1e-6
    }

    /// True when last night's sleep reached at least 7 hours (or 6+ hours with 1.5h+ deep/REM).
    public var qualifiesForSleepBonus: Bool {
        guard let sleep = sleepHoursLastNight else { return false }
        if sleep >= 7.0 - 1e-6 { return true }
        if sleep >= 6.0 - 1e-6, let restorative = restorativeSleepHoursLastNight, restorative >= 1.5 - 1e-6 {
            return true
        }
        return false
    }

    /// True when latest respiratory rate is at or near the 14-day baseline (within +0.5 BrPM).
    public var qualifiesForRespiratoryBonus: Bool {
        guard let current = respiratoryRateBrPM, let baseline = respiratoryRateBaselineBrPM else {
            return false
        }
        return current <= baseline + 0.5 + 1e-6
    }

    /// True when latest sleeping wrist temperature is within ±0.5 °C of the 14-day baseline.
    public var qualifiesForWristTempBonus: Bool {
        guard let current = wristTemperatureCelsius, let baseline = wristTemperatureBaselineCelsius else {
            return false
        }
        return abs(current - baseline) <= 0.5 + 1e-6
    }

    /// True when any recovery signal (resting HR, HRV, sleep, respiratory rate, or wrist temperature)
    /// meets the daily recovery bonus criteria.
    public var qualifiesForDailyRecoveryBonus: Bool {
        qualifiesForRestingHRBonus
            || qualifiesForHRVBonus
            || qualifiesForSleepBonus
            || qualifiesForRespiratoryBonus
            || qualifiesForWristTempBonus
    }

    public var statusLabel: String {
        if qualifiesForRestingHRBonus && qualifiesForHRVBonus {
            return "Peak Recovery"
        }
        if qualifiesForDailyRecoveryBonus {
            return "Recovered"
        }
        if restingHeartRateBPM != nil
            || hrvSDNNMilliseconds != nil
            || sleepHoursLastNight != nil
            || respiratoryRateBrPM != nil
            || wristTemperatureCelsius != nil
        {
            return "Building Baseline"
        }
        return "No Biometrics Yet"
    }
}

/// Outcome of evaluating and applying the once-per-day Focus recovery bonus.
public struct DailyRecoveryBonusOutcome: Sendable, Equatable {
    public let awarded: Bool
    public let reason: String?
    public let focusProgressDelta: Double
    public let xpGained: Double
    public let statLeveledUp: ClosedRange<Int>?

    public init(
        awarded: Bool,
        reason: String? = nil,
        focusProgressDelta: Double = 0,
        xpGained: Double = 0,
        statLeveledUp: ClosedRange<Int>? = nil
    ) {
        self.awarded = awarded
        self.reason = reason
        self.focusProgressDelta = focusProgressDelta
        self.xpGained = xpGained
        self.statLeveledUp = statLeveledUp
    }
}

/// Bonus Focus progress awarded when heart rate drops during a guided breathing or meditation session.
public struct StressDropBonus: Codable, Sendable, Equatable, Hashable {
    public let startHeartRateBPM: Double
    public let endHeartRateBPM: Double
    public let dropBPM: Double
    public let focusProgressBonus: Double
    public let xpBonus: Double

    public init(
        startHeartRateBPM: Double,
        endHeartRateBPM: Double,
        dropBPM: Double,
        focusProgressBonus: Double,
        xpBonus: Double
    ) {
        self.startHeartRateBPM = startHeartRateBPM
        self.endHeartRateBPM = endHeartRateBPM
        self.dropBPM = dropBPM
        self.focusProgressBonus = focusProgressBonus
        self.xpBonus = xpBonus
    }
}
