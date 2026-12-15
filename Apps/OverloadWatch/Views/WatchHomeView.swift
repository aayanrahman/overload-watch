import OverloadCore
import SwiftUI

/// Primary watchOS home screen built around the circle-filling, workout window, and cooldown loop.
struct WatchHomeView: View {
    @Bindable var store: OverloadStore
    @Bindable var workoutManager: LiveWorkoutManager

    @State private var showingActivityPicker = false
    @State private var showingLiveWorkout = false
    @State private var latestSummary: WorkoutRewardSummary?

    var body: some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                let now = context.date
                let state = store.playerState
                let window = state.currentWindow

                ScrollView {
                    VStack(spacing: 12) {
                        headerBar(state: state, window: window)

                        windowHeroCard(window: window, now: now)

                        primaryActionButtons(window: window)

                        statBarsSection(state: state)

                        NavigationLink {
                            WatchStatsDetailView(
                                store: store,
                                onSimulatedSummary: { summary in
                                    latestSummary = summary
                                }
                            )
                        } label: {
                            HStack {
                                Image(systemName: "chart.bar.fill")
                                    .foregroundStyle(OverloadTheme.rankAccent)
                                Text("STATS & SYNC")
                                    .font(.system(.caption2, design: .rounded, weight: .bold))
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption2)
                                    .foregroundStyle(OverloadTheme.textMuted)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(OverloadTheme.surface, in: RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 6)
                    .padding(.bottom, 12)
                }
                .background(OverloadTheme.background)
                .onChange(of: Int(now.timeIntervalSince1970) / 15) { _, _ in
                    store.refreshState(at: now)
                }
            }
            .sheet(isPresented: $showingActivityPicker) {
                ActivityPickerView(
                    isWindowActive: store.playerState.currentWindow?.state.isActiveForTraining ?? false,
                    config: store.engine.config
                ) { activity in
                    showingActivityPicker = false
                    Task {
                        await store.requestHealthKitAuthorization()
                        await workoutManager.start(activity: activity)
                        showingLiveWorkout = true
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
                WorkoutSummaryView(summary: summary) {
                    latestSummary = nil
                    store.acknowledgeWindowTransition()
                }
            }
        }
    }

    // MARK: - Subviews

    private func headerBar(state: PlayerState, window: WorkoutWindow?) -> some View {
        HStack(spacing: 6) {
            HStack(spacing: 4) {
                Image(systemName: state.playerRank.badgeSymbol)
                    .font(.caption2)
                    .foregroundStyle(OverloadTheme.rankAccent)
                Text("LV \(state.playerLevel)")
                    .font(.system(.caption, design: .monospaced, weight: .heavy))
                    .foregroundStyle(OverloadTheme.textPrimary)
                    .monospacedDigit()
            }
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(OverloadTheme.surfaceElevated, in: Capsule())

            if state.streak.currentWindowStreak > 0 {
                HStack(spacing: 2) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(OverloadTheme.strength)
                    Text("\(state.streak.currentWindowStreak)")
                        .font(.system(.caption2, design: .monospaced, weight: .bold))
                        .foregroundStyle(OverloadTheme.strength)
                        .monospacedDigit()
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(OverloadTheme.strength.opacity(0.16), in: Capsule())
            }

            Spacer()

            if let window {
                let tint = OverloadTheme.color(for: window.state)
                Text(window.state.displayBadge)
                    .font(.system(size: 9, weight: .black, design: .rounded))
                    .foregroundStyle(tint)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(tint.opacity(0.16), in: Capsule())
            }
        }
    }

    private func windowHeroCard(window: WorkoutWindow?, now: Date) -> some View {
        let state = window?.state ?? .open
        let remaining = window?.timeRemaining(at: now) ?? 0
        let tint = OverloadTheme.color(for: state)

        return VStack(spacing: 8) {
            ZStack {
                WindowRingsClusterView(
                    window: window,
                    outerDiameter: 112,
                    ringWidth: 9,
                    spacing: 4
                )
                .opacity(state == .cooldown ? 0.45 : 1.0)

                VStack(spacing: 1) {
                    if state == .cooldown || state == .completed || state == .missed {
                        Image(systemName: state == .completed ? "checkmark.seal.fill" : "timer")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(tint)
                        Text(state == .completed ? "CLEAR" : "WAIT")
                            .font(.system(size: 9, weight: .black, design: .rounded))
                            .foregroundStyle(tint)
                    } else {
                        Text("\(window?.filledGoalsCount ?? 0)/\(window?.goals.count ?? 3)")
                            .font(.system(.headline, design: .monospaced, weight: .heavy))
                            .foregroundStyle(OverloadTheme.textPrimary)
                            .monospacedDigit()
                        Text("RINGS")
                            .font(.system(size: 8, weight: .bold, design: .rounded))
                            .foregroundStyle(OverloadTheme.textSecondary)
                    }
                }
            }

            // Countdown label
            VStack(spacing: 2) {
                Text(countdownCaption(for: state))
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .foregroundStyle(OverloadTheme.textSecondary)

                Text(CountdownFormatter.format(seconds: remaining))
                    .font(.system(.title3, design: .monospaced, weight: .heavy))
                    .foregroundStyle(tint)
                    .monospacedDigit()
            }

            // Mini circle progress pills for Cardio / Endurance / Strength
            if let window {
                HStack(spacing: 6) {
                    ForEach(Stat.allCases) { stat in
                        let goal = window.goal(for: stat)
                        let pct = Int(((goal?.progress ?? 0) * 100).rounded())
                        let filled = goal?.isFilled ?? false
                        let accent = OverloadTheme.color(for: stat)

                        VStack(spacing: 2) {
                            Text(stat.shortName)
                                .font(.system(size: 9, weight: .black, design: .rounded))
                                .foregroundStyle(accent)
                            if filled {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 11))
                                    .foregroundStyle(accent)
                            } else {
                                Text("\(pct)%")
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .foregroundStyle(OverloadTheme.textPrimary)
                                    .monospacedDigit()
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                        .background(accent.opacity(filled ? 0.22 : 0.10), in: RoundedRectangle(cornerRadius: 8))
                    }
                }
            }
        }
        .padding(10)
        .background(OverloadTheme.surface, in: RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(tint.opacity(0.28), lineWidth: 1)
        )
    }

    @ViewBuilder
    private func primaryActionButtons(window: WorkoutWindow?) -> some View {
        let state = window?.state ?? .open

        if state == .completed || state == .missed {
            Button {
                WatchHaptics.tap()
                store.acknowledgeWindowTransition()
            } label: {
                Label(
                    state == .completed ? "START COOLDOWN" : "ACKNOWLEDGE",
                    systemImage: "timer"
                )
                .font(.system(.caption, design: .rounded, weight: .black))
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(OverloadTheme.cooldownTint)
        } else {
            Button {
                WatchHaptics.tap()
                showingActivityPicker = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: state.isActiveForTraining ? "flame.fill" : "figure.run")
                    Text(primaryButtonTitle(for: state))
                        .font(.system(.caption, design: .rounded, weight: .black))
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(state.isActiveForTraining ? OverloadTheme.windowOpen : OverloadTheme.surfaceElevated)
            .foregroundStyle(state.isActiveForTraining ? Color.black : OverloadTheme.textPrimary)
        }
    }

    private func statBarsSection(state: PlayerState) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("ATTRIBUTES")
                .font(.system(size: 10, weight: .black, design: .rounded))
                .foregroundStyle(OverloadTheme.textMuted)
                .padding(.horizontal, 4)

            VStack(spacing: 10) {
                ForEach(Stat.allCases) { stat in
                    StatBarView(
                        stat: stat,
                        progress: state.progress(for: stat),
                        compact: true
                    )
                }
            }
            .padding(10)
            .background(OverloadTheme.surface, in: RoundedRectangle(cornerRadius: 14))
        }
    }

    private func countdownCaption(for state: WindowState) -> String {
        switch state {
        case .open: "WINDOW CLOSES IN"
        case .inProgress: "FILL CIRCLES BEFORE"
        case .completed: "WINDOW CLEAR · NEXT IN"
        case .missed: "MISSED · NEXT WINDOW IN"
        case .cooldown: "NEXT WINDOW IN"
        }
    }

    private func primaryButtonTitle(for state: WindowState) -> String {
        switch state {
        case .open: "TRAIN · 1.5x XP"
        case .inProgress: "CONTINUE WINDOW"
        case .cooldown, .completed, .missed: "OFF-WINDOW TRAIN"
        }
    }
}
