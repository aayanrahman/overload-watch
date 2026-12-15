import Charts
import OverloadCore
import SwiftUI

struct StatHistoryView: View {
    @Bindable var store: OverloadStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    statProgressChartCard

                    windowHistoryCard

                    workoutLogCard
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .background(OverloadTheme.background)
            .navigationTitle("History")
        }
    }

    private struct StatLevelPoint: Identifiable {
        let id: String
        let stat: Stat
        let totalLevels: Double
    }

    private var statProgressChartCard: some View {
        let state = store.playerState
        let points = Stat.allCases.map { stat in
            let p = state.progress(for: stat)
            return StatLevelPoint(
                id: stat.rawValue,
                stat: stat,
                totalLevels: Double(p.level - 1) + p.lockedLevelProgress
            )
        }

        return VStack(alignment: .leading, spacing: 12) {
            Text("Stat Progression (Levels Earned)")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(OverloadTheme.textSecondary)

            Chart(points) { point in
                BarMark(
                    x: .value("Stat", point.stat.displayName),
                    y: .value("Progress", max(0.05, point.totalLevels))
                )
                .foregroundStyle(OverloadTheme.color(for: point.stat))
                .cornerRadius(8)
                .annotation(position: .top) {
                    let p = state.progress(for: point.stat)
                    Text("L\(p.level) · \(Int((p.lockedLevelProgress * 100).rounded()))%")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundStyle(OverloadTheme.color(for: point.stat))
                        .monospacedDigit()
                }
            }
            .chartYScale(domain: 0...Double(store.engine.config.defaultMaxStatLevel))
            .frame(height: 170)
        }
        .padding(16)
        .background(OverloadTheme.surface, in: RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(OverloadTheme.border, lineWidth: 1)
        )
    }

    private var windowHistoryCard: some View {
        let history = store.playerState.windowHistory.reversed()

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Workout Windows")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(OverloadTheme.textSecondary)
                Spacer()
                Text("Best streak \(store.playerState.streak.longestWindowStreak)")
                    .font(.system(.caption, design: .rounded, weight: .semibold))
                    .foregroundStyle(OverloadTheme.warning)
            }

            if history.isEmpty {
                Text("Cross your first white tick to start tracking completed workout windows.")
                    .font(.caption)
                    .foregroundStyle(OverloadTheme.textMuted)
                    .padding(.vertical, 6)
            } else {
                ForEach(Array(history.prefix(10))) { entry in
                    let cleared = entry.finalState == .completed
                    let tint = cleared ? OverloadTheme.color(for: entry.stat) : OverloadTheme.decay
                    HStack {
                        Image(systemName: cleared ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                            .foregroundStyle(tint)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(entry.stat.cardTitle) #\(entry.index)")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(OverloadTheme.textPrimary)
                            Text(entry.closedAt.formatted(date: .abbreviated, time: .shortened))
                                .font(.caption2)
                                .foregroundStyle(OverloadTheme.textMuted)
                        }
                        Spacer()
                        Text(entry.lostLevel ? "Lost level" : (cleared ? "Locked in" : "Missed"))
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(tint)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(tint.opacity(0.15), in: Capsule())
                    }
                    .padding(.vertical, 3)
                }
            }
        }
        .padding(16)
        .background(OverloadTheme.surface, in: RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(OverloadTheme.border, lineWidth: 1)
        )
    }

    private var workoutLogCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Session Log")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(OverloadTheme.textSecondary)

            if store.recentWorkouts.isEmpty {
                Text("No sessions logged yet. Start a workout on Apple Watch or backfill from Apple Health.")
                    .font(.caption)
                    .foregroundStyle(OverloadTheme.textMuted)
                    .padding(.vertical, 6)
            } else {
                ForEach(store.recentWorkouts, id: \.workoutID) { workout in
                    let accent = OverloadTheme.color(for: workout.primaryStat)

                    HStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(accent.opacity(0.18))
                                .frame(width: 36, height: 36)
                            Image(systemName: workout.activity.symbolName)
                                .foregroundStyle(accent)
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(workout.activity.displayName)
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(OverloadTheme.textPrimary)

                                if workout.windowLockedIn {
                                    pill("LOCKED", color: OverloadTheme.ringLockedWhite)
                                } else if workout.isBackfilled {
                                    pill("HEALTHKIT", color: OverloadTheme.cardio)
                                }
                            }

                            Text("\(CountdownFormatter.short(seconds: workout.durationSeconds)) · \(workout.endedAt.formatted(date: .abbreviated, time: .shortened))")
                                .font(.caption2)
                                .foregroundStyle(OverloadTheme.textMuted)
                        }

                        Spacer()

                        Text("+\(Int((workout.ringProgressDelta * 100).rounded()))%")
                            .font(.system(.footnote, design: .rounded, weight: .bold))
                            .foregroundStyle(accent)
                            .monospacedDigit()
                    }
                    .padding(.vertical, 3)
                }
            }
        }
        .padding(16)
        .background(OverloadTheme.surface, in: RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(OverloadTheme.border, lineWidth: 1)
        )
    }

    private func pill(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 8, weight: .bold, design: .rounded))
            .foregroundStyle(color)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(color.opacity(0.16), in: Capsule())
    }
}
