import OverloadCore
import SwiftUI

/// Primary watchOS home dashboard faithfully built around Overload's three independent stat cards:
/// Strength Workout (pink heart), Cardio Workout (mint lightning), and Focus (lavender eye, permanent).
struct WatchHomeView: View {
    @Bindable var store: OverloadStore
    @Bindable var workoutManager: LiveWorkoutManager
    let filming: FilmingDemoController

    @State private var pickerStatFilter: Stat?
    @State private var loggerInitialSplit: MuscleSplit?
    @State private var showingActivityPicker = false
    @State private var showingFilmingPanel = false
    @State private var healthBannerDismissed = false
    @State private var showingStrengthLogger = false
    @State private var showingLiveWorkout = false
    @State private var latestSummary: WorkoutRewardSummary?

    var body: some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 30)) { context in
                let now = context.date
                let state = store.playerState
                let readiness = state.readiness(at: now, config: store.engine.config)

                ScrollView {
                    VStack(spacing: 10) {
                        headerRow(state: state, readiness: readiness)

                        if let dropMsg = store.levelDropBannerMessage {
                            levelDropAlert(dropMsg)
                        }
                        if let windowMsg = store.windowAlertMessage {
                            windowAlert(windowMsg)
                        }
                        if store.healthAccessDenied && !healthBannerDismissed {
                            alertBanner(
                                "Apple Health access is off. Allow Workouts and Mindful Minutes for Overload in the Health app.",
                                systemImage: "heart.slash.fill",
                                tint: OverloadTheme.strength,
                                wash: OverloadTheme.decayWash,
                                onDismiss: { healthBannerDismissed = true }
                            )
                        }

                        // Three core stat cards: Strength, Cardio, Focus
                        ForEach(Stat.allCases) { stat in
                            NavigationLink {
                                WatchStatsDetailView(
                                    stat: stat,
                                    store: store,
                                    onStartLiveActivity: { activity, split in
                                        launchLiveWorkout(activity, muscleSplit: split)
                                    },
                                    onStartBreathing: { seconds in
                                        launchLiveWorkout(.breathing, targetDurationSeconds: seconds)
                                    },
                                    onOpenStrengthLogger: { split in
                                        loggerInitialSplit = split
                                        showingStrengthLogger = true
                                    },
                                    onSummary: { summary in
                                        latestSummary = summary
                                    }
                                )
                            } label: {
                                StatDashboardCardView(
                                    stat: stat,
                                    progress: state.progress(for: stat),
                                    window: state.window(for: stat),
                                    showWindowCountdown: state.shouldShowWindowCountdownBar(for: stat),
                                    now: now,
                                    closingWarningSeconds: store.engine.config.windowSchedule.closingWarningSeconds,
                                    compact: true
                                )
                            }
                            .buttonStyle(.plain)
                        }

                        // Quick launch actions
                        HStack(spacing: 6) {
                            Button {
                                WatchHaptics.tap()
                                let suggested = store.suggestedStrengthSplit(at: now).recommended
                                launchLiveWorkout(.strengthTraining, muscleSplit: suggested)
                            } label: {
                                Label("Lift", systemImage: "dumbbell.fill")
                                    .font(.system(.caption2, design: .rounded, weight: .bold))
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(OverloadTheme.strength)
                            .foregroundStyle(Color.black)

                            Button {
                                WatchHaptics.tap()
                                pickerStatFilter = nil
                                showingActivityPicker = true
                            } label: {
                                Label("Train", systemImage: "figure.run")
                                    .font(.system(.caption2, design: .rounded, weight: .bold))
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(OverloadTheme.cardio)
                            .foregroundStyle(Color.black)
                        }

                        if !store.isFilmingSandbox {
                            // Sync Now & Last Synced
                            Button {
                                Task {
                                    await store.syncNow()
                                }
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: "arrow.triangle.2.circlepath")
                                        .font(.caption2)
                                        .foregroundStyle(OverloadTheme.cardio)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(store.isSyncingHealthKit ? "Syncing Health..." : "Sync Now")
                                            .font(.system(.caption2, weight: .semibold))
                                            .foregroundStyle(OverloadTheme.textPrimary)
                                        if let syncedAt = store.lastSyncedAt {
                                            Text("Synced \(syncedAt.formatted(.relative(presentation: .named)))")
                                                .font(.system(size: 8))
                                                .foregroundStyle(OverloadTheme.textMuted)
                                        }
                                    }
                                    Spacer()
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 6)
                                .background(OverloadTheme.surface, in: RoundedRectangle(cornerRadius: 10))
                            }
                            .buttonStyle(.plain)
                            .disabled(store.isSyncingHealthKit)
                        }

                        Toggle(isOn: $store.isSoundEnabled) {
                            Label("Sound Effects", systemImage: store.isSoundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                                .font(.system(.caption2, weight: .medium))
                                .foregroundStyle(OverloadTheme.textSecondary)
                        }
                        .tint(OverloadTheme.cardio)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .background(OverloadTheme.surface, in: RoundedRectangle(cornerRadius: 10))
                    }
                    .padding(.horizontal, 6)
                    .padding(.bottom, 12)
                }
                .background(OverloadTheme.background)
                .onChange(of: Int(now.timeIntervalSince1970) / 30) { _, _ in
                    store.refreshState(at: now)
                }
            }
            .sheet(isPresented: $showingFilmingPanel) {
                FilmingDemoPanelView(controller: filming) { _ in
                    showingFilmingPanel = false
                }
            }
            .sheet(isPresented: $showingStrengthLogger) {
                StrengthSetLoggerView(store: store, initialSplit: loggerInitialSplit)
            }
            .sheet(isPresented: $showingActivityPicker) {
                ActivityPickerView(
                    statFilter: pickerStatFilter,
                    state: store.playerState
                ) { activity in
                    showingActivityPicker = false
                    if activity.primaryStat == .strength {
                        let split = store.suggestedStrengthSplit().recommended
                        launchLiveWorkout(activity, muscleSplit: split)
                    } else {
                        launchLiveWorkout(activity, muscleSplit: nil)
                    }
                }
            }
            .fullScreenCover(isPresented: $showingLiveWorkout) {
                LiveWorkoutView(
                    store: store,
                    workoutManager: workoutManager
                ) { summary in
                    showingLiveWorkout = false
                    latestSummary = summary
                } onDiscard: {
                    showingLiveWorkout = false
                }
            }
            .sheet(item: $latestSummary) { summary in
                WorkoutSummaryView(summary: summary, store: store) {
                    let stat = summary.primaryStat
                    latestSummary = nil
                    if stat.hasWorkoutWindow {
                        store.acknowledgeWindowTransition(for: stat)
                    }
                }
            }
        }
    }

    private func launchLiveWorkout(
        _ activity: ActivityType,
        muscleSplit: MuscleSplit? = nil,
        targetDurationSeconds: TimeInterval? = nil
    ) {
        if store.isFilmingSandbox {
            latestSummary = store.logSimulatedWorkout(activity: activity)
            return
        }
        Task {
            await store.requestHealthKitAuthorization()
            await workoutManager.start(
                activity: activity,
                muscleSplit: muscleSplit,
                targetDurationSeconds: targetDurationSeconds
            )
            showingLiveWorkout = true
        }
    }

    private func headerRow(state: PlayerState, readiness: ReadinessStatus) -> some View {
        HStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 1) {
                Text("Overload")
                    .font(.system(.caption, weight: .bold))
                    .foregroundStyle(OverloadTheme.textPrimary)
                Text(readiness.displayTitle)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(OverloadTheme.color(for: readiness))
            }
            .contentShape(Rectangle())
            .onLongPressGesture(minimumDuration: 2) {
                WatchHaptics.tap()
                showingFilmingPanel = true
            }

            Spacer()

            if state.streak.currentWindowStreak > 0 {
                HStack(spacing: 2) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(OverloadTheme.warning)
                    Text("\(state.streak.currentWindowStreak)")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(OverloadTheme.warning)
                        .monospacedDigit()
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(OverloadTheme.warning.opacity(0.16), in: Capsule())
            }

            Text("LV \(state.playerLevel)")
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundStyle(OverloadTheme.textSecondary)
                .monospacedDigit()
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(OverloadTheme.surfaceElevated, in: Capsule())
        }
        .padding(.horizontal, 4)
    }

    private func levelDropAlert(_ message: String) -> some View {
        alertBanner(
            message,
            systemImage: "arrow.down.circle.fill",
            tint: OverloadTheme.decay,
            wash: OverloadTheme.decayWash,
            onDismiss: { store.levelDropBannerMessage = nil }
        )
    }

    private func windowAlert(_ message: String) -> some View {
        alertBanner(
            message,
            systemImage: "clock.badge.exclamationmark",
            tint: OverloadTheme.cardio,
            wash: OverloadTheme.surfaceElevated,
            onDismiss: { store.windowAlertMessage = nil }
        )
    }

    private func alertBanner(
        _ message: String,
        systemImage: String,
        tint: Color,
        wash: Color,
        onDismiss: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 6) {
            Image(systemName: systemImage)
                .font(.caption)
                .foregroundStyle(tint)
            Text(message)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(OverloadTheme.textPrimary)
                .lineLimit(2)
            Spacer()
            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(OverloadTheme.textMuted)
            }
            .buttonStyle(.plain)
        }
        .padding(8)
        .background(wash, in: RoundedRectangle(cornerRadius: 10))
    }
}
