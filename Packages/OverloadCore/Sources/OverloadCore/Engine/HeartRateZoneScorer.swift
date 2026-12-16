import Foundation

/// A single heart-rate measurement captured during a workout.
public struct HeartRateSample: Codable, Sendable, Equatable, Hashable {
    public let bpm: Double
    public let timestamp: Date

    public init(bpm: Double, timestamp: Date) {
        self.bpm = max(0, bpm)
        self.timestamp = timestamp
    }
}

/// Seconds spent in each of the 5 standard heart-rate zones during a workout.
public struct HeartRateZoneBreakdown: Codable, Sendable, Equatable, Hashable {
    public let zone1Seconds: TimeInterval
    public let zone2Seconds: TimeInterval
    public let zone3Seconds: TimeInterval
    public let zone4Seconds: TimeInterval
    public let zone5Seconds: TimeInterval

    public init(
        zone1Seconds: TimeInterval = 0,
        zone2Seconds: TimeInterval = 0,
        zone3Seconds: TimeInterval = 0,
        zone4Seconds: TimeInterval = 0,
        zone5Seconds: TimeInterval = 0
    ) {
        self.zone1Seconds = max(0, zone1Seconds)
        self.zone2Seconds = max(0, zone2Seconds)
        self.zone3Seconds = max(0, zone3Seconds)
        self.zone4Seconds = max(0, zone4Seconds)
        self.zone5Seconds = max(0, zone5Seconds)
    }

    public var totalSeconds: TimeInterval {
        zone1Seconds + zone2Seconds + zone3Seconds + zone4Seconds + zone5Seconds
    }

    public var zone2PlusSeconds: TimeInterval {
        zone2Seconds + zone3Seconds + zone4Seconds + zone5Seconds
    }

    public var zone2PlusMinutes: Double {
        zone2PlusSeconds / 60.0
    }

    public var zone2PlusFraction: Double {
        guard totalSeconds > 0 else { return 0 }
        return min(max(zone2PlusSeconds / totalSeconds, 0), 1.0)
    }
}

/// Pure heart-rate zone classification and Cardio effort scaling (duration + active energy + Zone 2+ time).
public enum HeartRateZoneScorer {
    /// Classifies a heart rate (BPM) into Zones 1...5 as a percentage of `maxHeartRate`:
    /// - Zone 1: < 60%
    /// - Zone 2: 60% ..< 70%
    /// - Zone 3: 70% ..< 80%
    /// - Zone 4: 80% ..< 90%
    /// - Zone 5: >= 90%
    public static func zone(forBPM bpm: Double, maxHeartRate: Double = 190) -> Int {
        let ratio = bpm / max(100, maxHeartRate)
        switch ratio {
        case ..<0.60: return 1
        case 0.60..<0.70: return 2
        case 0.70..<0.80: return 3
        case 0.80..<0.90: return 4
        default: return 5
        }
    }

    /// Computes time spent in Zones 1...5 from chronological heart-rate samples across a workout.
    public static func breakdown(
        samples: [HeartRateSample],
        workoutStart: Date,
        workoutEnd: Date,
        maxHeartRate: Double = 190
    ) -> HeartRateZoneBreakdown {
        let sorted = samples
            .filter { $0.bpm > 0 }
            .sorted { $0.timestamp < $1.timestamp }
        guard !sorted.isEmpty, workoutEnd > workoutStart else {
            return HeartRateZoneBreakdown()
        }

        var z1 = 0.0, z2 = 0.0, z3 = 0.0, z4 = 0.0, z5 = 0.0

        func add(_ seconds: TimeInterval, bpm: Double) {
            guard seconds > 0 else { return }
            switch zone(forBPM: bpm, maxHeartRate: maxHeartRate) {
            case 1: z1 += seconds
            case 2: z2 += seconds
            case 3: z3 += seconds
            case 4: z4 += seconds
            default: z5 += seconds
            }
        }

        for index in sorted.indices {
            let sample = sorted[index]
            let segmentStart = index == 0 ? workoutStart : sample.timestamp
            let segmentEnd = index + 1 < sorted.count ? sorted[index + 1].timestamp : workoutEnd
            let clampedStart = max(workoutStart, min(workoutEnd, segmentStart))
            let clampedEnd = max(clampedStart, min(workoutEnd, segmentEnd))
            add(clampedEnd.timeIntervalSince(clampedStart), bpm: sample.bpm)
        }

        return HeartRateZoneBreakdown(
            zone1Seconds: z1,
            zone2Seconds: z2,
            zone3Seconds: z3,
            zone4Seconds: z4,
            zone5Seconds: z5
        )
    }

    /// Computes the Cardio effort multiplier scaling by HR Zone 2+ time and active energy output.
    /// Falls back cleanly to `config.intensityMultiplier(averageHeartRate:)` when per-sample zones are unavailable.
    public static func cardioEffortMultiplier(
        durationMinutes: Double,
        activeCalories: Double,
        averageHeartRate: Double?,
        zoneBreakdown: HeartRateZoneBreakdown?,
        config: OverloadConfig
    ) -> Double {
        let hrFactor: Double
        if let zones = zoneBreakdown, zones.totalSeconds > 0 {
            let total = zones.totalSeconds
            let weighted =
                (zones.zone1Seconds * 0.72) +
                (zones.zone2Seconds * 1.00) +
                (zones.zone3Seconds * 1.15) +
                (zones.zone4Seconds * 1.28) +
                (zones.zone5Seconds * 1.35)
            hrFactor = weighted / total
        } else {
            hrFactor = config.intensityMultiplier(averageHeartRate: averageHeartRate)
        }

        let energyFactor: Double
        if activeCalories > 0 && durationMinutes > 0 {
            let kcalPerMin = activeCalories / durationMinutes
            // Reference moderate cardio burn ~8 kcal/min -> 1.0x; scales gently in [0.88, 1.20].
            let ratio = kcalPerMin / 8.0
            energyFactor = min(max(0.88 + (ratio - 0.65) * 0.28, 0.88), 1.20)
        } else {
            energyFactor = 1.0
        }

        return min(max(hrFactor * energyFactor, 0.65), 1.50)
    }
}
