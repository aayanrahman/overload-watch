import OverloadCore
import SwiftUI

/// Post-workout summary sheet handling white-tick lock-in celebration, level-ups,
/// early-exit lock-in warning, heavy bag cap notice, and optional protein recovery shortcut.
struct WorkoutSummaryView: View {
    let summary: WorkoutRewardSummary
    @Bindable var store: OverloadStore
    let onDismiss: () -> Void

    @State private var animatePulse = false
    @State private var recoveryLogged = false

    var body: some View {
        let stat = summary.primaryStat
        let progress = store.playerState.progress(for: stat)
        let window = store.playerState.window(for: stat)
        let accent = OverloadTheme.color(for: stat)

        ScrollView {
            VStack(spacing: 10) {
                OverloadRingView(
                    stat: stat,
                    progress: progress,
                    window: window,
                    diameter: 66
                )
                .scaleEffect(animatePulse ? 1.0 : 0.85)
                .animation(.spring(response: 0.45, dampingFraction: 0.65), value: animatePulse)

                // Headline
                VStack(spacing: 3) {
                    if let leveled = summary.statLevelUp {
                        Text("Reached Level \(leveled.upperBound)/\(progress.maxLevel)!")
                            .font(.system(.headline, design: .rounded, weight: .bold))
                            .foregroundStyle(accent)
                    } else if summary.windowLockedIn {
                        Text("Session complete")
                            .font(.system(.headline, weight: .semibold))
                            .foregroundStyle(OverloadTheme.ringLockedWhite)
                    } else if summary.needsFinishToLockIn {
                        Text("Session incomplete")
                            .font(.system(.headline, weight: .semibold))
                            .foregroundStyle(OverloadTheme.warning)
                    } else {
                        Text("\(stat.displayName) +\(Int((summary.ringProgressDelta * 100).rounded()))%")
                            .font(.system(.headline, design: .rounded, weight: .bold))
                            .foregroundStyle(accent)
                    }

                    Text("+\(Int((summary.ringProgressDelta * 100).rounded()))% \(stat.displayName) · +\(Int(summary.totalXPGained)) XP")
                        .font(.system(.caption2, design: .rounded))
                        .foregroundStyle(OverloadTheme.textSecondary)
                        .monospacedDigit()
                }

                // Contextual status sub-card
                if summary.windowLockedIn {
                    HStack(spacing: 6) {
                        Text("Session complete. Rest and recover.")
                            .font(.system(size: 11))
                            .foregroundStyle(OverloadTheme.textSecondary)
                        Spacer()
                        Image(systemName: "clock")
                            .font(.caption)
                            .foregroundStyle(OverloadTheme.textSecondary)
                    }
                    .padding(10)
                    .background(OverloadTheme.cooldownSurface, in: RoundedRectangle(cornerRadius: 10))

                    if !recoveryLogged && window?.proteinRecoveryApplied == false {
                        Button {
                            WatchHaptics.ringClosed()
                            _ = store.applyRecoveryShortcut(for: stat)
                            recoveryLogged = true
                        } label: {
                            Label("Log Recovery Protein", systemImage: "bolt.heart.fill")
                                .font(.system(.caption2, weight: .semibold))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(accent)
                        .foregroundStyle(Color.black)
                    } else if recoveryLogged {
                        Text("Recovery fuel logged — cooldown shortened.")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(OverloadTheme.healthy)
                    }
                } else if summary.needsFinishToLockIn {
                    let remPct = Int(((window?.remainingToLockIn ?? 0) * 100).rounded())
                    Text("Finish the session to lock in your gains (+\(remPct)% left).")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(OverloadTheme.warning)
                        .padding(9)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(OverloadTheme.warningWash, in: RoundedRectangle(cornerRadius: 10))
                }

                if let stressDrop = summary.stressDropBonus {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.down.heart.fill")
                            .font(.caption2)
                            .foregroundStyle(OverloadTheme.healthy)
                        Text("Stress drop −\(Int(stressDrop.dropBPM.rounded())) BPM (+\(Int((stressDrop.focusProgressBonus * 100).rounded()))% Focus)")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(OverloadTheme.healthy)
                        Spacer()
                    }
                    .padding(8)
                    .background(OverloadTheme.focusWash, in: RoundedRectangle(cornerRadius: 10))
                }

                if let split = summary.workout.muscleSplit {
                    Text("\(split.displayName) split saved to Apple Health")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(OverloadTheme.strength)
                }

                if summary.hitActivityWindowCap {
                    Text("Heavy bag gains capped for this window — switch cardio to finish.")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(OverloadTheme.cardio)
                        .padding(8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(OverloadTheme.cardioWash, in: RoundedRectangle(cornerRadius: 10))
                }

                if !summary.newlyUnlockedAchievements.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(summary.newlyUnlockedAchievements) { ach in
                            HStack(spacing: 6) {
                                Image(systemName: ach.symbolName)
                                    .font(.caption2)
                                    .foregroundStyle(OverloadTheme.focus)
                                Text(ach.title)
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(OverloadTheme.textPrimary)
                                Spacer()
                            }
                            .padding(7)
                            .background(OverloadTheme.focusWash, in: RoundedRectangle(cornerRadius: 8))
                        }
                    }
                }

                Button {
                    WatchHaptics.tap()
                    onDismiss()
                } label: {
                    Text("Done")
                        .font(.system(.caption, weight: .semibold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(OverloadTheme.surfaceElevated)
            }
            .padding(.horizontal, 6)
            .padding(.bottom, 12)
        }
        .background(OverloadTheme.background)
        .onAppear {
            animatePulse = true
            if summary.didStatLevelUp || summary.didPlayerLevelUp {
                WatchHaptics.levelUp()
            } else if summary.windowLockedIn {
                WatchHaptics.windowCompleted()
            } else if summary.ringProgressDelta > 0 {
                WatchHaptics.ringClosed()
            }
        }
    }
}
