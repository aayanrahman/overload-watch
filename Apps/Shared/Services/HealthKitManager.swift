import Foundation
import HealthKit
import OverloadCore

/// Maps Overload activities (Strength, Cardio, Focus) to HealthKit workouts & mindful sessions
/// and handles authorization + historical backfill.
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
            HKCategoryType(.mindfulSession),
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
            HKCategoryType(.mindfulSession),
            HKCategoryType(.sleepAnalysis),
            HKQuantityType(.dietaryProtein),
        ]
    }

    public func requestAuthorization() async throws {
        guard isAvailable else { return }
        try await healthStore.requestAuthorization(toShare: typesToShare, read: typesToRead)
    }

    /// Fetches completed HealthKit workouts AND Mindful Minutes sessions from the last `days` days.
    public func fetchRecentWorkouts(days: Int = 30) async throws -> [WorkoutRecord] {
        guard isAvailable else { return [] }

        let startDate = Calendar.current.date(byAdding: .day, value: -max(1, days), to: .now)
            ?? Date.now.addingTimeInterval(-Double(days) * 86_400)
        let datePredicate = HKQuery.predicateForSamples(withStart: startDate, end: .now, options: .strictStartDate)

        // 1. Fetch HKWorkout samples
        let workoutDescriptor = HKSampleQueryDescriptor(
            predicates: [HKSamplePredicate.workout(datePredicate)],
            sortDescriptors: [SortDescriptor(\HKWorkout.endDate, order: .forward)]
        )
        let workouts = try await workoutDescriptor.result(for: healthStore)
        var records = workouts.compactMap { Self.convert($0) }

        // 2. Fetch Mindful Minutes samples for permanent Focus progress
        let mindfulDescriptor = HKSampleQueryDescriptor(
            predicates: [
                HKSamplePredicate.categorySample(
                    type: HKCategoryType(.mindfulSession),
                    predicate: datePredicate
                ),
            ],
            sortDescriptors: [SortDescriptor(\HKCategorySample.endDate, order: .forward)]
        )
        if let mindfulSamples = try? await mindfulDescriptor.result(for: healthStore) {
            let focusRecords = mindfulSamples.map { sample in
                WorkoutRecord(
                    healthKitUUID: sample.uuid,
                    activity: .meditation,
                    startedAt: sample.startDate,
                    endedAt: sample.endDate,
                    isBackfilled: true
                )
            }
            records.append(contentsOf: focusRecords)
        }

        return records.sorted { $0.endedAt < $1.endedAt }
    }

    /// Saves a completed Focus meditation session as an Apple Health Mindful Session.
    public func saveMindfulSession(startedAt: Date, endedAt: Date) async {
        guard isAvailable, endedAt > startedAt else { return }
        let sample = HKCategorySample(
            type: HKCategoryType(.mindfulSession),
            value: HKCategoryValue.notApplicable.rawValue,
            start: startedAt,
            end: endedAt
        )
        try? await healthStore.save(sample)
    }

    // MARK: - Activity Mapping

    public static func hkActivityType(for activity: ActivityType) -> HKWorkoutActivityType {
        switch activity {
        case .running: .running
        case .walking: .walking
        case .cycling: .cycling
        case .swimming: .swimming
        case .boxing: .boxing
        case .rowing: .rowing
        case .strengthTraining: .traditionalStrengthTraining
        case .functionalStrength: .functionalStrengthTraining
        case .meditation: .mindAndBody
        case .yoga: .yoga
        case .skillSport: .golf
        }
    }

    public static func hkLocationType(for activity: ActivityType) -> HKWorkoutSessionLocationType {
        switch activity {
        case .running, .walking, .cycling, .skillSport:
            .outdoor
        case .swimming, .boxing, .rowing, .strengthTraining, .functionalStrength, .meditation, .yoga:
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
        case .boxing, .kickboxing:
            .boxing
        case .rowing, .paddleSports, .stairClimbing, .elliptical, .jumpRope:
            .rowing
        case .traditionalStrengthTraining, .coreTraining:
            .strengthTraining
        case .functionalStrengthTraining, .highIntensityIntervalTraining:
            .functionalStrength
        case .mindAndBody:
            .meditation
        case .yoga, .pilates, .flexibility, .taiChi:
            .yoga
        case .golf, .archery, .bowling, .climbing, .fishing, .tableTennis, .martialArts, .basketball, .tennis:
            .skillSport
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
        default: nil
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
