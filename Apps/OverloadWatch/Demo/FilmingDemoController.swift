import Foundation
import Observation
import OverloadCore
import SwiftData

/// Hidden on-device filming mode for the Apple Watch.
/// Progress lives in an in-memory sandbox store. Turning demo mode off or resetting discards it, and the real
/// store, SwiftData, WatchConnectivity, widgets, and HealthKit are never written. Off by default, not persisted.
@MainActor
@Observable
final class FilmingDemoController {
    var isEnabled = false {
        didSet {
            guard isEnabled != oldValue else { return }
            if isEnabled {
                sandbox = makeSandbox()
            } else {
                stopScene()
                sandbox = nil
                sandboxContainer = nil
            }
        }
    }

    private(set) var isPlayingScene = false
    private(set) var sandbox: OverloadStore?

    private let soundEngine: SoundEngine
    private var sandboxContainer: ModelContainer?
    private var sceneTask: Task<Void, Never>?

    init(soundEngine: SoundEngine) {
        self.soundEngine = soundEngine
    }

    func activeStore(real: OverloadStore) -> OverloadStore {
        guard isEnabled, let sandbox else { return real }
        return sandbox
    }

    func resetProgress() {
        guard isEnabled else { return }
        stopScene()
        sandbox = makeSandbox()
    }

    /// Restarts from a fresh sandbox so every take starts from the same state and timing.
    func playScene(_ scene: FilmingDemoSceneKind = .fullPlay) {
        guard isEnabled else { return }
        resetProgress()
        guard let store = sandbox else { return }

        isPlayingScene = true
        let start = ContinuousClock.now
        let timeline = FilmingDemoScript.timeline(for: scene)
        let totalDuration = FilmingDemoScript.totalDuration(for: scene)
        sceneTask = Task {
            for step in timeline {
                try? await Task.sleep(
                    until: start.advanced(by: .milliseconds(Int((step.offset * 1000).rounded()))),
                    clock: .continuous
                )
                guard !Task.isCancelled else { return }
                apply(step.action, to: store)
            }

            try? await Task.sleep(
                until: start.advanced(by: .milliseconds(Int((totalDuration * 1000).rounded()))),
                clock: .continuous
            )
            guard !Task.isCancelled else { return }
            isPlayingScene = false
        }
    }

    private func apply(_ action: FilmingDemoAction, to store: OverloadStore) {
        let now = Date.now
        switch action {
        case .openWindows, .refreshWindows:
            store.refreshState(at: now)
        case .strengthSet(let exercise):
            _ = store.logStrengthSet(FilmingDemoScript.strengthRecord(for: exercise, at: now), at: now)
        case .workout(let activity, let minutes, let calories, let heartRate):
            let record = FilmingDemoScript.workoutRecord(
                activity: activity,
                durationMinutes: minutes,
                activeCalories: calories,
                averageHeartRate: heartRate,
                endingAt: now
            )
            _ = store.recordCompletedWorkout(record, at: now)
        }
    }

    private func stopScene() {
        sceneTask?.cancel()
        sceneTask = nil
        isPlayingScene = false
    }

    private func makeSandbox() -> OverloadStore {
        let container = OverloadContainerFactory.makeContainer(inMemory: true)
        sandboxContainer = container
        return OverloadStore(
            modelContext: container.mainContext,
            config: FilmingDemoScript.config(),
            healthSync: HealthSyncService(),
            connectivity: WatchConnectivityBridge(),
            soundEngine: soundEngine,
            isFilmingSandbox: true
        )
    }
}
