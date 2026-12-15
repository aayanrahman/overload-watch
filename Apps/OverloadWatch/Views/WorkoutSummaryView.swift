import OverloadCore
import SwiftUI

/// Punchy post-workout XP summary screen with animated level-up / window-clear celebration and haptics.
struct WorkoutSummaryView: View {
    let summary: WorkoutRewardSummary
    let onDismiss: () -> Void

    @State private var animateHero = false
    @State private var showLevelPulse = false

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                if summary.didPlayerLevelUp || summary.windowCompleted || summary.didRankUp {
                    celebrationBanner
                }

                // Total XP Card
                VStack(spacing: 4) {
                    Text("WORKOUT COMPLETE")
                        .font(.system(size: 9, weight: .black, design: .rounded))
                        .foregroundStyle(OverloadTheme.textSecondary)

                    Text("+\(Int(summary.totalXPGained)) XP")
                        .font(.system(.title2, design: .monospaced, weight: .black))
                        .foregroundStyle(OverloadTheme.windowOpen)
                        .monospacedDigit()
                        .scaleEffect(animateHero ? 1.0 : 0.72)
                        .animation(.spring(response: 0.45, dampingFraction: 0.58), value: animateHero)

                    HStack(spacing: 6) {
                        if summary.wasInsideActiveWindow {
                            badgePill(
                                String(format: "%.1fx WINDOW", summary.windowMultiplierApplied),
                                color: OverloadTheme.windowOpen
                            )
                        } else {
                            badgePill("OFF-WINDOW", color: OverloadTheme.cooldownTint)
                        }

                        if !summary.ringsClosedThisWorkout.isEmpty {
                            badgePill(
                                "\(summary.ringsClosedThisWorkout.count) RING\(summary.ringsClosedThisWorkout.count == 1 ? "" : "S") CLOSED",
                                color: OverloadTheme.strength
                            )
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(10)
                .background(OverloadTheme.surface, in: RoundedRectangle(cornerRadius: 14))

                // Per-stat XP & ring deltas
                VStack(spacing: 6) {
                    ForEach(Stat.allCases) { stat in
                        let xpGain = summary.xpGainedByStat[stat] ?? 0
                        let ringGain = summary.ringPointsGainedByStat[stat] ?? 0
                        let leveledRange = summary.statLevelUps[stat]
                        let accent = OverloadTheme.color(for: stat)

                        if xpGain > 0 || ringGain > 0 {
                            HStack {
                                Image(systemName: stat.symbolName)
                                    .font(.caption2)
                                    .foregroundStyle(accent)
                                Text(stat.displayName.uppercased())
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .foregroundStyle(OverloadTheme.textPrimary)
                                Spacer()
                                if let range = leveledRange {
                                    Text("LV \(range.upperBound)!")
                                        .font(.system(size: 9, weight: .black, design: .monospaced))
                                        .foregroundStyle(Color.black)
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 2)
                                        .background(accent, in: Capsule())
                                }
                                Text("+\(Int(xpGain)) XP")
                                    .font(.system(size: 10, weight: .heavy, design: .monospaced))
                                    .foregroundStyle(accent)
                                    .monospacedDigit()
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(OverloadTheme.surface, in: RoundedRectangle(cornerRadius: 10))
                        }
                    }
                }

                // Cooldown preview if window finished
                if summary.windowCompleted, let updated = summary.updatedWindow {
                    VStack(spacing: 3) {
                        Text("ALL CIRCLES FILLED")
                            .font(.system(size: 9, weight: .black, design: .rounded))
                            .foregroundStyle(OverloadTheme.endurance)
                        Text("Next window in \(CountdownFormatter.short(seconds: updated.timeRemaining(at: .now)))")
                            .font(.system(.caption2, design: .monospaced, weight: .bold))
                            .foregroundStyle(OverloadTheme.textPrimary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(8)
                    .background(OverloadTheme.endurance.opacity(0.14), in: RoundedRectangle(cornerRadius: 12))
                }

                // Newly unlocked achievements
                if !summary.newlyUnlockedAchievements.isEmpty {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("UNLOCKED")
                            .font(.system(size: 9, weight: .black, design: .rounded))
                            .foregroundStyle(OverloadTheme.rankAccent)
                        ForEach(summary.newlyUnlockedAchievements) { ach in
                            HStack(spacing: 6) {
                                Image(systemName: ach.symbolName)
                                    .font(.caption2)
                                    .foregroundStyle(OverloadTheme.rankAccent)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(ach.title)
                                        .font(.system(size: 10, weight: .bold, design: .rounded))
                                        .foregroundStyle(OverloadTheme.textPrimary)
                                    Text("+\(Int(ach.bonusXP)) XP")
                                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                                        .foregroundStyle(OverloadTheme.rankAccent)
                                }
                                Spacer()
                            }
                            .padding(6)
                            .background(OverloadTheme.rankAccent.opacity(0.15), in: RoundedRectangle(cornerRadius: 10))
                        }
                    }
                }

                Button {
                    WatchHaptics.tap()
                    onDismiss()
                } label: {
                    Text(summary.windowCompleted ? "START COOLDOWN" : "DONE")
                        .font(.system(.caption, design: .rounded, weight: .black))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(OverloadTheme.windowOpen)
                .foregroundStyle(Color.black)
            }
            .padding(.horizontal, 6)
            .padding(.bottom, 12)
        }
        .background(OverloadTheme.background)
        .onAppear {
            animateHero = true
            showLevelPulse = true
            triggerHaptics()
        }
    }

    private var celebrationBanner: some View {
        let title: String
        let subtitle: String
        let accent: Color

        if summary.didRankUp {
            title = "RANK UP!"
            subtitle = "\(summary.newRank.title.uppercased()) · LV \(summary.newPlayerLevel)"
            accent = OverloadTheme.rankAccent
        } else if summary.didPlayerLevelUp {
            title = "LEVEL UP!"
            subtitle = "PLAYER LEVEL \(summary.newPlayerLevel)"
            accent = OverloadTheme.rankAccent
        } else {
            title = "WINDOW CLEAR!"
            subtitle = "ALL CIRCLES FILLED"
            accent = OverloadTheme.endurance
        }

        return VStack(spacing: 3) {
            Image(systemName: summary.didPlayerLevelUp ? "bolt.circle.fill" : "checkmark.seal.fill")
                .font(.title3)
                .foregroundStyle(accent)
                .scaleEffect(showLevelPulse ? 1.12 : 0.85)
                .animation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true), value: showLevelPulse)

            Text(title)
                .font(.system(.headline, design: .rounded, weight: .black))
                .foregroundStyle(accent)

            Text(subtitle)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundStyle(OverloadTheme.textPrimary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(accent.opacity(0.18), in: RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(accent.opacity(0.75), lineWidth: 1.5)
        )
    }

    private func badgePill(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 8, weight: .black, design: .monospaced))
            .foregroundStyle(color)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(color.opacity(0.16), in: Capsule())
    }

    private func triggerHaptics() {
        if summary.didPlayerLevelUp || summary.didAnyStatLevelUp || summary.didRankUp {
            WatchHaptics.levelUp()
        } else if summary.windowCompleted {
            WatchHaptics.windowCompleted()
        } else if !summary.ringsClosedThisWorkout.isEmpty {
            WatchHaptics.ringClosed()
        }
    }
}
