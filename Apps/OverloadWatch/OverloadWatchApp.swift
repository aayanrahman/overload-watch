import OverloadCore
import SwiftData
import SwiftUI

@main
struct OverloadWatchApp: App {
    private let modelContainer: ModelContainer
    private let demoScene: DemoScene?
    @State private var store: OverloadStore
    @State private var workoutManager: LiveWorkoutManager
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let activeDemo = DemoScene.current
        let container = OverloadContainerFactory.makeContainer(inMemory: activeDemo != nil)
        let hkManager = HealthKitManager()
        let overloadStore = OverloadStore(
            modelContext: container.mainContext,
            healthKit: hkManager,
            demoScene: activeDemo
        )
        let liveManager = LiveWorkoutManager(healthStore: hkManager.healthStore)

        self.modelContainer = container
        self.demoScene = activeDemo
        self._store = State(initialValue: overloadStore)
        self._workoutManager = State(initialValue: liveManager)
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if let detailStat = demoScene?.watchDetailStat {
                    NavigationStack {
                        WatchStatsDetailView(
                            stat: detailStat,
                            store: store,
                            onStartLiveActivity: { _ in },
                            onOpenStrengthLogger: {},
                            onSummary: { _ in }
                        )
                    }
                } else {
                    WatchHomeView(
                        store: store,
                        workoutManager: workoutManager
                    )
                }
            }
            .preferredColorScheme(.dark)
            .task {
                if demoScene == nil {
                    await store.requestHealthKitAuthorization()
                }
            }
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .active, demoScene == nil {
                    store.refreshState(at: .now)
                }
            }
        }
        .modelContainer(modelContainer)
    }
}
