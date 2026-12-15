import Foundation
import OverloadCore
import SwiftData

/// Persisted singleton player profile storing the authoritative encoded `PlayerState`
/// alongside indexed summary fields for fast querying.
@Model
public final class PersistedProfile {
    @Attribute(.unique) public var key: String
    public var encodedState: Data
    public var playerLevel: Int
    public var totalXP: Double
    public var updatedAt: Date

    public init(
        key: String = "primary",
        encodedState: Data,
        playerLevel: Int,
        totalXP: Double,
        updatedAt: Date = .now
    ) {
        self.key = key
        self.encodedState = encodedState
        self.playerLevel = playerLevel
        self.totalXP = totalXP
        self.updatedAt = updatedAt
    }
}

/// Persisted individual workout entry for stat history charts and session logs.
@Model
public final class PersistedWorkout {
    @Attribute(.unique) public var workoutID: UUID
    public var healthKitUUID: UUID?
    public var activityRaw: String
    public var startedAt: Date
    public var endedAt: Date
    public var activeCalories: Double
    public var distanceMeters: Double
    public var averageHeartRate: Double?
    public var totalXPGained: Double
    public var cardioXP: Double
    public var enduranceXP: Double
    public var strengthXP: Double
    public var wasInsideActiveWindow: Bool
    public var isBackfilled: Bool

    public init(
        workoutID: UUID,
        healthKitUUID: UUID? = nil,
        activityRaw: String,
        startedAt: Date,
        endedAt: Date,
        activeCalories: Double,
        distanceMeters: Double,
        averageHeartRate: Double? = nil,
        totalXPGained: Double,
        cardioXP: Double,
        enduranceXP: Double,
        strengthXP: Double,
        wasInsideActiveWindow: Bool,
        isBackfilled: Bool
    ) {
        self.workoutID = workoutID
        self.healthKitUUID = healthKitUUID
        self.activityRaw = activityRaw
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.activeCalories = activeCalories
        self.distanceMeters = distanceMeters
        self.averageHeartRate = averageHeartRate
        self.totalXPGained = totalXPGained
        self.cardioXP = cardioXP
        self.enduranceXP = enduranceXP
        self.strengthXP = strengthXP
        self.wasInsideActiveWindow = wasInsideActiveWindow
        self.isBackfilled = isBackfilled
    }

    public var activity: ActivityType {
        ActivityType(rawValue: activityRaw) ?? .running
    }

    public var durationSeconds: TimeInterval {
        max(0, endedAt.timeIntervalSince(startedAt))
    }

    public func toWorkoutRecord() -> WorkoutRecord {
        WorkoutRecord(
            id: workoutID,
            healthKitUUID: healthKitUUID,
            activity: activity,
            startedAt: startedAt,
            endedAt: endedAt,
            activeCalories: activeCalories,
            distanceMeters: distanceMeters,
            averageHeartRate: averageHeartRate,
            isBackfilled: isBackfilled
        )
    }
}

/// Builds a SwiftData `ModelContainer`, using the App Group container when provisioned
/// and gracefully falling back to the local app sandbox (e.g. Free Apple ID signing).
public enum OverloadContainerFactory {
    public static let schema = Schema([
        PersistedProfile.self,
        PersistedWorkout.self,
    ])

    public static func makeContainer(inMemory: Bool = false) -> ModelContainer {
        if inMemory {
            let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
            do {
                return try ModelContainer(for: schema, configurations: [config])
            } catch {
                fatalError("Failed to create in-memory SwiftData container: \(error)")
            }
        }

        if FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: AppIdentifiers.appGroupID) != nil {
            let sharedConfig = ModelConfiguration(
                schema: schema,
                groupContainer: .identifier(AppIdentifiers.appGroupID)
            )
            if let container = try? ModelContainer(for: schema, configurations: [sharedConfig]) {
                return container
            }
        }

        let localConfig = ModelConfiguration(schema: schema)
        do {
            return try ModelContainer(for: schema, configurations: [localConfig])
        } catch {
            fatalError("Failed to create local SwiftData container: \(error)")
        }
    }
}
