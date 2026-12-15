import OverloadCore
import SwiftUI

struct ProfileView: View {
    @Bindable var store: OverloadStore

    var body: some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                let now = context.date
                let state = store.playerState
                let window = state.currentWindow

                ScrollView {
                    VStack(spacing: 16) {
                        playerRankCard(state: state)

                        workoutWindowCard(window: window, now: now)

                        attributesCard(state: state)

                        syncAndToolsCard
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
                .background(OverloadTheme.background)
                .onChange(of: Int(now.timeIntervalSince1970) / 15) { _, _ in
                    store.refreshState(at: now)
                }
            }
            .navigationTitle("OVERLOAD")
            .navigationBarTitleDisplayMode(.large)
        }
    }

    // MARK: - Sections

    private func playerRankCard(state: PlayerState) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                ZStack {
                    Circle()
                        .fill(OverloadTheme.rankAccent.opacity(0.18))
                        .frame(width: 54, height: 54)
                    Image(systemName: state.playerRank.badgeSymbol)
                        .font(.title2.bold())
                        .foregroundStyle(OverloadTheme.rankAccent)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(state.playerRank.title.uppercased())
                        .font(.system(.caption, design: .rounded, weight: .black))
                        .foregroundStyle(OverloadTheme.rankAccent)
                    Text("LEVEL \(state.playerLevel)")
                        .font(.system(.title2, design: .monospaced, weight: .black))
                        .foregroundStyle(OverloadTheme.textPrimary)
                        .monospacedDigit()
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 4) {
                    HStack(spacing: 4) {
                        Image(systemName: "flame.fill")
                            .foregroundStyle(OverloadTheme.strength)
                        Text("\(state.streak.currentWindowStreak)")
                            .font(.system(.headline, design: .monospaced, weight: .black))
                            .foregroundStyle(OverloadTheme.strength)
                            .monospacedDigit()
                    }
                    Text("WIN STREAK")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .foregroundStyle(OverloadTheme.textSecondary)
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(OverloadTheme.rankAccent.opacity(0.2))
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [OverloadTheme.rankAccent, OverloadTheme.cardio],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: max(6, proxy.size.width * state.playerLevelProgress))
                    }
                }
                .frame(height: 8)

                HStack {
                    Text("\(Int(state.xpIntoPlayerLevel)) / \(Int(state.xpForNextPlayerLevel)) XP TO LV \(state.playerLevel + 1)")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(OverloadTheme.textSecondary)
                        .monospacedDigit()
                    Spacer()
                    Text("\(state.totalWorkoutsCompleted) SESSIONS")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(OverloadTheme.textMuted)
                }
            }
        }
        .padding(16)
        .background(OverloadTheme.surface, in: RoundedRectangle(cornerRadius: 18))
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .strokeBorder(OverloadTheme.border, lineWidth: 1)
        )
    }

    private func workoutWindowCard(window: WorkoutWindow?, now: Date) -> some View {
        let windowState = window?.state ?? .open
        let tint = OverloadTheme.color(for: windowState)
        let remaining = window?.timeRemaining(at: now) ?? 0

        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("WORKOUT WINDOW #\(window?.index ?? 1)")
                        .font(.system(size: 11, weight: .black, design: .rounded))
                        .foregroundStyle(OverloadTheme.textSecondary)

                    Text(windowState.displayBadge)
                        .font(.system(.headline, design: .rounded, weight: .black))
                        .foregroundStyle(tint)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text(windowState.isActiveForTraining ? "CLOSES IN" : "NEXT WINDOW")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .foregroundStyle(OverloadTheme.textSecondary)
                    Text(CountdownFormatter.format(seconds: remaining))
                        .font(.system(.title3, design: .monospaced, weight: .black))
                        .foregroundStyle(tint)
                        .monospacedDigit()
                }
            }

            HStack(spacing: 18) {
                WindowRingsClusterView(
                    window: window,
                    outerDiameter: 118,
                    ringWidth: 10,
                    spacing: 4
                )
                .opacity(windowState == .cooldown ? 0.45 : 1.0)

                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Stat.allCases) { stat in
                        let goal = window?.goal(for: stat)
                        let accent = OverloadTheme.color(for: stat)
                        let current = Int((goal?.currentPoints ?? 0).rounded())
                        let target = Int((goal?.targetPoints ?? 100).rounded())
                        let filled = goal?.isFilled ?? false

                        HStack(spacing: 8) {
                            Circle()
                                .fill(accent)
                                .frame(width: 8, height: 8)
                            VStack(alignment: .leading, spacing: 1) {
                                HStack(spacing: 4) {
                                    Text(stat.displayName.uppercased())
                                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                                        .foregroundStyle(OverloadTheme.textPrimary)
                                    if filled {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.caption2)
                                            .foregroundStyle(accent)
                                    }
                                }
                                Text("\(current) / \(target) PTS")
                                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                                    .foregroundStyle(OverloadTheme.textSecondary)
                                    .monospacedDigit()
                            }
                        }
                    }
                }
                Spacer(minLength: 0)
            }

            if windowState == .completed || windowState == .missed {
                Button {
                    store.acknowledgeWindowTransition()
                } label: {
                    Text(windowState == .completed ? "ENTER COOLDOWN" : "ACKNOWLEDGE WINDOW")
                        .font(.system(.caption, design: .rounded, weight: .black))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .tint(OverloadTheme.cooldownTint)
            }
        }
        .padding(16)
        .background(OverloadTheme.surface, in: RoundedRectangle(cornerRadius: 18))
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .strokeBorder(tint.opacity(0.35), lineWidth: 1)
        )
    }

    private func attributesCard(state: PlayerState) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("CORE ATTRIBUTES")
                .font(.system(size: 11, weight: .black, design: .rounded))
                .foregroundStyle(OverloadTheme.textSecondary)

            ForEach(Stat.allCases) { stat in
                StatBarView(
                    stat: stat,
                    progress: state.progress(for: stat),
                    compact: false
                )
            }
        }
        .padding(16)
        .background(OverloadTheme.surface, in: RoundedRectangle(cornerRadius: 18))
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .strokeBorder(OverloadTheme.border, lineWidth: 1)
        )
    }

    private var syncAndToolsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("APPLE HEALTH & SYNC")
                .font(.system(size: 11, weight: .black, design: .rounded))
                .foregroundStyle(OverloadTheme.textSecondary)

            Button {
                Task {
                    await store.backfillFromHealthKit(days: 30)
                }
            } label: {
                HStack {
                    if store.isSyncingHealthKit {
                        ProgressView()
                    } else {
                        Image(systemName: "heart.text.square.fill")
                    }
                    Text(store.isSyncingHealthKit ? "BACKFILLING WORKOUTS..." : "BACKFILL PAST 30 DAYS FROM HEALTHKIT")
                        .font(.system(.caption, design: .rounded, weight: .black))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .tint(OverloadTheme.endurance)
            .foregroundStyle(Color.black)
            .disabled(store.isSyncingHealthKit)

            if let message = store.lastStatusMessage {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(OverloadTheme.textSecondary)
            }

            Divider()
                .overlay(OverloadTheme.border)

            HStack(spacing: 10) {
                Button {
                    _ = store.logSimulatedWorkout(activity: .running, durationMinutes: 25)
                } label: {
                    Text("SIMULATE RUN")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)

                Button {
                    store.debugSkipCooldownToNextWindow()
                } label: {
                    Text("NEXT WINDOW")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(16)
        .background(OverloadTheme.surface, in: RoundedRectangle(cornerRadius: 18))
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .strokeBorder(OverloadTheme.border, lineWidth: 1)
        )
    }
}
