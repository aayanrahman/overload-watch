import OverloadCore
import SwiftUI

/// Per-stat watchOS detail view with live ring, workout window guidance, HealthKit backfill,
/// optional recovery shortcut, Rest Freeze toggle, and simulator tools.
struct WatchStatsDetailView: View {
    let stat: Stat
    @Bindable var store: OverloadStore
    let onStartLiveActivity: (ActivityType) -> Void
    let onOpenStrengthLogger: () -> Void
    let onSummary: (WorkoutRewardSummary) -> Void

    var body: some View {
        let state = store.playerState
        let progress = state.progress(for: stat)
        let window = state.window(for: stat)
        let accent = OverloadTheme.color(for: stat)
        let isResting = window?.state.showsLockedWhiteRing == true

        ScrollView {
            VStack(spacing: 8) {
                OverloadRingView(
                    stat: stat,
                    progress: progress,
                    window: window,
                    diameter: 64
                )

                VStack(spacing: 2) {
                    Text(stat.cardTitle)
                        .font(.system(.headline, weight: .semibold))
                        .foregroundStyle(accent)
                    Text("\(progress.levelLabel) · \(Int((progress.lockedLevelProgress * 100).rounded()))%")
                        .font(.system(.caption2, design: .rounded))
                        .foregroundStyle(OverloadTheme.textSecondary)
                        .monospacedDigit()
                }

                if stat.hasWorkoutWindow, let window {
                    WorkoutWindowSubCardView(
                        stat: stat,
                        window: window,
                        now: .now,
                        closingWarningSeconds: store.engine.config.windowSchedule.closingWarningSeconds,
                        compact: true
                    )
                } else {
                    Text("Focus gains are permanent with no window or cooldown.")
                        .font(.system(size: 10))
                        .foregroundStyle(OverloadTheme.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(8)
                        .background(OverloadTheme.focusWash, in: RoundedRectangle(cornerRadius: 10))
                }

                // Primary action buttons
                if !isResting {
                    if stat == .strength {
                        Button {
                            WatchHaptics.tap()
                            onOpenStrengthLogger()
                        } label: {
                            Label("Log Strength Sets", systemImage: "dumbbell.fill")
                                .font(.system(.caption, weight: .semibold))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(accent)
                        .foregroundStyle(Color.black)

                        Button {
                            onStartLiveActivity(.strengthTraining)
                        } label: {
                            Label("Live Watch Session", systemImage: "heart.fill")
                                .font(.system(.caption2, weight: .semibold))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                    } else if stat == .cardio {
                        ForEach(ActivityType.activities(for: .cardio)) { activity in
                            let capped = window?.cappedActivities.contains(activity) == true
                            Button {
                                onStartLiveActivity(activity)
                            } label: {
                                HStack {
                                    Image(systemName: capped ? "lock.fill" : activity.symbolName)
                                        .foregroundStyle(capped ? OverloadTheme.textMuted : accent)
                                    Text(activity.displayName)
                                        .font(.system(.caption2, weight: .semibold))
                                    Spacer()
                                }
                            }
                            .buttonStyle(.bordered)
                            .disabled(capped)
                        }
                    } else {
                        ForEach(ActivityType.activities(for: .focus)) { activity in
                            Button {
                                onStartLiveActivity(activity)
                            } label: {
                                HStack {
                                    Image(systemName: activity.symbolName)
                                        .foregroundStyle(accent)
                                    Text(activity.displayName)
                                        .font(.system(.caption2, weight: .semibold))
                                    Spacer()
                                }
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                } else if window?.proteinRecoveryApplied == false {
                    Button {
                        WatchHaptics.ringClosed()
                        _ = store.applyRecoveryShortcut(for: stat)
                    } label: {
                        Label("Log Recovery Protein", systemImage: "bolt.heart.fill")
                            .font(.system(.caption2, weight: .semibold))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(accent)
                    .foregroundStyle(Color.black)
                }

                // HealthKit Backfill & Simulator helpers
                Divider()
                    .overlay(OverloadTheme.border)

                Button {
                    Task {
                        await store.backfillFromHealthKit(days: 30)
                    }
                } label: {
                    Label(
                        store.isSyncingHealthKit ? "Syncing..." : "Backfill HealthKit",
                        systemImage: "arrow.triangle.2.circlepath"
                    )
                    .font(.system(.caption2, weight: .semibold))
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(store.isSyncingHealthKit)

                #if targetEnvironment(simulator)
                Button {
                    let sampleActivity: ActivityType = switch stat {
                    case .strength: .strengthTraining
                    case .cardio: .running
                    case .focus: .meditation
                    }
                    let summary = store.logSimulatedWorkout(activity: sampleActivity, durationMinutes: stat == .focus ? 10 : 26)
                    onSummary(summary)
                } label: {
                    Text("Simulate Session")
                        .font(.system(size: 10, weight: .semibold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)

                if stat.hasWorkoutWindow && isResting {
                    Button {
                        store.debugAdvanceCooldown(for: stat)
                    } label: {
                        Text("Skip Cooldown (Sim)")
                            .font(.system(size: 10, weight: .semibold))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }
                #endif
            }
            .padding(.horizontal, 6)
            .padding(.bottom, 12)
        }
        .background(OverloadTheme.background)
        .navigationTitle(stat.displayName)
    }
}
