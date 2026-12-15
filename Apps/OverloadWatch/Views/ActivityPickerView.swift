import OverloadCore
import SwiftUI

/// Activity launcher allowing players to pick a gamified training task on Apple Watch.
struct ActivityPickerView: View {
    let isWindowActive: Bool
    let config: OverloadConfig
    let onSelect: (ActivityType) -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                HStack {
                    Text("SELECT ACTIVITY")
                        .font(.system(size: 11, weight: .black, design: .rounded))
                        .foregroundStyle(OverloadTheme.textPrimary)
                    Spacer()
                    Text(isWindowActive ? "1.5x WINDOW" : "0.6x COOLDOWN")
                        .font(.system(size: 9, weight: .heavy, design: .monospaced))
                        .foregroundStyle(isWindowActive ? OverloadTheme.windowOpen : OverloadTheme.cooldownTint)
                }
                .padding(.horizontal, 4)

                ForEach(ActivityType.allCases) { activity in
                    let profile = config.profile(for: activity)
                    let primary = profile.primaryStat
                    let accent = OverloadTheme.color(for: primary)

                    Button {
                        WatchHaptics.tap()
                        onSelect(activity)
                    } label: {
                        HStack(spacing: 10) {
                            ZStack {
                                Circle()
                                    .fill(accent.opacity(0.2))
                                    .frame(width: 34, height: 34)
                                Image(systemName: activity.symbolName)
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundStyle(accent)
                            }

                            VStack(alignment: .leading, spacing: 3) {
                                Text(activity.displayName.uppercased())
                                    .font(.system(.caption, design: .rounded, weight: .heavy))
                                    .foregroundStyle(OverloadTheme.textPrimary)

                                HStack(spacing: 4) {
                                    ForEach(topStats(for: profile), id: \.0) { stat, weight in
                                        Text("\(stat.shortName) \(Int((weight * 100).rounded()))%")
                                            .font(.system(size: 8, weight: .bold, design: .monospaced))
                                            .foregroundStyle(OverloadTheme.color(for: stat))
                                    }
                                }
                            }

                            Spacer()
                        }
                        .padding(8)
                        .background(OverloadTheme.surface, in: RoundedRectangle(cornerRadius: 12))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .strokeBorder(accent.opacity(0.25), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 6)
            .padding(.bottom, 12)
        }
        .background(OverloadTheme.background)
    }

    private func topStats(for profile: ActivityProfile) -> [(Stat, Double)] {
        profile.normalizedWeights
            .filter { $0.value >= 0.15 }
            .sorted { $0.value > $1.value }
    }
}
