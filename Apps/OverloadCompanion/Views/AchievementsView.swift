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
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Challenges & Unlocks")
                                .font(.subheadline)
                                .foregroundStyle(OverloadTheme.textMuted)
                            Text("\(unlockedMap.count) / \(definitions.count) Unlocked")
                                .font(.system(.title3, design: .rounded, weight: .bold))
                                .foregroundStyle(OverloadTheme.focus)
                                .monospacedDigit()
                        }
                        Spacer()
                        Image(systemName: "trophy.fill")
                            .font(.title2)
                            .foregroundStyle(OverloadTheme.warning)
                    }
                    .padding(16)
                    .background(OverloadTheme.surface, in: RoundedRectangle(cornerRadius: 16))

                    ForEach(definitions) { definition in
                        let unlockedAt = unlockedMap[definition.id]
                        let isUnlocked = unlockedAt != nil

                        HStack(spacing: 12) {
                            ZStack {
                                Circle()
                                    .fill(isUnlocked ? OverloadTheme.focus.opacity(0.22) : OverloadTheme.surfaceElevated)
                                    .frame(width: 42, height: 42)
                                Image(systemName: definition.symbolName)
                                    .font(.headline)
                                    .foregroundStyle(isUnlocked ? OverloadTheme.focus : OverloadTheme.textMuted)
                            }

                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 6) {
                                    Text(definition.title)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(isUnlocked ? OverloadTheme.textPrimary : OverloadTheme.textSecondary)

                                    if let rewardTitle = definition.rewardTitle, isUnlocked {
                                        Text(rewardTitle)
                                            .font(.system(size: 9, weight: .bold, design: .rounded))
                                            .foregroundStyle(OverloadTheme.warning)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(OverloadTheme.warning.opacity(0.16), in: Capsule())
                                    }
                                }

                                Text(definition.subtitle)
                                    .font(.caption)
                                    .foregroundStyle(OverloadTheme.textMuted)

                                if let unlockedAt {
                                    Text("Unlocked \(unlockedAt.formatted(date: .abbreviated, time: .omitted))")
                                        .font(.caption2)
                                        .foregroundStyle(OverloadTheme.healthy)
                                }
                            }

                            Spacer()

                            VStack(alignment: .trailing, spacing: 2) {
                                Image(systemName: isUnlocked ? "checkmark.seal.fill" : "lock.fill")
                                    .foregroundStyle(isUnlocked ? OverloadTheme.healthy : OverloadTheme.textMuted)
                                if definition.bonusXP > 0 {
                                    Text("+\(Int(definition.bonusXP)) XP")
                                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                                        .foregroundStyle(isUnlocked ? OverloadTheme.focus : OverloadTheme.textMuted)
                                }
                            }
                        }
                        .padding(14)
                        .background(OverloadTheme.surface, in: RoundedRectangle(cornerRadius: 14))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .strokeBorder(
                                    isUnlocked ? OverloadTheme.focus.opacity(0.45) : OverloadTheme.border,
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
