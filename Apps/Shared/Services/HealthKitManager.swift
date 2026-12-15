import Foundation
import HealthKit
import OverloadCore

/// Maps Overload activities to HealthKit workout types and handles authorization & historical backfill.
@MainActor
public final class HealthKitManager {
    public let healthStore = HKHealthStore()

    public init() {}

    public var isAvailable: Bool {
        HKHealthStore.isHealthDataAvailable()
    }

    public var typesToShare: Set<HKSampleType> {
        [
            HKObjectType.workoutType(),
            HKQuantityType(.activeEnergyBurned),
            HKQuantityType(.distanceWalkingRunning),
            HKQuantityType(.distanceCycling),
            HKQuantityType(.distanceSwimming),
        ]
    }

    public var typesToRead: Set<HKObjectType> {
        [
            HKObjectType.workoutType(),
            HKQuantityType(.heartRate),
            HKQuantityType(.activeEnergyBurned),
            HKQuantityType(.distanceWalkingRunning),
            HKQuantityType(.distanceCycling),
            HKQuantityType(.distanceSwimming),
        ]
    }

    /// Requests HealthKit read/write permissions for workouts and live workout metrics.
    public func requestAuthorization() async throws {
        guard isAvailable else { return }
        try await healthStore.requestAuthorization(toShare: typesToShare, read: typesToRead)
    }

    /// Fetches completed HealthKit workouts from the last `days` days for XP backfill.
    public func fetchRecentWorkouts(days: Int = 30) async throws -> [WorkoutRecord] {
        guard isAvailable else { return [] }

        let startDate = Calendar.current.date(byAdding: .day, value: -max(1, days), to: .now)
            ?? Date.now.addingTimeInterval(-Double(days) * 86_400)
        let datePredicate = HKQuery.predicateForSamples(withStart: startDate, end: .now, options: .strictStartDate)
        let workoutPredicate = HKSamplePredicate.workout(datePredicate)
        let sortDescriptor = SortDescriptor(\HKWorkout.endDate, order: .forward)

        let descriptor = HKSampleQueryDescriptor(
            predicates: [workoutPredicate],
            sortDescriptors: [sortDescriptor]
        )

        let samples = try await descriptor.result(for: healthStore)
        return samples.compactMap { Self.convert($0) }
    }

    // MARK: - Activity Mapping

    public static func hkActivityType(for activity: ActivityType) -> HKWorkoutActivityType {
        switch activity {
        case .running: .running
        case .walking: .walking
        case .cycling: .cycling
        case .swimming: .swimming
        case .boxing: .boxing
        case .strengthTraining: .traditionalStrengthTraining
        }
    }

    public static func hkLocationType(for activity: ActivityType) -> HKWorkoutSessionLocationType {
        switch activity {
        case .running, .walking, .cycling:
            .outdoor
        case .swimming, .boxing, .strengthTraining:
            .indoor
        }
    }

    public static func overloadActivity(for hkType: HKWorkoutActivityType) -> ActivityType? {
        switch hkType {
        case .running:
            .running
        case .walking, .hiking:
            .walking
        case .cycling:
            .cycling
        case .swimming:
            .swimming
        case .boxing, .kickboxing, .martialArts:
            .boxing
        case .traditionalStrengthTraining, .functionalStrengthTraining, .coreTraining, .highIntensityIntervalTraining:
            .strengthTraining
        default:
            nil
        }
    }

    private static func convert(_ workout: HKWorkout) -> WorkoutRecord? {
        guard let activity = overloadActivity(for: workout.workoutActivityType) else {
            return nil
        }

        let calories = workout
            .statistics(for: HKQuantityType(.activeEnergyBurned))?
            .sumQuantity()?
            .doubleValue(for: .kilocalorie()) ?? 0

        let bpmUnit = HKUnit.count().unitDivided(by: .minute())
        let avgHeartRate = workout
            .statistics(for: HKQuantityType(.heartRate))?
            .averageQuantity()?
            .doubleValue(for: bpmUnit)

        let distance = extractDistanceMeters(from: workout, activity: activity)

        return WorkoutRecord(
            healthKitUUID: workout.uuid,
            activity: activity,
            startedAt: workout.startDate,
            endedAt: workout.endDate,
            activeCalories: calories,
            distanceMeters: distance,
            averageHeartRate: avgHeartRate,
            isBackfilled: true
        )
    }

    private static func extractDistanceMeters(from workout: HKWorkout, activity: ActivityType) -> Double {
        let distanceType: HKQuantityTypeIdentifier? = switch activity {
        case .running, .walking: .distanceWalkingRunning
        case .cycling: .distanceCycling
        case .swimming: .distanceSwimming
        case .boxing, .strengthTraining: nil
        }

        if let distanceType,
           let statDistance = workout.statistics(for: HKQuantityType(distanceType))?.sumQuantity()?.doubleValue(for: .meter()),
           statDistance > 0
        {
            return statDistance
        }
        return workout.totalDistance?.doubleValue(for: .meter()) ?? 0
    }
}
