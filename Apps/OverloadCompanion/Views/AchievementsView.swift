import OverloadCore
import SwiftUI

struct AchievementsView: View {
    @Bindable var store: OverloadStore

    var body: some View {
        let definitions = store.engine.config.achievements
        let unlockedMap = Dictionary(
            uniqueKeysWithValues: store.playerState.unlockedAchievements.map { ($0.id, $0.unlockedAt) }
        )

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    // Summary Header
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("ACHIEVEMENTS & UNLOCKS")
                                .font(.system(size: 11, weight: .black, design: .rounded))
                                .foregroundStyle(OverloadTheme.textSecondary)
                            Text("\(unlockedMap.count) / \(definitions.count) UNLOCKED")
                                .font(.system(.title3, design: .monospaced, weight: .black))
                                .foregroundStyle(OverloadTheme.rankAccent)
                                .monospacedDigit()
                        }
                        Spacer()
                        Image(systemName: "trophy.fill")
                            .font(.title2)
                            .foregroundStyle(OverloadTheme.strength)
                    }
                    .padding(16)
                    .background(OverloadTheme.surface, in: RoundedRectangle(cornerRadius: 18))

                    // Achievements List
                    ForEach(definitions) { definition in
                        let unlockedAt = unlockedMap[definition.id]
                        let isUnlocked = unlockedAt != nil

                        HStack(spacing: 12) {
                            ZStack {
                                Circle()
                                    .fill(isUnlocked ? OverloadTheme.rankAccent.opacity(0.22) : OverloadTheme.surfaceElevated)
                                    .frame(width: 44, height: 44)
                                Image(systemName: definition.symbolName)
                                    .font(.headline)
                                    .foregroundStyle(isUnlocked ? OverloadTheme.rankAccent : OverloadTheme.textMuted)
                            }

                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 6) {
                                    Text(definition.title.uppercased())
                                        .font(.system(.caption, design: .rounded, weight: .heavy))
                                        .foregroundStyle(isUnlocked ? OverloadTheme.textPrimary : OverloadTheme.textSecondary)

                                    if let rewardTitle = definition.rewardTitle, isUnlocked {
                                        Text("TITLE: \(rewardTitle.uppercased())")
                                            .font(.system(size: 8, weight: .black, design: .monospaced))
                                            .foregroundStyle(OverloadTheme.strength)
                                            .padding(.horizontal, 5)
                                            .padding(.vertical, 2)
                                            .background(OverloadTheme.strength.opacity(0.16), in: Capsule())
                                    }
                                }

                                Text(definition.subtitle)
                                    .font(.caption2)
                                    .foregroundStyle(OverloadTheme.textSecondary)

                                if let unlockedAt {
                                    Text("Unlocked \(unlockedAt.formatted(date: .abbreviated, time: .omitted))")
                                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                                        .foregroundStyle(OverloadTheme.windowOpen)
                                }
                            }

                            Spacer()

                            VStack(alignment: .trailing, spacing: 2) {
                                if isUnlocked {
                                    Image(systemName: "checkmark.seal.fill")
                                        .foregroundStyle(OverloadTheme.windowOpen)
                                } else {
                                    Image(systemName: "lock.fill")
                                        .foregroundStyle(OverloadTheme.textMuted)
                                }
                                if definition.bonusXP > 0 {
                                    Text("+\(Int(definition.bonusXP)) XP")
                                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                                        .foregroundStyle(isUnlocked ? OverloadTheme.rankAccent : OverloadTheme.textMuted)
                                }
                            }
                        }
                        .padding(14)
                        .background(OverloadTheme.surface, in: RoundedRectangle(cornerRadius: 16))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16)
                                .strokeBorder(
                                    isUnlocked ? OverloadTheme.rankAccent.opacity(0.45) : OverloadTheme.border,
                                    lineWidth: 1
                                )
                        )
                        .opacity(isUnlocked ? 1.0 : 0.72)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .background(OverloadTheme.background)
            .navigationTitle("Unlocks")
        }
    }
}
