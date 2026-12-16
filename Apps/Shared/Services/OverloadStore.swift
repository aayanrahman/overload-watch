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
    private static let onboardingDefaultsKey = "overload.onboarding.healthPermissionsCompleted.v1"

    public private(set) var playerState: PlayerState
    public private(set) var recentWorkouts: [PersistedWorkout] = []
    public private(set) var isSyncingHealthKit: Bool = false
    public private(set) var lastBackfillSummary: BackfillSummary?
    public private(set) var lastStatusMessage: String?
    /// Surfaced when missed-window decay drops a stat level ("Strength dropped a level").
    public var levelDropBannerMessage: String?
    /// Surfaced when a window's one-time closing warning fires or an expired window resets its partial progress.
    public var windowAlertMessage: String?
    /// True when Apple Health write access for workouts or mindful minutes was declined, so nothing can be saved to Health.
    public private(set) var healthAccessDenied = false
    /// Whether the user has completed or dismissed the initial Apple Health permissions onboarding screen.
    public var hasCompletedOnboarding: Bool {
        didSet {
            UserDefaults.standard.set(hasCompletedOnboarding, forKey: Self.onboardingDefaultsKey)
        }
    }
    /// Persisted toggle for Overload's synthesized sound effects (default on; respects Silent Mode).
    public var isSoundEnabled: Bool {
        didSet {
            soundEngine.isSoundEnabled = isSoundEnabled
        }
    }

    public var lastSyncedAt: Date? {
        playerState.lastHealthSyncAt
    }

    public let engine: OverloadEngine
    public let healthSync: HealthSyncService
    public let soundEngine: SoundEngine
    /// In-memory filming sandbox: never pushed to Companion, widgets, or HealthKit.
    public let isFilmingSandbox: Bool
    private let connectivity: WatchConnectivityBridge
    private let modelContext: ModelContext
    private var lastPersistedTimestamp: Date = .distantPast
    private let isDemoMode: Bool

    public init(
        modelContext: ModelContext,
        config: OverloadConfig = .default,
        healthSync: HealthSyncService = HealthSyncService(),
        connectivity: WatchConnectivityBridge = WatchConnectivityBridge(),
        soundEngine: SoundEngine? = nil,
        demoScene: DemoScene? = nil,
        isFilmingSandbox: Bool = false
    ) {
        self.modelContext = modelContext
        self.engine = OverloadEngine(config: config)
        self.healthSync = healthSync
        self.connectivity = connectivity
        self.isFilmingSandbox = isFilmingSandbox
        self.isDemoMode = demoScene != nil || isFilmingSandbox
        let resolvedSoundEngine = soundEngine ?? SoundEngine(suppressed: demoScene != nil)
        self.soundEngine = resolvedSoundEngine
        self.isSoundEnabled = resolvedSoundEngine.isSoundEnabled
        self.hasCompletedOnboarding = demoScene != nil
            ? true
            : UserDefaults.standard.bool(forKey: Self.onboardingDefaultsKey)

        if isFilmingSandbox {
            self.playerState = FilmingDemoScript.freshState(at: .now, config: config)
            return
        }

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

    // MARK: - Onboarding & Observers

    public func completeOnboarding(connectHealthKit: Bool) async {
        hasCompletedOnboarding = true
        guard connectHealthKit, !isDemoMode else { return }
        await requestHealthKitAuthorization()
        startHealthObservers()
        await syncNow(fullBackfillDays: nil)
    }

    public func startHealthObservers() {
        guard !isDemoMode else { return }
        healthSync.startObserving { [weak self] in
            await self?.syncNow(fullBackfillDays: nil)
        }
    }

    // MARK: - Window Refresh, Lock-In & Recovery

    public func playFeedback(_ event: FeedbackEvent) {
        soundEngine.play(event)
    }

    public func suggestedStrengthSplit(at now: Date = .now) -> SplitSuggestion {
        engine.suggestedStrengthSplit(state: playerState, at: now)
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

        if let closing = report.closingSoonStats.first {
            windowAlertMessage = "\(closing.cardTitle) window closing. Finish a set to keep it."
            if !isFilmingSandbox {
                WindowNotificationScheduler.postClosingWarning(for: report.closingSoonStats)
            }
        }
        if let missed = report.missedWindows.first {
            windowAlertMessage = "\(missed.stat.cardTitle) window expired. Progress reset."
        }

        if let lostStat = report.lostLevelStats.first {
            levelDropBannerMessage = "\(lostStat.displayName) — You dropped a level."
            lastStatusMessage = levelDropBannerMessage
        } else if !report.missedWindows.isEmpty {
            lastStatusMessage = windowAlertMessage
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
        soundEngine.play(FeedbackMapper.sequence(for: outcome))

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

        if !workout.isBackfilled {
            soundEngine.play(FeedbackMapper.sequence(for: summary))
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

    // MARK: - Unified Apple Health Sync (Anchored Workouts)

    public func requestHealthKitAuthorization() async {
        guard !isDemoMode else { return }
        do {
            try await healthSync.requestAuthorization()
            healthAccessDenied = healthSync.isShareAccessDenied
        } catch {
            lastStatusMessage = "HealthKit error: \(error.localizedDescription)"
        }
    }

    /// Runs an incremental anchored sync (or a full trailing `fullBackfillDays` backfill),
    /// auto-crediting new Strength and Cardio workouts from Apple Health.
    public func syncNow(fullBackfillDays: Int? = nil) async {
        guard !isDemoMode, !isSyncingHealthKit else { return }
        isSyncingHealthKit = true
        defer { isSyncingHealthKit = false }

        do {
            try await healthSync.requestAuthorization()
            let maxHR = engine.config.recovery.estimatedMaxHeartRate
            let records: [WorkoutRecord]
            if let days = fullBackfillDays {
                records = try await healthSync.fetchRecentWorkouts(days: days, estimatedMaxHeartRate: maxHR)
            } else {
                records = try await healthSync.fetchAnchoredUpdates(initialDays: 30, estimatedMaxHeartRate: maxHR)
            }

            let now = Date.now
            var mutable = playerState
            let existingIDs = mutable.processedHealthKitUUIDs

            var newlyImportedCount = 0
            var totalGainedXP = 0.0
            var bestLiveFeedbackSequence: [ScheduledFeedbackCue] = []
            var bestLiveFeedbackPriority = -1

            if fullBackfillDays != nil || records.allSatisfy(\.isBackfilled) {
                let summary = engine.backfillWorkouts(records, into: &mutable, at: now)
                lastBackfillSummary = summary
                newlyImportedCount = summary.importedCount
                totalGainedXP = summary.totalXPGained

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
                        isBackfilled: record.isBackfilled
                    )
                    modelContext.insert(entry)
                }
            } else {
                // Live incremental workouts detected via observer/anchored query (e.g. Apple Workout app run)
                for record in records {
                    if let hkID = record.healthKitUUID, mutable.processedHealthKitUUIDs.contains(hkID) {
                        continue
                    }
                    let summary = engine.applyWorkout(record, to: &mutable, at: record.endedAt)
                    newlyImportedCount += 1
                    totalGainedXP += summary.totalXPGained
                    let events = FeedbackMapper.events(for: summary)
                    if let topPriority = events.map(FeedbackMapper.priority(of:)).max(),
                       topPriority >= bestLiveFeedbackPriority
                    {
                        bestLiveFeedbackPriority = topPriority
                        bestLiveFeedbackSequence = FeedbackMapper.sequence(for: events)
                    }
                    let entry = PersistedWorkout(
                        workoutID: record.id,
                        healthKitUUID: record.healthKitUUID,
                        activityRaw: record.activity.rawValue,
                        primaryStatRaw: summary.primaryStat.rawValue,
                        startedAt: record.startedAt,
                        endedAt: record.endedAt,
                        activeCalories: record.activeCalories,
                        distanceMeters: record.distanceMeters,
                        averageHeartRate: record.averageHeartRate,
                        ringProgressDelta: summary.ringProgressDelta,
                        totalXPGained: summary.totalXPGained,
                        overloadMultiplier: summary.overloadMultiplier,
                        windowLockedIn: summary.windowLockedIn,
                        isBackfilled: false
                    )
                    modelContext.insert(entry)
                }
            }

            var recoveryBonusReason: String?
            if let snapshot = await healthSync.fetchRecoverySnapshot(asOf: now) {
                let outcome = engine.applyRecoverySnapshot(snapshot, to: &mutable, at: now)
                if outcome.awarded {
                    recoveryBonusReason = outcome.reason
                }
            }

            mutable.lastHealthSyncAt = now
            playerState = mutable
            persistAndBroadcast(at: now)
            reloadRecentWorkouts()

            if !bestLiveFeedbackSequence.isEmpty {
                soundEngine.play(bestLiveFeedbackSequence)
            }

            if newlyImportedCount > 0 {
                lastStatusMessage = "Synced \(newlyImportedCount) session\(newlyImportedCount == 1 ? "" : "s") (+\(Int(totalGainedXP)) XP)"
            } else {
                lastStatusMessage = "Up to date with Apple Health."
            }
            if let recoveryBonusReason {
                lastStatusMessage = "Recovery bonus: \(recoveryBonusReason)."
            }
        } catch {
            lastStatusMessage = "Sync failed: \(error.localizedDescription)"
        }
    }

    public func backfillFromHealthKit(days: Int = 30) async {
        await syncNow(fullBackfillDays: days)
    }

    // MARK: - Simulator Testing Helpers

    public func logSimulatedWorkout(activity: ActivityType, durationMinutes: Double = 24) -> WorkoutRewardSummary {
        let now = Date.now
        let start = now.addingTimeInterval(-durationMinutes * 60)
        let isFocus = activity.primaryStat == .focus
        let record = WorkoutRecord(
            activity: activity,
            startedAt: start,
            endedAt: now,
            activeCalories: isFocus ? durationMinutes * 1.4 : durationMinutes * 10.5,
            distanceMeters: activity == .running || activity == .cycling ? durationMinutes * 165 : 0,
            averageHeartRate: isFocus ? 68 : 158,
            muscleSplit: activity.primaryStat == .strength ? suggestedStrengthSplit(at: now).recommended : nil,
            heartRateZones: activity.primaryStat == .cardio
                ? HeartRateZoneBreakdown(zone2Seconds: durationMinutes * 24, zone3Seconds: durationMinutes * 36)
                : nil,
            startHeartRate: isFocus ? 76 : nil,
            endHeartRate: isFocus ? 66 : nil,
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
        guard !isFilmingSandbox else { return }
        connectivity.pushState(playerState, updatedAt: now)
        WindowNotificationScheduler.scheduleWindowOpenings(
            WindowOpeningSchedule.upcomingOpenings(in: playerState, after: now),
            now: now
        )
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
        guard !isFilmingSandbox else { return }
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
