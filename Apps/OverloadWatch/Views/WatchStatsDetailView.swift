import OverloadCore
import SwiftUI

/// Per-stat watchOS detail view with live ring, Strength split rotation + live session launcher,
/// Cardio auto-detection + direct launch, and manual Sync Now.
struct WatchStatsDetailView: View {
    let stat: Stat
    @Bindable var store: OverloadStore
    let onStartLiveActivity: (ActivityType, MuscleSplit?) -> Void
    let onStartBreathing: (TimeInterval) -> Void
    let onOpenStrengthLogger: (MuscleSplit?) -> Void
    let onSummary: (WorkoutRewardSummary) -> Void

    @State private var selectedSplit: MuscleSplit?

    var body: some View {
        let state = store.playerState
        let progress = state.progress(for: stat)
        let window = state.window(for: stat)
        let accent = OverloadTheme.color(for: stat)
        let isResting = window?.state.showsLockedWhiteRing == true
        let suggestion = store.suggestedStrengthSplit()
        let activeSplit = selectedSplit ?? suggestion.recommended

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
                }

                // Primary action buttons
                if !isResting {
                    if stat == .strength {
                        strengthSplitSection(suggestion: suggestion, activeSplit: activeSplit, accent: accent)
                    } else if stat == .cardio {
                        Text("Apple Workout & third-party cardio sessions auto-credit this ring.")
                            .font(.system(size: 9))
                            .foregroundStyle(OverloadTheme.textMuted)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 2)

                        ForEach(ActivityType.activities(for: .cardio)) { activity in
                            let capped = window?.cappedActivities.contains(activity) == true
                            Button {
                                onStartLiveActivity(activity, nil)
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
                        Text("Guided breathing")
                            .font(.system(.caption2, weight: .semibold))
                            .foregroundStyle(OverloadTheme.textMuted)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 2)

                        HStack(spacing: 6) {
                            ForEach(GuidedBreathingPacer.durationOptionsMinutes, id: \.self) { minutes in
                                Button {
                                    onStartBreathing(TimeInterval(minutes * 60))
                                } label: {
                                    Text("\(minutes) min")
                                        .font(.system(.caption2, weight: .bold))
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(accent)
                                .foregroundStyle(Color.black)
                            }
                        }

                        ForEach(ActivityType.activities(for: .focus).filter { $0 != .breathing }) { activity in
                            Button {
                                onStartLiveActivity(activity, nil)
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

                if !store.isFilmingSandbox {
                    // Sync Now & Last Synced
                    Divider()
                        .overlay(OverloadTheme.border)

                    Button {
                        Task {
                            await store.syncNow()
                        }
                    } label: {
                        Label(
                            store.isSyncingHealthKit ? "Syncing..." : "Sync Now",
                            systemImage: "arrow.triangle.2.circlepath"
                        )
                        .font(.system(.caption2, weight: .semibold))
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .disabled(store.isSyncingHealthKit)

                    if let syncedAt = store.lastSyncedAt {
                        Text("Synced \(syncedAt.formatted(.relative(presentation: .named)))")
                            .font(.system(size: 9))
                            .foregroundStyle(OverloadTheme.textMuted)
                    }
                }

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

    private func strengthSplitSection(
        suggestion: SplitSuggestion,
        activeSplit: MuscleSplit,
        accent: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Today's Split: \(activeSplit.displayName)")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(accent)
                Text(activeSplit.muscleGroupsSubtitle)
                    .font(.system(size: 9))
                    .foregroundStyle(OverloadTheme.textMuted)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(7)
            .background(OverloadTheme.surface, in: RoundedRectangle(cornerRadius: 9))

            HStack(spacing: 4) {
                ForEach(MuscleSplit.allCases) { split in
                    let isSelected = activeSplit == split
                    let resting48h = suggestion.isResting(split)
                    Button {
                        WatchHaptics.tap()
                        selectedSplit = split
                    } label: {
                        Text(split.displayName)
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5)
                            .background(
                                isSelected ? accent : OverloadTheme.surfaceElevated,
                                in: RoundedRectangle(cornerRadius: 7)
                            )
                            .foregroundStyle(
                                isSelected ? Color.black : (resting48h ? OverloadTheme.textMuted : OverloadTheme.textPrimary)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }

            Button {
                WatchHaptics.tap()
                onStartLiveActivity(.strengthTraining, activeSplit)
            } label: {
                Label("Start \(activeSplit.displayName) Session", systemImage: "heart.fill")
                    .font(.system(.caption2, weight: .bold))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(accent)
            .foregroundStyle(Color.black)

            Button {
                WatchHaptics.tap()
                onOpenStrengthLogger(activeSplit)
            } label: {
                Label("Quick Log Sets", systemImage: "dumbbell.fill")
                    .font(.system(.caption2, weight: .semibold))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
        }
    }
}
