import Foundation

/// Pure recovery baseline, daily recovery bonus, and stress-drop bonus calculations for Focus.
public enum RecoveryEngine {
    /// Computes the arithmetic mean of valid positive samples within the trailing `windowDays` window.
    public static func computeBaseline(
        samples: [BiometricSample],
        windowDays: Int = 14,
        asOf now: Date
    ) -> Double? {
        let cutoff = now.addingTimeInterval(-Double(max(1, windowDays)) * 86_400)
        let valid = samples.filter { $0.value > 0 && $0.recordedAt >= cutoff && $0.recordedAt <= now }
        guard !valid.isEmpty else { return nil }
        let sum = valid.reduce(0.0) { $0 + $1.value }
        return sum / Double(valid.count)
    }

    /// Builds a `RecoverySnapshot` from raw biometric samples using a rolling `windowDays` (default 14d) baseline.
    public static func buildSnapshot(
        restingHRSamples: [BiometricSample],
        hrvSamples: [BiometricSample],
        respiratoryRateSamples: [BiometricSample] = [],
        sleepHours: Double? = nil,
        windowDays: Int = 14,
        asOf now: Date
    ) -> RecoverySnapshot {
        let validRHR = restingHRSamples
            .filter { $0.value > 0 && $0.recordedAt <= now }
            .sorted { $0.recordedAt < $1.recordedAt }
        let validHRV = hrvSamples
            .filter { $0.value > 0 && $0.recordedAt <= now }
            .sorted { $0.recordedAt < $1.recordedAt }
        let validResp = respiratoryRateSamples
            .filter { $0.value > 0 && $0.recordedAt <= now }
            .sorted { $0.recordedAt < $1.recordedAt }

        let latestRHR = validRHR.last?.value
        let latestHRV = validHRV.last?.value
        let latestResp = validResp.last?.value

        let rhrBaseline = computeBaseline(samples: validRHR, windowDays: windowDays, asOf: now)
        let hrvBaseline = computeBaseline(samples: validHRV, windowDays: windowDays, asOf: now)

        return RecoverySnapshot(
            restingHeartRateBPM: latestRHR,
            restingHeartRateBaselineBPM: rhrBaseline,
            hrvSDNNMilliseconds: latestHRV,
            hrvBaselineMilliseconds: hrvBaseline,
            respiratoryRateBrPM: latestResp,
            sleepHoursLastNight: sleepHours.map { max(0, $0) },
            sampledAt: now
        )
    }

    /// Evaluates whether heart rate fell enough during a Focus session to earn a stress-drop bonus.
    public static func evaluateStressDropBonus(
        startHeartRate: Double?,
        endHeartRate: Double?,
        config: RecoveryBonusConfig
    ) -> StressDropBonus? {
        guard let start = startHeartRate, let end = endHeartRate, start > 0, end > 0 else {
            return nil
        }
        let drop = start - end
        guard drop >= config.minimumStressDropBPM else {
            return nil
        }
        // Scales smoothly from minimumStressDropBPM up to 15 BPM drop.
        let fullDropSpan = max(1.0, 15.0 - config.minimumStressDropBPM)
        let normalized = min(max((drop - config.minimumStressDropBPM) / fullDropSpan, 0), 1.0)
        // Minimum 35% of max bonus once threshold is crossed, scaling to 100% at full drop.
        let scale = 0.35 + 0.65 * normalized

        return StressDropBonus(
            startHeartRateBPM: start,
            endHeartRateBPM: end,
            dropBPM: drop,
            focusProgressBonus: config.maxStressDropFocusBonus * scale,
            xpBonus: (config.maxStressDropXPBonus * scale).rounded()
        )
    }

    /// Human-readable reason describing why a snapshot qualified for the daily recovery bonus.
    public static func recoveryBonusReason(for snapshot: RecoverySnapshot) -> String? {
        switch (snapshot.qualifiesForRestingHRBonus, snapshot.qualifiesForHRVBonus) {
        case (true, true):
            "Resting HR at/below baseline & HRV above baseline"
        case (true, false):
            "Resting HR at or below 14-day baseline"
        case (false, true):
            "HRV above 14-day baseline"
        case (false, false):
            nil
        }
    }

    /// Deterministic UTC calendar day key (`YYYY-MM-DD`) used to award the daily recovery bonus at most once per day.
    public static func utcDayKey(for date: Date) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        let y = comps.year ?? 1970
        let m = comps.month ?? 1
        let d = comps.day ?? 1
        return String(format: "%04d-%02d-%02d", y, m, d)
    }
}
