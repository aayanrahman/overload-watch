import OverloadCore
import SwiftData
import SwiftUI

@main
struct OverloadWatchApp: App {
    private let modelContainer: ModelContainer
    @State private var store: OverloadStore
    @State private var workoutManager: LiveWorkoutManager
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let container = OverloadContainerFactory.makeContainer()
        let hkManager = HealthKitManager()
        let overloadStore = OverloadStore(
            modelContext: container.mainContext,
            healthKit: hkManager
        )
        let liveManager = LiveWorkoutManager(healthStore: hkManager.healthStore)

        self.modelContainer = container
        self._store = State(initialValue: overloadStore)
        self._workoutManager = State(initialValue: liveManager)
    }

    var body: some Scene {
        WindowGroup {
            WatchHomeView(
                store: store,
                workoutManager: workoutManager
            )
            .preferredColorScheme(.dark)
            .task {
                await store.requestHealthKitAuthorization()
            }
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .active {
                    store.refreshState(at: .now)
                }
            }
        }
        .modelContainer(modelContainer)
    }
}
