import OverloadCore
import SwiftData
import SwiftUI

@main
struct OverloadCompanionApp: App {
    private let modelContainer: ModelContainer
    @State private var store: OverloadStore
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let container = OverloadContainerFactory.makeContainer()
        let overloadStore = OverloadStore(modelContext: container.mainContext)
        self.modelContainer = container
        self._store = State(initialValue: overloadStore)
    }

    var body: some Scene {
        WindowGroup {
            CompanionRootView(store: store)
                .preferredColorScheme(.dark)
                .tint(OverloadTheme.windowOpen)
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase == .active {
                        store.refreshState(at: .now)
                    }
                }
        }
        .modelContainer(modelContainer)
    }
}
