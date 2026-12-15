import Foundation
import Observation
import OverloadCore
import SwiftData

#if canImport(WidgetKit)
import WidgetKit
#endif

/// Observable single source of truth for the Watch and Companion apps.
/// Coordinates `OverloadEngine`, SwiftData persistence, HealthKit backfill,
/// WatchConnectivity sync, and WidgetKit complication snapshots.
@MainActor
@Observable
public final class OverloadStore {
    public private(set) var playerState: PlayerState
    public private(set) var recentWorkouts: [PersistedWorkout] = []
    public private(set) var isSyncingHealthKit: Bool = false
    public private(set) var lastBackfillSummary: BackfillSummary?
    public private(set) var lastStatusMessage: String?

    public let engine: OverloadEngine
    public let healthKit: HealthKitManager
    private let connectivity: WatchConnectivityBridge
    private let modelContext: ModelContext
    private var lastPersistedTimestamp: Date = .distantPast

    public init(
        modelContext: ModelContext,
        config: OverloadConfig = .default,
        healthKit: HealthKitManager = HealthKitManager(),
        connectivity: WatchConnectivityBridge = WatchConnectivityBridge()
    ) {
        self.modelContext = modelContext
        self.engine = OverloadEngine(config: config)
        self.healthKit = healthKit
        self.connectivity = connectivity
        self.playerState = PlayerState.fresh(config: config, at: .now)

        loadFromSwiftData()
        refreshState(at: .now)

        self.connectivity.onReceiveRemoteState = { [weak self] remoteState, remoteTimestamp in
            self?.mergeRemoteState(remoteState, updatedAt: remoteTimestamp)
        }
        self.connectivity.activate()
    }

    // MARK: - Window & Decay Tick

    /// Advances window state (expiry / cooldown rollover) and evaluates gentle decay.
    public func refreshState(at now: Date = .now) {
        var mutable = playerState
        let (windowEvent, decayReport) = engine.refresh(state: &mutable, at: now)
        if mutable != playerState {
            playerState = mutable
            persistAndBroadcast(at: now)
        } else {
            publishWidgetSnapshot(at: now)
        }

        if windowEvent.missedWindow != nil {
            lastStatusMessage = "Window missed — cooldown active"
        } else if windowEvent.openedNewWindow != nil {
            lastStatusMessage = "New workout window open"
        } else if decayReport.didDecay {
            lastStatusMessage = "Targets eased slightly after rest"
        }
    }

    /// Moves a `.completed` or `.missed` window into `.cooldown` so the home screen
    /// shows the live countdown to the next available window.
    public func acknowledgeWindowTransition(at now: Date = .now) {
        var mutable = playerState
        _ = engine.beginCooldown(state: &mutable, at: now)
        playerState = mutable
        persistAndBroadcast(at: now)
    }

    /// Finishes the current window when all rings are filled (if auto-complete is disabled)
    /// or forces completion if explicitly triggered.
    @discardableResult
    public func finishActiveWindow(requireAllRingsFilled: Bool = true, at now: Date = .now) -> Bool {
        var mutable = playerState
        let result = engine.finishActiveWindow(
            state: &mutable,
            at: now,
            requireAllRingsFilled: requireAllRingsFilled
        )
        if result.completed {
            playerState = mutable
            persistAndBroadcast(at: now)
        }
        return result.completed
    }

    // MARK: - Recording Workouts

    /// Applies a finished workout, updates SwiftData, refreshes widgets, and syncs to paired device.
    public func recordCompletedWorkout(_ workout: WorkoutRecord, at now: Date = .now) -> WorkoutRewardSummary {
        var mutable = playerState
        let summary = engine.applyWorkout(workout, to: &mutable, at: now)
        playerState = mutable

        if summary.totalXPGained > 0 || workout.durationSeconds > 0 {
            let entry = PersistedWorkout(
                workoutID: workout.id,
                healthKitUUID: workout.healthKitUUID,
                activityRaw: workout.activity.rawValue,
                startedAt: workout.startedAt,
                endedAt: workout.endedAt,
                activeCalories: workout.activeCalories,
                distanceMeters: workout.distanceMeters,
                averageHeartRate: workout.averageHeartRate,
                totalXPGained: summary.totalXPGained,
                cardioXP: summary.xpGainedByStat[.cardio] ?? 0,
                enduranceXP: summary.xpGainedByStat[.endurance] ?? 0,
                strengthXP: summary.xpGainedByStat[.strength] ?? 0,
                wasInsideActiveWindow: summary.wasInsideActiveWindow,
                isBackfilled: workout.isBackfilled
            )
            modelContext.insert(entry)
        }

        persistAndBroadcast(at: now)
        reloadRecentWorkouts()
        return summary
    }

    // MARK: - HealthKit Authorization & Backfill

    public func requestHealthKitAuthorization() async {
        do {
            try await healthKit.requestAuthorization()
            lastStatusMessage = "HealthKit connected"
        } catch {
            lastStatusMessage = "HealthKit error: \(error.localizedDescription)"
        }
    }

    /// Reads historical Apple Health workouts and backfills XP, levels, and achievements.
    public func backfillFromHealthKit(days: Int = 30) async {
        guard !isSyncingHealthKit else { return }
        isSyncingHealthKit = true
        defer { isSyncingHealthKit = false }

        do {
            try await healthKit.requestAuthorization()
            let records = try await healthKit.fetchRecentWorkouts(days: days)
            let now = Date.now

            var mutable = playerState
            let existingIDs = mutable.processedHealthKitUUIDs
            let summary = engine.backfillWorkouts(records, into: &mutable, at: now)
            playerState = mutable
            lastBackfillSummary = summary

            for record in records {
                if let hkID = record.healthKitUUID, existingIDs.contains(hkID) {
                    continue
                }
                let est = engine.estimateLiveGain(
                    activity: record.activity,
                    durationSeconds: record.durationSeconds,
                    activeCalories: record.activeCalories,
                    distanceMeters: record.distanceMeters,
                    averageHeartRate: record.averageHeartRate,
                    state: PlayerState.fresh(config: engine.config)
                )
                let backfilledXP = est.estimatedXP * engine.config.backfillXPMultiplier
                let profile = engine.config.profile(for: record.activity)
                let weights = profile.normalizedWeights
                let entry = PersistedWorkout(
                    workoutID: record.id,
                    healthKitUUID: record.healthKitUUID,
                    activityRaw: record.activity.rawValue,
                    startedAt: record.startedAt,
                    endedAt: record.endedAt,
                    activeCalories: record.activeCalories,
                    distanceMeters: record.distanceMeters,
                    averageHeartRate: record.averageHeartRate,
                    totalXPGained: backfilledXP,
                    cardioXP: backfilledXP * (weights[.cardio] ?? 0),
                    enduranceXP: backfilledXP * (weights[.endurance] ?? 0),
                    strengthXP: backfilledXP * (weights[.strength] ?? 0),
                    wasInsideActiveWindow: false,
                    isBackfilled: true
                )
                modelContext.insert(entry)
            }

            persistAndBroadcast(at: now)
            reloadRecentWorkouts()

            if summary.importedCount > 0 {
                lastStatusMessage = "Imported \(summary.importedCount) workout\(summary.importedCount == 1 ? "" : "s") (+\(Int(summary.totalXPGained)) XP)"
            } else {
                lastStatusMessage = "All recent HealthKit workouts already synced"
            }
        } catch {
            lastStatusMessage = "Backfill failed: \(error.localizedDescription)"
        }
    }

    // MARK: - Simulator & Debug Helpers

    /// Logs a realistic synthetic workout so users can test the full ring-fill, level-up,
    /// and cooldown loop inside the Watch / iOS Simulator without live biometric sensors.
    public func logSimulatedWorkout(
        activity: ActivityType,
        durationMinutes: Double = 25
    ) -> WorkoutRewardSummary {
        let now = Date.now
        let start = now.addingTimeInterval(-durationMinutes * 60)
        let record = WorkoutRecord(
            activity: activity,
            startedAt: start,
            endedAt: now,
            activeCalories: durationMinutes * 10.5,
            distanceMeters: activity == .running || activity == .cycling ? durationMinutes * 165 : 0,
            averageHeartRate: 156,
            isBackfilled: false
        )
        return recordCompletedWorkout(record, at: now)
    }

    /// Fast-forwards cooldown on Simulator/debug to open the next workout window immediately.
    public func debugSkipCooldownToNextWindow() {
        guard let window = playerState.currentWindow else { return }
        let future = window.cooldownEndsAt.addingTimeInterval(5)
        refreshState(at: future)
    }

    // MARK: - Persistence & Sync Internals

    private func loadFromSwiftData() {
        var descriptor = FetchDescriptor<PersistedProfile>(
            predicate: #Predicate { $0.key == "primary" }
        )
        descriptor.fetchLimit = 1

        if let existing = try? modelContext.fetch(descriptor).first,
           let decoded = try? JSONDecoder().decode(PlayerState.self, from: existing.encodedState)
        {
            playerState = decoded
            lastPersistedTimestamp = existing.updatedAt
        } else {
            persistProfileOnly(at: .now)
        }

        reloadRecentWorkouts()
    }

    private func reloadRecentWorkouts() {
        var descriptor = FetchDescriptor<PersistedWorkout>(
            sortBy: [SortDescriptor(\.endedAt, order: .reverse)]
        )
        descriptor.fetchLimit = 100
        recentWorkouts = (try? modelContext.fetch(descriptor)) ?? []
    }

    private func persistAndBroadcast(at now: Date) {
        persistProfileOnly(at: now)
        publishWidgetSnapshot(at: now)
        connectivity.pushState(playerState, updatedAt: now)
    }

    private func persistProfileOnly(at now: Date) {
        guard let encoded = try? JSONEncoder().encode(playerState) else { return }
        var descriptor = FetchDescriptor<PersistedProfile>(
            predicate: #Predicate { $0.key == "primary" }
        )
        descriptor.fetchLimit = 1

        if let existing = try? modelContext.fetch(descriptor).first {
            existing.encodedState = encoded
            existing.playerLevel = playerState.playerLevel
            existing.totalXP = playerState.totalXP
            existing.updatedAt = now
        } else {
            let profile = PersistedProfile(
                encodedState: encoded,
                playerLevel: playerState.playerLevel,
                totalXP: playerState.totalXP,
                updatedAt: now
            )
            modelContext.insert(profile)
        }

        try? modelContext.save()
        lastPersistedTimestamp = now
    }

    private func publishWidgetSnapshot(at now: Date) {
        let snapshot = WidgetSnapshot.from(state: playerState, at: now)
        WidgetSnapshotStore.save(snapshot)
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadTimelines(ofKind: AppIdentifiers.widgetKind)
        #endif
    }

    private func mergeRemoteState(_ remote: PlayerState, updatedAt: Date) {
        // Adopt remote state when it is newer or has strictly more XP/workouts
        if updatedAt > lastPersistedTimestamp || remote.totalXP > playerState.totalXP {
            playerState = remote
            persistProfileOnly(at: updatedAt)
            publishWidgetSnapshot(at: .now)
        }
    }
}
