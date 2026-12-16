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
        let syncService = HealthSyncService()
        let overloadStore = OverloadStore(
            modelContext: container.mainContext,
            healthSync: syncService,
            demoScene: activeDemo
        )
        let liveManager = LiveWorkoutManager(healthStore: syncService.healthStore)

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
                            onStartLiveActivity: { _, _ in },
                            onStartGuidedBreathing: {},
                            onOpenStrengthLogger: { _ in },
                            onSummary: { _ in }
                        )
                    }
                } else if !store.hasCompletedOnboarding {
                    HealthOnboardingView(
                        compact: true,
                        onConnect: {
                            await store.completeOnboarding(connectHealthKit: true)
                        },
                        onSkip: {
                            Task {
                                await store.completeOnboarding(connectHealthKit: false)
                            }
                        }
                    )
                } else {
                    WatchHomeView(
                        store: store,
                        workoutManager: workoutManager
                    )
                }
            }
            .preferredColorScheme(.dark)
            .task {
                if demoScene == nil && store.hasCompletedOnboarding {
                    store.startHealthObservers()
                    await store.syncNow()
                }
            }
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .active, demoScene == nil {
                    store.refreshState(at: .now)
                    if store.hasCompletedOnboarding {
                        Task {
                            await store.syncNow()
                        }
                    }
                }
            }
        }
        .modelContainer(modelContainer)
    }
}
