import OverloadCore
import SwiftUI

/// Live watchOS workout HUD showing the stat's ring filling toward its crisp white target tick.
/// During a Strength session with a muscle split, includes a swipeable Sets tab to log sets live
/// while `HKWorkoutSession` streams live heart rate and calories.
struct LiveWorkoutView: View {
    @Bindable var store: OverloadStore
    @Bindable var workoutManager: LiveWorkoutManager
    let onFinish: (WorkoutRewardSummary) -> Void
    let onDiscard: () -> Void

    @State private var selectedPage = 1
    @State private var isEnding = false
    @State private var setFeedback: String?

    var body: some View {
        TabView(selection: $selectedPage) {
            controlsPage
                .tag(0)

            metricsPage
                .tag(1)

            if workoutManager.activity?.primaryStat == .strength {
                liveStrengthSetsPage
                    .tag(2)
            }
        }
        .background(OverloadTheme.background)
        .onChange(of: workoutManager.elapsedSeconds) { _, elapsed in
            guard workoutManager.activity == .breathing,
                  workoutManager.phase == .running,
                  let target = workoutManager.targetDurationSeconds,
                  GuidedBreathingPacer.isComplete(atElapsed: elapsed, targetSeconds: target)
            else { return }
            endAndSave()
        }
    }

    private var breathingCue: String {
        let elapsed = workoutManager.elapsedSeconds
        let cue = GuidedBreathingPacer.phase(atElapsed: elapsed) == .inhale ? "Breathe in" : "Breathe out"
        let remaining = Int(GuidedBreathingPacer.secondsRemainingInPhase(atElapsed: elapsed).rounded(.up))
        return "\(cue) · \(remaining)s"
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
        let liveAdded = (stat == .strength && !workoutManager.liveLoggedSets.isEmpty) ? 0 : estimate.estimatedRingDelta
        let willCrossTick = window.map {
            $0.state.showsLockedWhiteRing || (($0.sessionProgress + liveAdded) + 1e-4 >= ($0.targetTickProgress - $0.lockedStartProgress))
        } ?? false

        return VStack(spacing: 7) {
            HStack {
                Text(headerTitle(activity: activity))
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
                if activity == .breathing {
                    BreathingPacerView(elapsed: workoutManager.elapsedSeconds, diameter: 58)
                } else {
                    OverloadRingView(
                        stat: stat,
                        progress: progress,
                        window: window,
                        liveAddedProgress: liveAdded,
                        diameter: 58
                    )
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(CountdownFormatter.format(seconds: workoutManager.elapsedSeconds))
                        .font(.system(.title3, design: .rounded, weight: .bold))
                        .foregroundStyle(OverloadTheme.textPrimary)
                        .monospacedDigit()

                    if stat == .strength && !workoutManager.liveLoggedSets.isEmpty {
                        Text("\(workoutManager.liveLoggedSets.count) exercise\(workoutManager.liveLoggedSets.count == 1 ? "" : "s") logged")
                            .font(.system(.caption2, design: .rounded, weight: .semibold))
                            .foregroundStyle(accent)
                    } else if activity == .breathing {
                        Text(breathingCue)
                            .font(.system(.caption2, design: .rounded, weight: .semibold))
                            .foregroundStyle(accent)
                            .monospacedDigit()
                    } else {
                        let pctGain = Int((estimate.estimatedRingDelta * 100).rounded())
                        Text("+\(pctGain)% ring")
                            .font(.system(.caption2, design: .rounded, weight: .semibold))
                            .foregroundStyle(accent)
                            .monospacedDigit()
                    }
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

            if stat == .strength {
                Text("Swipe right to log \(workoutManager.muscleSplit?.displayName ?? "Strength") sets →")
                    .font(.system(size: 9))
                    .foregroundStyle(OverloadTheme.textMuted)
                    .lineLimit(1)
            } else if stat.hasWorkoutWindow && !willCrossTick {
                Text("Cross the white tick to lock in gains")
                    .font(.system(size: 9))
                    .foregroundStyle(OverloadTheme.textMuted)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 8)
    }

    private var liveStrengthSetsPage: some View {
        let split = workoutManager.muscleSplit ?? store.suggestedStrengthSplit().recommended
        let window = store.playerState.window(for: .strength)
        let lockedSet = window?.lockedExercises ?? []
        let isResting = window?.state.showsLockedWhiteRing == true

        return ScrollView {
            VStack(spacing: 6) {
                HStack {
                    Text("\(split.displayName) Sets")
                        .font(.system(.caption, weight: .bold))
                        .foregroundStyle(OverloadTheme.strength)
                    Spacer()
                    Text("\(lockedSet.count)/3 moves")
                        .font(.system(size: 9, weight: .semibold, design: .rounded))
                        .foregroundStyle(OverloadTheme.textMuted)
                }
                .padding(.horizontal, 4)

                if let setFeedback {
                    Text(setFeedback)
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(isResting ? OverloadTheme.healthy : OverloadTheme.warning)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 4)
                }

                ForEach(split.exercises) { exercise in
                    let isLocked = lockedSet.contains(exercise) || isResting
                    Button {
                        let rec = StrengthSetRecord(
                            exercise: exercise,
                            sets: 3,
                            reps: exercise.defaultReps,
                            weightKg: exercise.defaultLoadKg,
                            loggedAt: .now
                        )
                        let outcome = store.logStrengthSet(rec)
                        if case .logged(let delta, _, _, let lockedIn, _, _) = outcome {
                            workoutManager.recordLiveSet(rec)
                            setFeedback = lockedIn
                                ? "White tick reached! End session to save."
                                : "\(exercise.displayName) +\(Int((delta * 100).rounded()))%"
                        } else if case .exerciseLockedForWindow = outcome {
                            setFeedback = "Already used this window — switch."
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: isLocked ? "lock.fill" : exercise.symbolName)
                                .font(.caption2)
                                .foregroundStyle(isLocked ? OverloadTheme.textMuted : OverloadTheme.strength)
                                .frame(width: 16)
                            Text(exercise.displayName)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(isLocked ? OverloadTheme.textMuted : OverloadTheme.textPrimary)
                                .lineLimit(1)
                            Spacer()
                            if !isLocked {
                                Text("+SET")
                                    .font(.system(size: 9, weight: .bold, design: .rounded))
                                    .foregroundStyle(OverloadTheme.strength)
                            }
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 7)
                        .background(OverloadTheme.surface, in: RoundedRectangle(cornerRadius: 9))
                        .opacity(isLocked ? 0.5 : 1.0)
                    }
                    .buttonStyle(.plain)
                    .disabled(isLocked)
                }
            }
            .padding(.horizontal, 6)
            .padding(.bottom, 10)
        }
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
        let crossesTick = window.map {
            $0.state.showsLockedWhiteRing || (($0.sessionProgress + estimate.estimatedRingDelta) + 1e-4 >= ($0.targetTickProgress - $0.lockedStartProgress))
        } ?? true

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
                endAndSave()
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

    private func endAndSave() {
        guard !isEnding else { return }
        isEnding = true
        Task {
            if let record = await workoutManager.endWorkout(
                estimatedMaxHeartRate: store.engine.config.recovery.estimatedMaxHeartRate
            ) {
                var finalRecord = record
                if record.activity == .meditation || record.activity == .breathing {
                    if let mindfulUUID = await store.healthSync.saveMindfulSession(
                        startedAt: record.startedAt,
                        endedAt: record.endedAt
                    ) {
                        finalRecord = WorkoutRecord(
                            id: record.id,
                            healthKitUUID: mindfulUUID,
                            activity: record.activity,
                            startedAt: record.startedAt,
                            endedAt: record.endedAt,
                            activeCalories: record.activeCalories,
                            distanceMeters: record.distanceMeters,
                            averageHeartRate: record.averageHeartRate,
                            startHeartRate: record.startHeartRate,
                            endHeartRate: record.endHeartRate,
                            isBackfilled: false
                        )
                    }
                }
                let summary = store.recordCompletedWorkout(finalRecord)
                onFinish(summary)
            } else {
                onDiscard()
            }
            isEnding = false
        }
    }

    private func headerTitle(activity: ActivityType) -> String {
        if let split = workoutManager.muscleSplit {
            return "\(split.displayName) · \(activity.displayName)"
        }
        return activity.displayName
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
