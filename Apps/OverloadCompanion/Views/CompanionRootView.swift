import SwiftUI

struct CompanionRootView: View {
    @Bindable var store: OverloadStore
    @State private var selectedTab: Int

    init(store: OverloadStore, initialTab: Int = 0) {
        self.store = store
        self._selectedTab = State(initialValue: initialTab)
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            Tab("Profile", systemImage: "figure.run.circle.fill", value: 0) {
                ProfileView(store: store)
            }

            Tab("History", systemImage: "chart.xyaxis.line", value: 1) {
                StatHistoryView(store: store)
            }

            Tab("Unlocks", systemImage: "trophy.fill", value: 2) {
                AchievementsView(store: store)
            }
        }
        .background(OverloadTheme.background)
    }
}
