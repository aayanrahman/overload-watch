import OverloadCore
import SwiftUI

/// Detailed Watch view for stat overload factors, HealthKit backfill, and simulator testing tools.
struct WatchStatsDetailView: View {
    @Bindable var store: OverloadStore
    let onSimulatedSummary: (WorkoutRewardSummary) -> Void

    var body: some View {
        let state = store.playerState

        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                // Rank & Player Level Card
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Image(systemName: state.playerRank.badgeSymbol)
                            .foregroundStyle(OverloadTheme.rankAccent)
                        Text(state.playerRank.title.uppercased())
                            .font(.system(.caption, design: .rounded, weight: .black))
                            .foregroundStyle(OverloadTheme.textPrimary)
                        Spacer()
                        Text("LV \(state.playerLevel)")
                            .font(.system(.caption, design: .monospaced, weight: .heavy))
                            .foregroundStyle(OverloadTheme.rankAccent)
                    }

                    ProgressView(value: state.playerLevelProgress)
                        .tint(OverloadTheme.rankAccent)

                    Text("\(Int(state.xpIntoPlayerLevel)) / \(Int(state.xpForNextPlayerLevel)) XP")
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(OverloadTheme.textSecondary)
                }
                .padding(10)
                .background(OverloadTheme.surface, in: RoundedRectangle(cornerRadius: 12))

                // Detailed Stat Bars with Overload Multiplier
                VStack(spacing: 10) {
                    ForEach(Stat.allCases) { stat in
                        StatBarView(
                            stat: stat,
                            progress: state.progress(for: stat),
                            compact: false
                        )
                    }
                }
                .padding(10)
                .background(OverloadTheme.surface, in: RoundedRectangle(cornerRadius: 12))

                // HealthKit Backfill
                Button {
                    Task {
                        await store.backfillFromHealthKit(days: 30)
                    }
                } label: {
                    HStack {
                        if store.isSyncingHealthKit {
                            ProgressView()
                        } else {
                            Image(systemName: "arrow.triangle.2.circlepath")
                        }
                        Text(store.isSyncingHealthKit ? "SYNCING..." : "BACKFILL HEALTHKIT")
                            .font(.system(size: 10, weight: .black, design: .rounded))
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(OverloadTheme.endurance)
                .foregroundStyle(Color.black)
                .disabled(store.isSyncingHealthKit)

                if let status = store.lastStatusMessage {
                    Text(status)
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundStyle(OverloadTheme.textSecondary)
                        .padding(.horizontal, 4)
                }

                // Simulator / Quick-Test Section
                VStack(alignment: .leading, spacing: 6) {
                    Text("SIMULATOR TOOLS")
                        .font(.system(size: 9, weight: .black, design: .rounded))
                        .foregroundStyle(OverloadTheme.textMuted)

                    Button {
                        let summary = store.logSimulatedWorkout(activity: .boxing, durationMinutes: 25)
                        onSimulatedSummary(summary)
                    } label: {
                        Text("LOG 25M BOXING")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)

                    Button {
                        store.debugSkipCooldownToNextWindow()
                    } label: {
                        Text("SKIP TO NEXT WINDOW")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }
                .padding(10)
                .background(OverloadTheme.surface, in: RoundedRectangle(cornerRadius: 12))
            }
            .padding(.horizontal, 6)
            .padding(.bottom, 12)
        }
        .background(OverloadTheme.background)
        .navigationTitle("Stats")
    }
}
