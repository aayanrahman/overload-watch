import OverloadCore
import SwiftUI

/// Live watchOS workout HUD displaying real-time biometrics, projected XP, and filling circles.
struct LiveWorkoutView: View {
    @Bindable var store: OverloadStore
    @Bindable var workoutManager: LiveWorkoutManager
    let onFinish: (WorkoutRewardSummary) -> Void
    let onDiscard: () -> Void

    @State private var selectedPage = 1
    @State private var isEnding = false

    var body: some View {
        TabView(selection: $selectedPage) {
            controlsPage
                .tag(0)

            metricsPage
                .tag(1)
        }
        .background(OverloadTheme.background)
    }

    private var metricsPage: some View {
        let activity = workoutManager.activity ?? .running
        let estimate = store.engine.estimateLiveGain(
            activity: activity,
            durationSeconds: workoutManager.elapsedSeconds,
            activeCalories: workoutManager.activeCalories,
            distanceMeters: workoutManager.distanceMeters,
            averageHeartRate: workoutManager.averageHeartRateBPM ?? (workoutManager.heartRateBPM > 0 ? workoutManager.heartRateBPM : nil),
            state: store.playerState
        )

        let window = store.playerState.currentWindow
        let isActiveWindow = window?.state.isActiveForTraining ?? false

        return VStack(spacing: 6) {
            HStack {
                Label(activity.displayName.uppercased(), systemImage: activity.symbolName)
                    .font(.system(size: 10, weight: .black, design: .rounded))
                    .foregroundStyle(OverloadTheme.textSecondary)
                Spacer()
                if workoutManager.phase == .paused {
                    Text("PAUSED")
                        .font(.system(size: 9, weight: .black, design: .rounded))
                        .foregroundStyle(OverloadTheme.strength)
                }
            }

            HStack(spacing: 10) {
                WindowRingsClusterView(
                    cardioProgress: projectedProgress(for: .cardio, window: window, added: isActiveWindow ? estimate.ringPointsByStat[.cardio] ?? 0 : 0),
                    enduranceProgress: projectedProgress(for: .endurance, window: window, added: isActiveWindow ? estimate.ringPointsByStat[.endurance] ?? 0 : 0),
                    strengthProgress: projectedProgress(for: .strength, window: window, added: isActiveWindow ? estimate.ringPointsByStat[.strength] ?? 0 : 0),
                    outerDiameter: 56,
                    ringWidth: 5,
                    spacing: 2.5
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text(CountdownFormatter.format(seconds: workoutManager.elapsedSeconds))
                        .font(.system(.title3, design: .monospaced, weight: .heavy))
                        .foregroundStyle(OverloadTheme.textPrimary)
                        .monospacedDigit()

                    Text("+\(Int(estimate.estimatedXP)) XP")
                        .font(.system(.caption, design: .monospaced, weight: .heavy))
                        .foregroundStyle(OverloadTheme.windowOpen)
                        .monospacedDigit()
                }
                Spacer(minLength: 0)
            }

            HStack(spacing: 8) {
                metricTile(
                    icon: "heart.fill",
                    tint: OverloadTheme.cardio,
                    value: workoutManager.heartRateBPM > 0 ? "\(Int(workoutManager.heartRateBPM))" : "--",
                    unit: "BPM"
                )

                metricTile(
                    icon: "flame.fill",
                    tint: OverloadTheme.strength,
                    value: "\(Int(workoutManager.activeCalories))",
                    unit: "KCAL"
                )
            }

            if workoutManager.distanceMeters > 0 {
                HStack {
                    Image(systemName: "figure.run")
                        .font(.caption2)
                        .foregroundStyle(OverloadTheme.endurance)
                    Text(String(format: "%.2f km", workoutManager.distanceMeters / 1000.0))
                        .font(.system(.caption, design: .monospaced, weight: .bold))
                        .foregroundStyle(OverloadTheme.textPrimary)
                        .monospacedDigit()
                    Spacer()
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(OverloadTheme.surface, in: RoundedRectangle(cornerRadius: 8))
            }
        }
        .padding(.horizontal, 8)
    }

    private var controlsPage: some View {
        VStack(spacing: 12) {
            Text("SESSION CONTROLS")
                .font(.system(size: 10, weight: .black, design: .rounded))
                .foregroundStyle(OverloadTheme.textSecondary)

            Button {
                workoutManager.togglePause()
            } label: {
                Label(
                    workoutManager.phase == .paused ? "RESUME" : "PAUSE",
                    systemImage: workoutManager.phase == .paused ? "play.fill" : "pause.fill"
                )
                .font(.system(.caption, design: .rounded, weight: .heavy))
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(OverloadTheme.strength)
            .foregroundStyle(Color.black)

            Button {
                guard !isEnding else { return }
                isEnding = true
                Task {
                    if let record = await workoutManager.endWorkout() {
                        let summary = store.recordCompletedWorkout(record)
                        onFinish(summary)
                    } else {
                        onDiscard()
                    }
                    isEnding = false
                }
            } label: {
                Label(isEnding ? "SAVING..." : "END & CLAIM XP", systemImage: "checkmark.circle.fill")
                    .font(.system(.caption, design: .rounded, weight: .heavy))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(OverloadTheme.windowOpen)
            .foregroundStyle(Color.black)
            .disabled(isEnding)

            Button(role: .destructive) {
                Task {
                    await workoutManager.discardWorkout()
                    onDiscard()
                }
            } label: {
                Text("DISCARD")
                    .font(.system(.caption2, design: .rounded, weight: .bold))
            }
            .disabled(isEnding)
        }
        .padding(.horizontal, 8)
    }

    private func metricTile(icon: String, tint: Color, value: String, unit: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 10))
                    .foregroundStyle(tint)
                Text(unit)
                    .font(.system(size: 8, weight: .bold, design: .rounded))
                    .foregroundStyle(OverloadTheme.textSecondary)
            }
            Text(value)
                .font(.system(.body, design: .monospaced, weight: .heavy))
                .foregroundStyle(OverloadTheme.textPrimary)
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(7)
        .background(OverloadTheme.surface, in: RoundedRectangle(cornerRadius: 10))
    }

    private func projectedProgress(for stat: Stat, window: WorkoutWindow?, added: Double) -> Double {
        guard let goal = window?.goal(for: stat) else { return 0 }
        return min((goal.currentPoints + added) / max(goal.targetPoints, 1), 1.0)
    }
}
