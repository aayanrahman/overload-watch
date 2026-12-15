import Foundation
import Observation
import OverloadCore
import SwiftData

#if canImport(WidgetKit)
import WidgetKit
#endif

/// Observable single source of truth for the Watch and Companion apps.
@MainActor
@Observable
public final class OverloadStore {
    public private(set) var playerState: PlayerState
    public private(set) var recentWorkouts: [PersistedWorkout] = []
    public private(set) var isSyncingHealthKit: Bool = false
    public private(set) var lastBackfillSummary: BackfillSummary?
    public private(set) var lastStatusMessage: String?
    /// Surfaced when missed-window decay drops a stat level ("Strength dropped a level").
    public var levelDropBannerMessage: String?
    /// Persisted toggle for Overload's synthesized sound effects (default on; respects Silent Mode).
    public var isSoundEnabled: Bool {
        didSet {
            soundEngine.isSoundEnabled = isSoundEnabled
        }
    }

    public let engine: OverloadEngine
    public let healthKit: HealthKitManager
    public let soundEngine: SoundEngine
    private let connectivity: WatchConnectivityBridge
    private let modelContext: ModelContext
    private var lastPersistedTimestamp: Date = .distantPast

    public init(
        modelContext: ModelContext,
        config: OverloadConfig = .default,
        healthKit: HealthKitManager = HealthKitManager(),
        connectivity: WatchConnectivityBridge = WatchConnectivityBridge(),
        soundEngine: SoundEngine? = nil,
        demoScene: DemoScene? = nil
    ) {
        self.modelContext = modelContext
        self.engine = OverloadEngine(config: config)
        self.healthKit = healthKit
        self.connectivity = connectivity
        let resolvedSoundEngine = soundEngine ?? SoundEngine(suppressed: demoScene != nil)
        self.soundEngine = resolvedSoundEngine
        self.isSoundEnabled = resolvedSoundEngine.isSoundEnabled

        if let demoScene {
            let now = Date.now
            self.playerState = demoScene.makePlayerState(config: config, at: now)
            let seededWorkouts = demoScene.makeDemoWorkouts(at: now)
            for workout in seededWorkouts {
                modelContext.insert(workout)
            }
            self.recentWorkouts = seededWorkouts
            return
        }

        self.playerState = PlayerState.fresh(config: config, at: .now)

        loadFromSwiftData()
        refreshState(at: .now)

        self.connectivity.onReceiveRemoteState = { [weak self] remoteState, remoteTimestamp in
            self?.mergeRemoteState(remoteState, updatedAt: remoteTimestamp)
        }
        self.connectivity.activate()
    }

    // MARK: - Window Refresh, Lock-In & Recovery

    public func playFeedback(_ event: FeedbackEvent) {
        soundEngine.play(event)
    }

    public func refreshState(at now: Date = .now) {
        var mutable = playerState
        let report = engine.refresh(state: &mutable, at: now)
        let stateChanged = mutable != playerState
        if stateChanged {
            playerState = mutable
            persistAndBroadcast(at: now)
        } else {
            publishWidgetSnapshot(at: now)
        }

        if stateChanged, let event = FeedbackMapper.event(for: report) {
            soundEngine.play(event)
        }

        if let lostStat = report.lostLevelStats.first {
            levelDropBannerMessage = "\(lostStat.displayName) — You dropped a level."
            lastStatusMessage = levelDropBannerMessage
        } else if !report.abandonedUnbankedStats.isEmpty {
            lastStatusMessage = "Session unfinished — unbanked gains cleared."
        } else if let closing = report.closingSoonStats.first {
            lastStatusMessage = "\(closing.cardTitle) — Window closing soon..."
        } else if let opened = report.openedWindows.first {
            lastStatusMessage = "\(opened.stat.cardTitle) — Window open."
        }
    }

    public func acknowledgeWindowTransition(for stat: Stat, at now: Date = .now) {
        var mutable = playerState
        _ = engine.acknowledgeWindowTransition(for: stat, state: &mutable, at: now)
        playerState = mutable
        persistAndBroadcast(at: now)
    }

    @discardableResult
    public func applyRecoveryShortcut(for stat: Stat, at now: Date = .now) -> TimeInterval? {
        var mutable = playerState
        guard let saved = engine.applyRecoveryShortcut(for: stat, state: &mutable, at: now) else {
            return nil
        }
        playerState = mutable
        lastStatusMessage = "Recovery fuel logged — cooldown shortened."
        persistAndBroadcast(at: now)
        return saved
    }

    public func setRestFreeze(days: Int?) {
        var mutable = playerState
        if let days, days > 0 {
            let until = Date.now.addingTimeInterval(Double(days) * 86_400)
            engine.setRestFreeze(until: until, state: &mutable)
            lastStatusMessage = "Rest freeze active for \(days)d."
        } else {
            engine.setRestFreeze(until: nil, state: &mutable)
            lastStatusMessage = "Rest freeze cleared."
        }
        playerState = mutable
        persistAndBroadcast(at: .now)
    }

    // MARK: - Strength Set Logging & Completed Workouts

    public func logStrengthSet(_ setRecord: StrengthSetRecord, at now: Date = .now) -> StrengthSetOutcome {
        var mutable = playerState
        let outcome = engine.logStrengthSet(setRecord, to: &mutable, at: now)
        playerState = mutable
        soundEngine.play(FeedbackMapper.event(for: outcome))

        if case .logged(let delta, let xp, let mult, let lockedIn, _, _) = outcome {
            let entry = PersistedWorkout(
                workoutID: setRecord.id,
                healthKitUUID: nil,
                activityRaw: ActivityType.strengthTraining.rawValue,
                primaryStatRaw: Stat.strength.rawValue,
                startedAt: now,
                endedAt: now,
                activeCalories: Double(setRecord.sets * setRecord.reps) * 0.6,
                distanceMeters: 0,
                averageHeartRate: nil,
                ringProgressDelta: delta,
                totalXPGained: xp,
                overloadMultiplier: mult,
                windowLockedIn: lockedIn,
                isBackfilled: false
            )
            modelContext.insert(entry)
            persistAndBroadcast(at: now)
            reloadRecentWorkouts()
        }

        return outcome
    }

    public func recordCompletedWorkout(_ workout: WorkoutRecord, at now: Date = .now) -> WorkoutRewardSummary {
        var mutable = playerState
        let summary = engine.applyWorkout(workout, to: &mutable, at: now)
        playerState = mutable

        if !workout.isBackfilled, let event = FeedbackMapper.event(for: summary) {
            soundEngine.play(event)
        }

        if summary.totalXPGained > 0 || summary.ringProgressDelta > 0 || workout.durationSeconds > 0 {
            let entry = PersistedWorkout(
                workoutID: workout.id,
                healthKitUUID: workout.healthKitUUID,
                activityRaw: workout.activity.rawValue,
                primaryStatRaw: summary.primaryStat.rawValue,
                startedAt: workout.startedAt,
                endedAt: workout.endedAt,
                activeCalories: workout.activeCalories,
                distanceMeters: workout.distanceMeters,
                averageHeartRate: workout.averageHeartRate,
                ringProgressDelta: summary.ringProgressDelta,
                totalXPGained: summary.totalXPGained,
                overloadMultiplier: summary.overloadMultiplier,
                windowLockedIn: summary.windowLockedIn,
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
        } catch {
            lastStatusMessage = "HealthKit error: \(error.localizedDescription)"
        }
    }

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
                let profile = engine.config.profile(for: record.activity)
                let est = engine.estimateLiveGain(
                    activity: record.activity,
                    durationSeconds: record.durationSeconds,
                    activeCalories: record.activeCalories,
                    averageHeartRate: record.averageHeartRate,
                    state: PlayerState.fresh(config: engine.config)
                )
                let entry = PersistedWorkout(
                    workoutID: record.id,
                    healthKitUUID: record.healthKitUUID,
                    activityRaw: record.activity.rawValue,
                    primaryStatRaw: profile.primaryStat.rawValue,
                    startedAt: record.startedAt,
                    endedAt: record.endedAt,
                    activeCalories: record.activeCalories,
                    distanceMeters: record.distanceMeters,
                    averageHeartRate: record.averageHeartRate,
                    ringProgressDelta: est.estimatedRingDelta,
                    totalXPGained: est.estimatedXP * engine.config.backfillXPMultiplier,
                    overloadMultiplier: 1.0,
                    windowLockedIn: false,
                    isBackfilled: true
                )
                modelContext.insert(entry)
            }

            persistAndBroadcast(at: now)
            reloadRecentWorkouts()

            if summary.importedCount > 0 {
                lastStatusMessage = "Synced \(summary.importedCount) workout\(summary.importedCount == 1 ? "" : "s") (+\(Int(summary.totalXPGained)) XP)"
            } else {
                lastStatusMessage = "All recent HealthKit sessions already synced."
            }
        } catch {
            lastStatusMessage = "Backfill failed: \(error.localizedDescription)"
        }
    }

    // MARK: - Simulator Testing Helpers

    public func logSimulatedWorkout(activity: ActivityType, durationMinutes: Double = 24) -> WorkoutRewardSummary {
        let now = Date.now
        let start = now.addingTimeInterval(-durationMinutes * 60)
        let record = WorkoutRecord(
            activity: activity,
            startedAt: start,
            endedAt: now,
            activeCalories: durationMinutes * 10.5,
            distanceMeters: activity == .running || activity == .cycling ? durationMinutes * 165 : 0,
            averageHeartRate: activity.primaryStat == .focus ? nil : 158,
            isBackfilled: false
        )
        return recordCompletedWorkout(record, at: now)
    }

    public func debugAdvanceCooldown(for stat: Stat) {
        guard let window = playerState.window(for: stat) else { return }
        refreshState(at: window.cooldownEndsAt.addingTimeInterval(5))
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
        let snapshot = WidgetSnapshot.from(state: playerState, config: engine.config, at: now)
        WidgetSnapshotStore.save(snapshot)
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadTimelines(ofKind: AppIdentifiers.widgetKind)
        #endif
    }

    private func mergeRemoteState(_ remote: PlayerState, updatedAt: Date) {
        if updatedAt > lastPersistedTimestamp || remote.totalXP > playerState.totalXP {
            playerState = remote
            persistProfileOnly(at: updatedAt)
            publishWidgetSnapshot(at: .now)
        }
    }
}
