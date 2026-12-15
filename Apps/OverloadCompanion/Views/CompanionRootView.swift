import SwiftUI

struct CompanionRootView: View {
    @Bindable var store: OverloadStore

    var body: some View {
        TabView {
            Tab("Profile", systemImage: "figure.run.circle.fill") {
                ProfileView(store: store)
            }

            Tab("History", systemImage: "chart.xyaxis.line") {
                StatHistoryView(store: store)
            }

            Tab("Unlocks", systemImage: "trophy.fill") {
                AchievementsView(store: store)
            }
        }
        .background(OverloadTheme.background)
    }
}
