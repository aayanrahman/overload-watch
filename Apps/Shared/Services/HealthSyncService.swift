import Foundation
import HealthKit
import OverloadCore

/// Unified Apple Health sync service for Overload (watchOS & iOS).
/// Handles minimal HealthKit permissions, HKObserverQuery + HKAnchoredObjectQuery + background delivery,
/// Cardio HR zone extraction, and writing mindful sessions.
@MainActor
public final class HealthSyncService {
    public let healthStore = HKHealthStore()

    private let workoutAnchorKey = "overload.healthkit.workoutAnchor.v1"
    private let mindfulAnchorKey = "overload.healthkit.mindfulAnchor.v1"
    private var activeObserverQueries: [HKObserverQuery] = []
    private var isObserving = false

    public init() {}

    public var isAvailable: Bool {
        HKHealthStore.isHealthDataAvailable()
    }

    // MARK: - Minimal HealthKit Permissions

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
        ]
    }

    public func requestAuthorization() async throws {
        guard isAvailable else { return }
        try await healthStore.requestAuthorization(toShare: typesToShare, read: typesToRead)
    }

    // MARK: - Observer Queries & Background Delivery

    /// Starts `HKObserverQuery` observers (and background delivery where permitted) for workouts and mindful sessions.
    public func startObserving(onNewData: @escaping @MainActor () async -> Void) {
        guard isAvailable, !isObserving else { return }
        isObserving = true

        let workoutType = HKObjectType.workoutType()
        let workoutObserver = HKObserverQuery(sampleType: workoutType, predicate: nil) { _, completionHandler, error in
            guard error == nil else {
                completionHandler()
                return
            }
            Task { @MainActor in
                await onNewData()
                completionHandler()
            }
        }
        healthStore.execute(workoutObserver)
        activeObserverQueries.append(workoutObserver)

        let mindfulType = HKCategoryType(.mindfulSession)
        let mindfulObserver = HKObserverQuery(sampleType: mindfulType, predicate: nil) { _, completionHandler, error in
            guard error == nil else {
                completionHandler()
                return
            }
            Task { @MainActor in
                await onNewData()
                completionHandler()
            }
        }
        healthStore.execute(mindfulObserver)
        activeObserverQueries.append(mindfulObserver)

        // Enable background delivery where supported (silently ignored on Simulator or without entitlement).
        Task {
            try? await healthStore.enableBackgroundDelivery(for: workoutType, frequency: .immediate)
            try? await healthStore.enableBackgroundDelivery(for: mindfulType, frequency: .hourly)
        }
    }

    public func stopObserving() {
        for query in activeObserverQueries {
            healthStore.stop(query)
        }
        activeObserverQueries.removeAll()
        isObserving = false
    }

    // MARK: - Anchored Incremental Sync & Backfill

    /// Fetches newly added HealthKit workouts and mindful sessions since the last persisted `HKQueryAnchor`.
    /// When no anchor exists yet, falls back to fetching the trailing `initialDays` window and seeds the anchor.
    public func fetchAnchoredUpdates(
        initialDays: Int = 30,
        estimatedMaxHeartRate: Double = 190
    ) async throws -> [WorkoutRecord] {
        guard isAvailable else { return [] }

        let existingWorkoutAnchor = loadAnchor(forKey: workoutAnchorKey)
        let existingMindfulAnchor = loadAnchor(forKey: mindfulAnchorKey)

        // First-time sync: fetch trailing window AND establish anchors so subsequent observer wakes are incremental.
        if existingWorkoutAnchor == nil && existingMindfulAnchor == nil {
            let workoutDescriptor = HKAnchoredObjectQueryDescriptor(
                predicates: [HKSamplePredicate.workout()],
                anchor: nil
            )
            let workoutResult = try await workoutDescriptor.result(for: healthStore)
            saveAnchor(workoutResult.newAnchor, forKey: workoutAnchorKey)

            let mindfulDescriptor = HKAnchoredObjectQueryDescriptor(
                predicates: [HKSamplePredicate.categorySample(type: HKCategoryType(.mindfulSession))],
                anchor: nil
            )
            let mindfulResult = try? await mindfulDescriptor.result(for: healthStore)
            if let mindfulAnchor = mindfulResult?.newAnchor {
                saveAnchor(mindfulAnchor, forKey: mindfulAnchorKey)
            }

            let cutoff = Date.now.addingTimeInterval(-Double(max(1, initialDays)) * 86_400)
            let recentWorkouts = workoutResult.addedSamples.filter { $0.endDate >= cutoff }
            var records: [WorkoutRecord] = []
            for hkWorkout in recentWorkouts {
                if let rec = await convert(hkWorkout, isBackfilled: true, maxHeartRate: estimatedMaxHeartRate) {
                    records.append(rec)
                }
            }
            if let mindfulSamples = mindfulResult?.addedSamples {
                for sample in mindfulSamples where sample.endDate >= cutoff {
                    records.append(convertMindfulSample(sample, isBackfilled: true))
                }
            }
            return records.sorted { $0.endedAt < $1.endedAt }
        }

        // Incremental anchored fetch
        var records: [WorkoutRecord] = []

        let workoutDescriptor = HKAnchoredObjectQueryDescriptor(
            predicates: [HKSamplePredicate.workout()],
            anchor: existingWorkoutAnchor
        )
        let workoutResult = try await workoutDescriptor.result(for: healthStore)
        saveAnchor(workoutResult.newAnchor, forKey: workoutAnchorKey)

        for hkWorkout in workoutResult.addedSamples {
            if let rec = await convert(hkWorkout, isBackfilled: false, maxHeartRate: estimatedMaxHeartRate) {
                records.append(rec)
            }
        }

        let mindfulDescriptor = HKAnchoredObjectQueryDescriptor(
            predicates: [HKSamplePredicate.categorySample(type: HKCategoryType(.mindfulSession))],
            anchor: existingMindfulAnchor
        )
        if let mindfulResult = try? await mindfulDescriptor.result(for: healthStore) {
            saveAnchor(mindfulResult.newAnchor, forKey: mindfulAnchorKey)
            for sample in mindfulResult.addedSamples {
                records.append(convertMindfulSample(sample, isBackfilled: false))
            }
        }

        return records.sorted { $0.endedAt < $1.endedAt }
    }

    /// Explicitly fetches all workouts and mindful sessions from the last `days` days (for manual full backfill).
    public func fetchRecentWorkouts(
        days: Int = 30,
        estimatedMaxHeartRate: Double = 190
    ) async throws -> [WorkoutRecord] {
        guard isAvailable else { return [] }

        let startDate = Calendar.current.date(byAdding: .day, value: -max(1, days), to: .now)
            ?? Date.now.addingTimeInterval(-Double(days) * 86_400)
        let datePredicate = HKQuery.predicateForSamples(withStart: startDate, end: .now, options: .strictStartDate)

        let workoutDescriptor = HKSampleQueryDescriptor(
            predicates: [HKSamplePredicate.workout(datePredicate)],
            sortDescriptors: [SortDescriptor(\HKWorkout.endDate, order: .forward)]
        )
        let workouts = try await workoutDescriptor.result(for: healthStore)
        var records: [WorkoutRecord] = []
        for hkWorkout in workouts {
            if let rec = await convert(hkWorkout, isBackfilled: true, maxHeartRate: estimatedMaxHeartRate) {
                records.append(rec)
            }
        }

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
            records.append(contentsOf: mindfulSamples.map { convertMindfulSample($0, isBackfilled: true) })
        }

        return records.sorted { $0.endedAt < $1.endedAt }
    }

    /// Saves a completed Focus guided breathing or meditation session as an Apple Health Mindful Session.
    @discardableResult
    public func saveMindfulSession(startedAt: Date, endedAt: Date) async -> UUID? {
        guard isAvailable, endedAt > startedAt else { return nil }
        let sample = HKCategorySample(
            type: HKCategoryType(.mindfulSession),
            value: HKCategoryValue.notApplicable.rawValue,
            start: startedAt,
            end: endedAt
        )
        do {
            try await healthStore.save(sample)
            return sample.uuid
        } catch {
            return nil
        }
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
        case .hiit: .highIntensityIntervalTraining
        case .elliptical: .elliptical
        case .stairClimbing: .stairClimbing
        case .strengthTraining: .traditionalStrengthTraining
        case .functionalStrength: .functionalStrengthTraining
        case .breathing, .meditation: .mindAndBody
        case .yoga: .yoga
        case .skillSport: .golf
        }
    }

    public static func hkLocationType(for activity: ActivityType) -> HKWorkoutSessionLocationType {
        switch activity {
        case .running, .walking, .cycling, .skillSport:
            .outdoor
        case .swimming, .boxing, .rowing, .hiit, .elliptical, .stairClimbing,
             .strengthTraining, .functionalStrength, .breathing, .meditation, .yoga:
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
        case .rowing, .paddleSports:
            .rowing
        case .highIntensityIntervalTraining:
            .hiit
        case .elliptical:
            .elliptical
        case .stairClimbing, .stairs, .stepTraining:
            .stairClimbing
        case .traditionalStrengthTraining, .coreTraining:
            .strengthTraining
        case .functionalStrengthTraining:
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

    // MARK: - Private Query Helpers

    private func convert(
        _ workout: HKWorkout,
        isBackfilled: Bool,
        maxHeartRate: Double
    ) async -> WorkoutRecord? {
        guard let activity = Self.overloadActivity(for: workout.workoutActivityType) else {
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

        let distance = Self.extractDistanceMeters(from: workout, activity: activity)

        var split: MuscleSplit?
        if let rawSplit = workout.metadata?[MuscleSplit.healthKitMetadataKey] as? String {
            split = MuscleSplit(rawValue: rawSplit)
        }

        var zoneBreakdown: HeartRateZoneBreakdown?
        if activity.primaryStat == .cardio {
            zoneBreakdown = await fetchHeartRateZones(for: workout, maxHeartRate: maxHeartRate)
        }

        return WorkoutRecord(
            healthKitUUID: workout.uuid,
            activity: activity,
            startedAt: workout.startDate,
            endedAt: workout.endDate,
            activeCalories: calories,
            distanceMeters: distance,
            averageHeartRate: avgHeartRate,
            muscleSplit: split,
            heartRateZones: zoneBreakdown,
            isBackfilled: isBackfilled
        )
    }

    private func convertMindfulSample(_ sample: HKCategorySample, isBackfilled: Bool) -> WorkoutRecord {
        WorkoutRecord(
            healthKitUUID: sample.uuid,
            activity: .meditation,
            startedAt: sample.startDate,
            endedAt: sample.endDate,
            isBackfilled: isBackfilled
        )
    }

    private func fetchHeartRateZones(
        for workout: HKWorkout,
        maxHeartRate: Double
    ) async -> HeartRateZoneBreakdown? {
        let predicate = HKQuery.predicateForSamples(
            withStart: workout.startDate,
            end: workout.endDate,
            options: .strictStartDate
        )
        let descriptor = HKSampleQueryDescriptor(
            predicates: [HKSamplePredicate.quantitySample(type: HKQuantityType(.heartRate), predicate: predicate)],
            sortDescriptors: [SortDescriptor(\HKQuantitySample.startDate, order: .forward)]
        )
        guard let samples = try? await descriptor.result(for: healthStore), !samples.isEmpty else {
            return nil
        }
        let bpmUnit = HKUnit.count().unitDivided(by: .minute())
        let hrSamples = samples.map {
            HeartRateSample(bpm: $0.quantity.doubleValue(for: bpmUnit), timestamp: $0.startDate)
        }
        return HeartRateZoneScorer.breakdown(
            samples: hrSamples,
            workoutStart: workout.startDate,
            workoutEnd: workout.endDate,
            maxHeartRate: maxHeartRate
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

    private func loadAnchor(forKey key: String) -> HKQueryAnchor? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? NSKeyedUnarchiver.unarchivedObject(ofClass: HKQueryAnchor.self, from: data)
    }

    private func saveAnchor(_ anchor: HKQueryAnchor, forKey key: String) {
        if let data = try? NSKeyedArchiver.archivedData(withRootObject: anchor, requiringSecureCoding: true) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}
