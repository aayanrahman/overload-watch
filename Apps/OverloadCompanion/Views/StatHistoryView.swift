import Charts
import OverloadCore
import SwiftUI

struct StatHistoryView: View {
    @Bindable var store: OverloadStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    xpBreakdownChartCard

                    windowHistoryCard

                    workoutLogCard
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .background(OverloadTheme.background)
            .navigationTitle("Stat History")
        }
    }

    // MARK: - Chart

    private struct StatBarPoint: Identifiable {
        let id: String
        let stat: Stat
        let totalXP: Double
    }

    private var xpBreakdownChartCard: some View {
        let state = store.playerState
        let points = Stat.allCases.map { stat in
            StatBarPoint(
                id: stat.rawValue,
                stat: stat,
                totalXP: state.progress(for: stat).totalXP
            )
        }

        return VStack(alignment: .leading, spacing: 12) {
            Text("ATTRIBUTE XP DISTRIBUTION")
                .font(.system(size: 11, weight: .black, design: .rounded))
                .foregroundStyle(OverloadTheme.textSecondary)

            Chart(points) { point in
                BarMark(
                    x: .value("Stat", point.stat.displayName),
                    y: .value("XP", point.totalXP)
                )
                .foregroundStyle(OverloadTheme.color(for: point.stat))
                .cornerRadius(8)
                .annotation(position: .top) {
                    Text("\(Int(point.totalXP))")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(OverloadTheme.color(for: point.stat))
                }
            }
            .frame(height: 170)
            .chartYAxis {
                AxisMarks(position: .leading)
            }
        }
        .padding(16)
        .background(OverloadTheme.surface, in: RoundedRectangle(cornerRadius: 18))
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .strokeBorder(OverloadTheme.border, lineWidth: 1)
        )
    }

    // MARK: - Window History

    private var windowHistoryCard: some View {
        let history = store.playerState.windowHistory.reversed()

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("RECENT WORKOUT WINDOWS")
                    .font(.system(size: 11, weight: .black, design: .rounded))
                    .foregroundStyle(OverloadTheme.textSecondary)
                Spacer()
                Text("BEST STREAK \(store.playerState.streak.longestWindowStreak)")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(OverloadTheme.strength)
            }

            if history.isEmpty {
                Text("Complete your first workout window to start building window history.")
                    .font(.caption)
                    .foregroundStyle(OverloadTheme.textMuted)
                    .padding(.vertical, 8)
            } else {
                ForEach(Array(history.prefix(8))) { entry in
                    let cleared = entry.finalState == .completed
                    let tint = cleared ? OverloadTheme.windowOpen : OverloadTheme.missedTint
                    HStack {
                        Image(systemName: cleared ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .foregroundStyle(tint)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("WINDOW #\(entry.index)")
                                .font(.system(.caption, design: .rounded, weight: .bold))
                                .foregroundStyle(OverloadTheme.textPrimary)
                            Text(entry.closedAt.formatted(date: .abbreviated, time: .shortened))
                                .font(.caption2)
                                .foregroundStyle(OverloadTheme.textSecondary)
                        }
                        Spacer()
                        Text("\(entry.filledRings)/\(entry.totalRings) RINGS")
                            .font(.system(size: 11, weight: .heavy, design: .monospaced))
                            .foregroundStyle(tint)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(tint.opacity(0.15), in: Capsule())
                    }
                    .padding(.vertical, 4)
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

    // MARK: - Workout Log

    private var workoutLogCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("SESSION LOG")
                .font(.system(size: 11, weight: .black, design: .rounded))
                .foregroundStyle(OverloadTheme.textSecondary)

            if store.recentWorkouts.isEmpty {
                Text("No workouts logged yet. Start a session on Apple Watch or backfill from Apple Health.")
                    .font(.caption)
                    .foregroundStyle(OverloadTheme.textMuted)
                    .padding(.vertical, 8)
            } else {
                ForEach(store.recentWorkouts, id: \.workoutID) { workout in
                    let activity = workout.activity
                    let accent = OverloadTheme.color(for: store.engine.config.profile(for: activity).primaryStat)

                    HStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(accent.opacity(0.18))
                                .frame(width: 38, height: 38)
                            Image(systemName: activity.symbolName)
                                .foregroundStyle(accent)
                        }

                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text(activity.displayName.uppercased())
                                    .font(.system(.caption, design: .rounded, weight: .heavy))
                                    .foregroundStyle(OverloadTheme.textPrimary)

                                if workout.isBackfilled {
                                    tag("HEALTHKIT", color: OverloadTheme.endurance)
                                } else if workout.wasInsideActiveWindow {
                                    tag("WINDOW", color: OverloadTheme.windowOpen)
                                }
                            }

                            Text("\(CountdownFormatter.short(seconds: workout.durationSeconds)) · \(Int(workout.activeCalories)) kcal · \(workout.endedAt.formatted(date: .abbreviated, time: .shortened))")
                                .font(.caption2)
                                .foregroundStyle(OverloadTheme.textSecondary)
                        }

                        Spacer()

                        Text("+\(Int(workout.totalXPGained)) XP")
                            .font(.system(.caption, design: .monospaced, weight: .black))
                            .foregroundStyle(OverloadTheme.windowOpen)
                            .monospacedDigit()
                    }
                    .padding(.vertical, 4)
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

    private func tag(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 8, weight: .black, design: .monospaced))
            .foregroundStyle(color)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(color.opacity(0.16), in: Capsule())
    }
}
