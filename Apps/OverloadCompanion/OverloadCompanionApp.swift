import OverloadCore
import SwiftData
import SwiftUI

@main
struct OverloadCompanionApp: App {
    private let modelContainer: ModelContainer
    private let demoScene: DemoScene?
    @State private var store: OverloadStore
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let activeDemo = DemoScene.current
        let container = OverloadContainerFactory.makeContainer(inMemory: activeDemo != nil)
        let overloadStore = OverloadStore(
            modelContext: container.mainContext,
            demoScene: activeDemo
        )
        self.modelContainer = container
        self.demoScene = activeDemo
        self._store = State(initialValue: overloadStore)
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if demoScene == nil && !store.hasCompletedOnboarding {
                    HealthOnboardingView(
                        compact: false,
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
                    CompanionRootView(
                        store: store,
                        initialTab: demoScene?.companionInitialTab ?? 0
                    )
                }
            }
            .preferredColorScheme(.dark)
            .tint(OverloadTheme.cardio)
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
