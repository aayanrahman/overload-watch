import OverloadCore
import SwiftUI

/// Live watchOS workout HUD showing the stat's ring filling toward its crisp white target tick.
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
        let stat = activity.primaryStat
        let accent = OverloadTheme.color(for: stat)
        let avgHR = workoutManager.averageHeartRateBPM ?? (workoutManager.heartRateBPM > 0 ? workoutManager.heartRateBPM : nil)
        let estimate = store.engine.estimateLiveGain(
            activity: activity,
            durationSeconds: workoutManager.elapsedSeconds,
            activeCalories: workoutManager.activeCalories,
            averageHeartRate: avgHR,
            state: store.playerState
        )

        let progress = store.playerState.progress(for: stat)
        let window = store.playerState.window(for: stat)
        let willCrossTick = window.map { ($0.sessionProgress + estimate.estimatedRingDelta) + 1e-4 >= ($0.targetTickProgress - $0.lockedStartProgress) } ?? false

        return VStack(spacing: 7) {
            HStack {
                Text(activity.displayName)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(accent)
                    .lineLimit(1)
                Spacer()
                if workoutManager.phase == .paused {
                    Text("Paused")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(OverloadTheme.warning)
                } else if willCrossTick {
                    Text("Tick reached!")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(OverloadTheme.ringLockedWhite)
                }
            }

            HStack(spacing: 10) {
                OverloadRingView(
                    stat: stat,
                    progress: progress,
                    window: window,
                    liveAddedProgress: estimate.estimatedRingDelta,
                    diameter: 58
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text(CountdownFormatter.format(seconds: workoutManager.elapsedSeconds))
                        .font(.system(.title3, design: .rounded, weight: .bold))
                        .foregroundStyle(OverloadTheme.textPrimary)
                        .monospacedDigit()

                    let pctGain = Int((estimate.estimatedRingDelta * 100).rounded())
                    Text("+\(pctGain)% ring")
                        .font(.system(.caption2, design: .rounded, weight: .semibold))
                        .foregroundStyle(accent)
                        .monospacedDigit()
                }
                Spacer(minLength: 0)
            }

            HStack(spacing: 8) {
                metricTile(
                    icon: "heart.fill",
                    tint: OverloadTheme.strength,
                    value: workoutManager.heartRateBPM > 0 ? "\(Int(workoutManager.heartRateBPM))" : "--",
                    unit: "BPM"
                )

                metricTile(
                    icon: "flame.fill",
                    tint: OverloadTheme.cardio,
                    value: "\(Int(workoutManager.activeCalories))",
                    unit: "KCAL"
                )
            }

            if stat.hasWorkoutWindow && !willCrossTick {
                Text("Cross the white tick to lock in gains")
                    .font(.system(size: 9))
                    .foregroundStyle(OverloadTheme.textMuted)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 8)
    }

    private var controlsPage: some View {
        let activity = workoutManager.activity ?? .running
        let stat = activity.primaryStat
        let avgHR = workoutManager.averageHeartRateBPM ?? (workoutManager.heartRateBPM > 0 ? workoutManager.heartRateBPM : nil)
        let estimate = store.engine.estimateLiveGain(
            activity: activity,
            durationSeconds: workoutManager.elapsedSeconds,
            activeCalories: workoutManager.activeCalories,
            averageHeartRate: avgHR,
            state: store.playerState
        )
        let window = store.playerState.window(for: stat)
        let crossesTick = window.map { ($0.sessionProgress + estimate.estimatedRingDelta) + 1e-4 >= ($0.targetTickProgress - $0.lockedStartProgress) } ?? true

        return VStack(spacing: 10) {
            if stat.hasWorkoutWindow && !crossesTick {
                Text("Finish the session to lock in your gains.")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(OverloadTheme.warning)
                    .multilineTextAlignment(.center)
            }

            Button {
                workoutManager.togglePause()
            } label: {
                Label(
                    workoutManager.phase == .paused ? "Resume" : "Pause",
                    systemImage: workoutManager.phase == .paused ? "play.fill" : "pause.fill"
                )
                .font(.system(.caption, weight: .semibold))
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(OverloadTheme.warning)
            .foregroundStyle(Color.black)

            Button {
                guard !isEnding else { return }
                isEnding = true
                Task {
                    if let record = await workoutManager.endWorkout() {
                        if record.activity == .meditation {
                            await store.healthKit.saveMindfulSession(
                                startedAt: record.startedAt,
                                endedAt: record.endedAt
                            )
                        }
                        let summary = store.recordCompletedWorkout(record)
                        onFinish(summary)
                    } else {
                        onDiscard()
                    }
                    isEnding = false
                }
            } label: {
                Label(isEnding ? "Saving..." : (crossesTick ? "End & Lock In" : "End Session"), systemImage: "checkmark.circle.fill")
                    .font(.system(.caption, weight: .semibold))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(OverloadTheme.cardio)
            .foregroundStyle(Color.black)
            .disabled(isEnding)

            Button(role: .destructive) {
                Task {
                    await workoutManager.discardWorkout()
                    onDiscard()
                }
            } label: {
                Text("Discard")
                    .font(.caption2)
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
                    .font(.system(size: 8, weight: .semibold))
                    .foregroundStyle(OverloadTheme.textMuted)
            }
            Text(value)
                .font(.system(.body, design: .rounded, weight: .bold))
                .foregroundStyle(OverloadTheme.textPrimary)
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(7)
        .background(OverloadTheme.surface, in: RoundedRectangle(cornerRadius: 10))
    }
}
