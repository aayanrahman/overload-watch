import Foundation

/// A completed workout session, either live-tracked on Apple Watch or backfilled from HealthKit.
public struct WorkoutRecord: Codable, Sendable, Equatable, Hashable, Identifiable {
    public let id: UUID
    public let healthKitUUID: UUID?
    public let activity: ActivityType
    public let startedAt: Date
    public let endedAt: Date
    public let activeCalories: Double
    public let distanceMeters: Double
    public let averageHeartRate: Double?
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
