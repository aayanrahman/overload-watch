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
            HKQuantityType(.restingHeartRate),
            HKQuantityType(.heartRateVariabilitySDNN),
            HKQuantityType(.respiratoryRate),
            HKQuantityType(.appleSleepingWristTemperature),
            HKQuantityType(.activeEnergyBurned),
            HKQuantityType(.distanceWalkingRunning),
            HKQuantityType(.distanceCycling),
            HKQuantityType(.distanceSwimming),
            HKCategoryType(.mindfulSession),
            HKCategoryType(.sleepAnalysis),
        ]
    }

    public func requestAuthorization() async throws {
        guard isAvailable else { return }
        try await healthStore.requestAuthorization(toShare: typesToShare, read: typesToRead)
    }

    /// True when Health write access for workouts or mindful minutes was declined. Read denials are not visible to apps.
    public var isShareAccessDenied: Bool {
        guard isAvailable else { return false }
        return healthStore.authorizationStatus(for: HKObjectType.workoutType()) == .sharingDenied
            || healthStore.authorizationStatus(for: HKCategoryType(.mindfulSession)) == .sharingDenied
    }

    // MARK: - Observer Queries & Background Delivery

    private struct UncheckedSendableCompletion: @unchecked Sendable {
        let call: () -> Void
    }

    /// HealthKit calls the observer off the main actor. Run the update on the main actor, then invoke
    /// `completionHandler` once finished so HealthKit background delivery completes cleanly under Swift 6.
    private nonisolated static func makeObserverQuery(
        sampleType: HKSampleType,
        onNewData: @escaping @MainActor () async -> Void
    ) -> HKObserverQuery {
        HKObserverQuery(sampleType: sampleType, predicate: nil) { _, completionHandler, error in
            let completion = UncheckedSendableCompletion(call: completionHandler)
            let hasError = (error != nil)
            Task {
                if !hasError {
                    await onNewData()
                }
                completion.call()
            }
        }
    }

    /// Starts `HKObserverQuery` observers (and background delivery where permitted) for workouts and mindful sessions.
    public func startObserving(onNewData: @escaping @MainActor () async -> Void) {
        guard isAvailable, !isObserving else { return }
        isObserving = true

        let workoutType = HKObjectType.workoutType()
        let workoutObserver = Self.makeObserverQuery(sampleType: workoutType, onNewData: onNewData)
        healthStore.execute(workoutObserver)
        activeObserverQueries.append(workoutObserver)

        let mindfulType = HKCategoryType(.mindfulSession)
        let mindfulObserver = Self.makeObserverQuery(sampleType: mindfulType, onNewData: onNewData)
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

        let existingWorkoutAnchorData = UserDefaults.standard.data(forKey: workoutAnchorKey)
        let existingMindfulAnchorData = UserDefaults.standard.data(forKey: mindfulAnchorKey)
        let isInitialSync = existingWorkoutAnchorData == nil && existingMindfulAnchorData == nil

        let workoutBatch = try await Self.runAnchoredWorkoutQuery(
            healthStore: healthStore,
            anchorData: isInitialSync ? nil : existingWorkoutAnchorData
        )
        if let encoded = workoutBatch.newAnchorData {
            UserDefaults.standard.set(encoded, forKey: workoutAnchorKey)
        }

        let mindfulBatch = try? await Self.runAnchoredMindfulQuery(
            healthStore: healthStore,
            anchorData: isInitialSync ? nil : existingMindfulAnchorData
        )
        if let encoded = mindfulBatch?.newAnchorData {
            UserDefaults.standard.set(encoded, forKey: mindfulAnchorKey)
        }

        let cutoff = isInitialSync
            ? Date.now.addingTimeInterval(-Double(max(1, initialDays)) * 86_400)
            : .distantPast

        var records: [WorkoutRecord] = []
        for hkWorkout in workoutBatch.samples where hkWorkout.endDate >= cutoff {
            if let rec = await convert(hkWorkout, isBackfilled: isInitialSync, maxHeartRate: estimatedMaxHeartRate) {
                records.append(rec)
            }
        }
        if let mindfulSamples = mindfulBatch?.samples {
            for sample in mindfulSamples where sample.endDate >= cutoff {
                records.append(convertMindfulSample(sample, isBackfilled: isInitialSync))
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

    /// Reads the last 30 days of resting HR, HRV (SDNN), respiratory rate, and sleeping wrist temperature,
    /// plus last night's sleep stages, and builds a snapshot against the 14-day baselines.
    /// Returns nil when Health has none of these metrics, so the daily recovery bonus stays off without data.
    public func fetchRecoverySnapshot(asOf now: Date = .now) async -> RecoverySnapshot? {
        guard isAvailable else { return nil }
        let startDate = now.addingTimeInterval(-30 * 86_400)
        let bpmUnit = HKUnit.count().unitDivided(by: .minute())
        let restingHR = await fetchBiometricSamples(
            .restingHeartRate,
            unit: bpmUnit,
            startDate: startDate,
            endDate: now
        )
        let hrv = await fetchBiometricSamples(
            .heartRateVariabilitySDNN,
            unit: .secondUnit(with: .milli),
            startDate: startDate,
            endDate: now
        )
        let respiratoryRate = await fetchBiometricSamples(
            .respiratoryRate,
            unit: bpmUnit,
            startDate: startDate,
            endDate: now
        )
        let wristTemperature = await fetchBiometricSamples(
            .appleSleepingWristTemperature,
            unit: .degreeCelsius(),
            startDate: startDate,
            endDate: now
        )
        let sleep = await fetchLastNightSleep(asOf: now)

        guard !restingHR.isEmpty
            || !hrv.isEmpty
            || !respiratoryRate.isEmpty
            || !wristTemperature.isEmpty
            || sleep.totalHours != nil
        else {
            return nil
        }

        return RecoveryEngine.buildSnapshot(
            restingHRSamples: restingHR,
            hrvSamples: hrv,
            respiratoryRateSamples: respiratoryRate,
            wristTemperatureSamples: wristTemperature,
            sleepHours: sleep.totalHours,
            restorativeSleepHours: sleep.restorativeHours,
            asOf: now
        )
    }

    private func fetchLastNightSleep(asOf now: Date) async -> (totalHours: Double?, restorativeHours: Double?) {
        let startDate = now.addingTimeInterval(-36 * 3_600)
        let predicate = HKQuery.predicateForSamples(withStart: startDate, end: now, options: [])
        let descriptor = HKSampleQueryDescriptor(
            predicates: [HKSamplePredicate.categorySample(type: HKCategoryType(.sleepAnalysis), predicate: predicate)],
            sortDescriptors: [SortDescriptor(\HKCategorySample.startDate, order: .forward)]
        )
        guard let samples = try? await descriptor.result(for: healthStore), !samples.isEmpty else {
            return (nil, nil)
        }

        var asleepSeconds: TimeInterval = 0
        var restorativeSeconds: TimeInterval = 0
        for sample in samples {
            guard let stage = HKCategoryValueSleepAnalysis(rawValue: sample.value) else { continue }
            let duration = max(0, sample.endDate.timeIntervalSince(sample.startDate))
            switch stage {
            case .asleepUnspecified, .asleepCore:
                asleepSeconds += duration
            case .asleepDeep, .asleepREM:
                asleepSeconds += duration
                restorativeSeconds += duration
            case .inBed, .awake:
                break
            @unknown default:
                break
            }
        }
        guard asleepSeconds > 0 else { return (nil, nil) }
        return (asleepSeconds / 3_600.0, restorativeSeconds > 0 ? restorativeSeconds / 3_600.0 : nil)
    }

    private func fetchBiometricSamples(
        _ identifier: HKQuantityTypeIdentifier,
        unit: HKUnit,
        startDate: Date,
        endDate: Date
    ) async -> [BiometricSample] {
        let predicate = HKQuery.predicateForSamples(withStart: startDate, end: endDate, options: [])
        let descriptor = HKSampleQueryDescriptor(
            predicates: [HKSamplePredicate.quantitySample(type: HKQuantityType(identifier), predicate: predicate)],
            sortDescriptors: [SortDescriptor(\HKQuantitySample.startDate, order: .forward)]
        )
        guard let samples = try? await descriptor.result(for: healthStore) else { return [] }
        return samples.map { BiometricSample(value: $0.quantity.doubleValue(for: unit), recordedAt: $0.startDate) }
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
        case .otherWorkout: .other
        }
    }

    public static func hkLocationType(for activity: ActivityType) -> HKWorkoutSessionLocationType {
        switch activity {
        case .running, .walking, .cycling, .skillSport:
            .outdoor
        case .swimming, .boxing, .rowing, .hiit, .elliptical, .stairClimbing, .otherWorkout,
             .strengthTraining, .functionalStrength, .breathing, .meditation, .yoga:
            .indoor
        }
    }

    /// Maps every HealthKit workout type to an Overload activity. Any type without a dedicated mapping
    /// becomes `.otherWorkout` (Cardio, capped per window) so no session is silently dropped.
    public static func overloadActivity(for hkType: HKWorkoutActivityType) -> ActivityType {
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
        case .yoga, .pilates, .flexibility, .taiChi, .preparationAndRecovery:
            .yoga
        case .golf, .archery, .bowling, .climbing, .fishing, .tableTennis, .martialArts, .basketball, .tennis:
            .skillSport
        case .americanFootball, .australianFootball, .badminton, .baseball, .cricket, .crossTraining,
             .curling, .dance, .equestrianSports, .fencing, .gymnastics, .handball, .hockey, .lacrosse,
             .play, .racquetball, .rugby, .sailing, .skatingSports, .snowSports, .soccer, .softball,
             .squash, .surfingSports, .trackAndField, .volleyball, .waterFitness, .waterPolo, .waterSports,
             .wrestling, .crossCountrySkiing, .downhillSkiing, .snowboarding, .hunting, .other:
            .otherWorkout
        default:
            .otherWorkout
        }
    }

    /// Other workouts shorter than this are usually auto-logged noise (warm-ups, stray Workout app taps).
    static let minimumOtherWorkoutSeconds: TimeInterval = 5 * 60

    // MARK: - Private Query Helpers

    private func convert(
        _ workout: HKWorkout,
        isBackfilled: Bool,
        maxHeartRate: Double
    ) async -> WorkoutRecord? {
        let activity = Self.overloadActivity(for: workout.workoutActivityType)
        let durationSeconds = workout.endDate.timeIntervalSince(workout.startDate)
        if activity.isImportOnly, durationSeconds < Self.minimumOtherWorkoutSeconds {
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

    private nonisolated static func runAnchoredWorkoutQuery(
        healthStore: HKHealthStore,
        anchorData: Data?
    ) async throws -> (samples: [HKWorkout], newAnchorData: Data?) {
        let anchor = anchorData.flatMap {
            try? NSKeyedUnarchiver.unarchivedObject(ofClass: HKQueryAnchor.self, from: $0)
        }
        let descriptor = HKAnchoredObjectQueryDescriptor(
            predicates: [HKSamplePredicate.workout()],
            anchor: anchor
        )
        let result = try await descriptor.result(for: healthStore)
        let encoded = try? NSKeyedArchiver.archivedData(
            withRootObject: result.newAnchor,
            requiringSecureCoding: true
        )
        return (result.addedSamples, encoded)
    }

    private nonisolated static func runAnchoredMindfulQuery(
        healthStore: HKHealthStore,
        anchorData: Data?
    ) async throws -> (samples: [HKCategorySample], newAnchorData: Data?) {
        let anchor = anchorData.flatMap {
            try? NSKeyedUnarchiver.unarchivedObject(ofClass: HKQueryAnchor.self, from: $0)
        }
        let descriptor = HKAnchoredObjectQueryDescriptor(
            predicates: [HKSamplePredicate.categorySample(type: HKCategoryType(.mindfulSession))],
            anchor: anchor
        )
        let result = try await descriptor.result(for: healthStore)
        let encoded = try? NSKeyedArchiver.archivedData(
            withRootObject: result.newAnchor,
            requiringSecureCoding: true
        )
        return (result.addedSamples, encoded)
    }
}
