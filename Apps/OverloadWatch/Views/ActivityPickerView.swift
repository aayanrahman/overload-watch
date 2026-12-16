import OverloadCore
import SwiftUI

/// Activity launcher for live watchOS workouts (Cardio, Strength, and Focus).
struct ActivityPickerView: View {
    let statFilter: Stat?
    let state: PlayerState
    let onSelect: (ActivityType) -> Void

    private var activities: [ActivityType] {
        if let statFilter {
            return ActivityType.activities(for: statFilter).filter { $0 != .breathing }
        }
        return ActivityType.allCases.filter { $0 != .breathing && !$0.isImportOnly }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                Text(statFilter?.cardTitle ?? "Start Session")
                    .font(.system(.caption, weight: .semibold))
                    .foregroundStyle(OverloadTheme.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 4)

                ForEach(activities) { activity in
                    let stat = activity.primaryStat
                    let accent = OverloadTheme.color(for: stat)
                    let window = state.window(for: stat)
                    let isResting = window?.state.showsLockedWhiteRing == true
                    let isCapped = window?.cappedActivities.contains(activity) == true

                    Button {
                        WatchHaptics.tap()
                        onSelect(activity)
                    } label: {
                        HStack(spacing: 10) {
                            ZStack {
                                Circle()
                                    .fill(accent.opacity(0.18))
                                    .frame(width: 34, height: 34)
                                Image(systemName: (isResting || isCapped) ? "lock.fill" : activity.symbolName)
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle((isResting || isCapped) ? OverloadTheme.textMuted : accent)
                            }

                            VStack(alignment: .leading, spacing: 2) {
                                Text(activity.displayName)
                                    .font(.system(.caption, weight: .semibold))
                                    .foregroundStyle(OverloadTheme.textPrimary)

                                if isResting {
                                    Text("Resting — recover first")
                                        .font(.system(size: 9))
                                        .foregroundStyle(OverloadTheme.textMuted)
                                } else if isCapped {
                                    Text("Capped this window — switch")
                                        .font(.system(size: 9))
                                        .foregroundStyle(OverloadTheme.warning)
                                } else {
                                    Text(stat == .focus ? "Focus · Permanent" : "\(stat.displayName) window")
                                        .font(.system(size: 9))
                                        .foregroundStyle(accent)
                                }
                            }

                            Spacer()
                        }
                        .padding(8)
                        .background(OverloadTheme.surface, in: RoundedRectangle(cornerRadius: 12))
                        .opacity((isResting || isCapped) ? 0.55 : 1.0)
                    }
                    .buttonStyle(.plain)
                    .disabled(isResting || isCapped)
                }
            }
            .padding(.horizontal, 6)
            .padding(.bottom, 12)
        }
        .background(OverloadTheme.background)
    }
}
