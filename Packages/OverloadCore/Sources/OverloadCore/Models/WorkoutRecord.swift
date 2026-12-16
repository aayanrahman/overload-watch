import Foundation

/// A completed workout session, either live-tracked on Apple Watch or imported from HealthKit.
public struct WorkoutRecord: Codable, Sendable, Equatable, Hashable, Identifiable {
    public let id: UUID
    public let healthKitUUID: UUID?
    public let activity: ActivityType
    public let startedAt: Date
    public let endedAt: Date
    public let activeCalories: Double
    public let distanceMeters: Double
    public let averageHeartRate: Double?
    /// Optional strength sets logged inside this session.
    public let loggedSets: [StrengthSetRecord]
    /// Optional muscle-group split for Strength sessions (also saved in HealthKit metadata).
    public let muscleSplit: MuscleSplit?
    /// Optional per-zone heart-rate breakdown for Cardio Zone 2+ scaling.
    public let heartRateZones: HeartRateZoneBreakdown?
    /// Optional start & end heart rate for Focus stress-drop bonus evaluation.
    public let startHeartRate: Double?
    public let endHeartRate: Double?
    /// True when `loggedSets` were already credited live during an active Watch Strength session.
    public let setsAlreadyCreditedLive: Bool
    public let isBackfilled: Bool

    public init(
        id: UUID = UUID(),
        healthKitUUID: UUID? = nil,
        activity: ActivityType,
        startedAt: Date,
        endedAt: Date,
        activeCalories: Double = 0,
        distanceMeters: Double = 0,
        averageHeartRate: Double? = nil,
        loggedSets: [StrengthSetRecord] = [],
        muscleSplit: MuscleSplit? = nil,
        heartRateZones: HeartRateZoneBreakdown? = nil,
        startHeartRate: Double? = nil,
        endHeartRate: Double? = nil,
        setsAlreadyCreditedLive: Bool = false,
        isBackfilled: Bool = false
    ) {
        self.id = id
        self.healthKitUUID = healthKitUUID
        self.activity = activity
        self.startedAt = startedAt
        self.endedAt = max(startedAt, endedAt)
        self.activeCalories = max(0, activeCalories)
        self.distanceMeters = max(0, distanceMeters)
        self.averageHeartRate = averageHeartRate.map { max(0, $0) }
        self.loggedSets = loggedSets
        self.muscleSplit = muscleSplit
        self.heartRateZones = heartRateZones
        self.startHeartRate = startHeartRate.map { max(0, $0) }
        self.endHeartRate = endHeartRate.map { max(0, $0) }
        self.setsAlreadyCreditedLive = setsAlreadyCreditedLive
        self.isBackfilled = isBackfilled
    }

    public var durationSeconds: TimeInterval {
        max(0, endedAt.timeIntervalSince(startedAt))
    }

    public var durationMinutes: Double {
        durationSeconds / 60.0
    }

    public var distanceKilometers: Double {
        distanceMeters / 1000.0
    }
}

/// An individual strength movement logged toward the Strength workout window.
public struct StrengthSetRecord: Codable, Sendable, Equatable, Hashable, Identifiable {
    public let id: UUID
    public let exercise: StrengthExercise
    public let sets: Int
    public let reps: Int
    public let weightKg: Double
    public let loggedAt: Date

    public init(
        id: UUID = UUID(),
        exercise: StrengthExercise,
        sets: Int = 1,
        reps: Int,
        weightKg: Double,
        loggedAt: Date = .now
    ) {
        self.id = id
        self.exercise = exercise
        self.sets = max(1, sets)
        self.reps = max(1, reps)
        self.weightKg = max(0, weightKg)
        self.loggedAt = loggedAt
    }

    /// Volume score used for progressive overload benchmarking (bodyweight uses 50 kg reference load).
    public var volumeScore: Double {
        let effectiveLoad = exercise.isBodyweight && weightKg <= 0 ? 50.0 : max(5.0, weightKg)
        return Double(sets * reps) * effectiveLoad
    }
}
