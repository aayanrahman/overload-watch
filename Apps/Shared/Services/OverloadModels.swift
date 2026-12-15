import Foundation
import OverloadCore
import SwiftData

/// Persisted singleton player profile storing the authoritative encoded `PlayerState`
/// alongside indexed summary fields.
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

/// Persisted workout session entry for stat history charts and session logs.
@Model
public final class PersistedWorkout {
    @Attribute(.unique) public var workoutID: UUID
    public var healthKitUUID: UUID?
    public var activityRaw: String
    public var primaryStatRaw: String
    public var startedAt: Date
    public var endedAt: Date
    public var activeCalories: Double
    public var distanceMeters: Double
    public var averageHeartRate: Double?
    public var ringProgressDelta: Double
    public var totalXPGained: Double
    public var overloadMultiplier: Double
    public var windowLockedIn: Bool
    public var isBackfilled: Bool

    public init(
        workoutID: UUID,
        healthKitUUID: UUID? = nil,
        activityRaw: String,
        primaryStatRaw: String,
        startedAt: Date,
        endedAt: Date,
        activeCalories: Double,
        distanceMeters: Double,
        averageHeartRate: Double? = nil,
        ringProgressDelta: Double,
        totalXPGained: Double,
        overloadMultiplier: Double,
        windowLockedIn: Bool,
        isBackfilled: Bool
    ) {
        self.workoutID = workoutID
        self.healthKitUUID = healthKitUUID
        self.activityRaw = activityRaw
        self.primaryStatRaw = primaryStatRaw
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.activeCalories = activeCalories
        self.distanceMeters = distanceMeters
        self.averageHeartRate = averageHeartRate
        self.ringProgressDelta = ringProgressDelta
        self.totalXPGained = totalXPGained
        self.overloadMultiplier = overloadMultiplier
        self.windowLockedIn = windowLockedIn
        self.isBackfilled = isBackfilled
    }

    public var activity: ActivityType {
        ActivityType(rawValue: activityRaw) ?? .running
    }

    public var primaryStat: Stat {
        Stat(rawValue: primaryStatRaw) ?? activity.primaryStat
    }

    public var durationSeconds: TimeInterval {
        max(0, endedAt.timeIntervalSince(startedAt))
    }
}

/// Builds a SwiftData `ModelContainer`, using the App Group container when provisioned
/// and falling back cleanly to the local sandbox (e.g. Free Apple ID signing).
public enum OverloadContainerFactory {
    public static func makeSchema() -> Schema {
        Schema([
            PersistedProfile.self,
            PersistedWorkout.self,
        ])
    }

    public static func makeContainer(inMemory: Bool = false) -> ModelContainer {
        let schema = makeSchema()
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
