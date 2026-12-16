import OverloadCore
import SwiftUI

/// Guided breathing & meditation session on watchOS with an expanding/contracting lavender ring
/// (4s Inhale -> 2s Hold -> 6s Exhale), live HR stress-drop tracking, and Apple Health Mindful Session write-back.
struct GuidedBreathingView: View {
    @Bindable var store: OverloadStore
    @Bindable var workoutManager: LiveWorkoutManager
    let onFinish: (WorkoutRewardSummary) -> Void
    let onCancel: () -> Void

    @State private var targetMinutes: Int = 3
    @State private var isActive = false
    @State private var isSaving = false

    private let cycleDuration: TimeInterval = 12.0 // 4s inhale + 2s hold + 6s exhale

    var body: some View {
        Group {
            if isActive {
                activeBreathingView
            } else {
                durationPickerView
            }
        }
        .background(OverloadTheme.background)
    }

    private var durationPickerView: some View {
        ScrollView {
            VStack(spacing: 10) {
                Image(systemName: "wind")
                    .font(.title2)
                    .foregroundStyle(OverloadTheme.focus)

                Text("Guided Breathing")
                    .font(.system(.headline, weight: .bold))
                    .foregroundStyle(OverloadTheme.textPrimary)

                Text("4s inhale · 2s hold · 6s exhale. Logs as Mindful Minutes and awards a stress-drop bonus if HR falls.")
                    .font(.system(size: 10))
                    .foregroundStyle(OverloadTheme.textSecondary)
                    .multilineTextAlignment(.center)

                HStack(spacing: 6) {
                    ForEach([3, 5, 10], id: \.self) { mins in
                        Button {
                            WatchHaptics.tap()
                            targetMinutes = mins
                        } label: {
                            Text("\(mins)m")
                                .font(.system(.caption, design: .rounded, weight: .bold))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(targetMinutes == mins ? OverloadTheme.focus : OverloadTheme.surfaceElevated)
                        .foregroundStyle(targetMinutes == mins ? Color.black : OverloadTheme.textPrimary)
                    }
                }

                Button {
                    startSession()
                } label: {
                    Label("Start \(targetMinutes)m Session", systemImage: "play.fill")
                        .font(.system(.caption, weight: .bold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(OverloadTheme.focus)
                .foregroundStyle(Color.black)

                Button("Cancel", role: .cancel) {
                    onCancel()
                }
                .font(.caption2)
                .foregroundStyle(OverloadTheme.textMuted)
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 12)
        }
    }

    private var activeBreathingView: some View {
        TimelineView(.animation(minimumInterval: 0.05)) { context in
            let elapsed = workoutManager.elapsedSeconds
            let phaseInfo = breathingPhase(at: elapsed)
            let remaining = max(0, TimeInterval(targetMinutes * 60) - elapsed)

            VStack(spacing: 8) {
                HStack {
                    Text(phaseInfo.label)
                        .font(.system(.caption, weight: .bold))
                        .foregroundStyle(OverloadTheme.focus)
                    Spacer()
                    Text(CountdownFormatter.format(seconds: remaining))
                        .font(.system(.caption, design: .rounded, weight: .semibold))
                        .foregroundStyle(OverloadTheme.textSecondary)
                        .monospacedDigit()
                }

                ZStack {
                    Circle()
                        .fill(OverloadTheme.focus.opacity(0.14))
                        .frame(width: 78, height: 78)
                        .scaleEffect(0.55 + 0.45 * phaseInfo.expansion)

                    Circle()
                        .strokeBorder(OverloadTheme.focus.opacity(0.75), lineWidth: 2.5)
                        .frame(width: 68, height: 68)
                        .scaleEffect(0.55 + 0.45 * phaseInfo.expansion)

                    Circle()
                        .fill(OverloadTheme.focus.opacity(0.32))
                        .frame(width: 42, height: 42)
                        .scaleEffect(0.65 + 0.35 * phaseInfo.expansion)

                    Image(systemName: "eye.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(OverloadTheme.textPrimary)
                }
                .frame(height: 82)

                HStack(spacing: 10) {
                    HStack(spacing: 3) {
                        Image(systemName: "heart.fill")
                            .font(.system(size: 9))
                            .foregroundStyle(OverloadTheme.strength)
                        Text(workoutManager.heartRateBPM > 0 ? "\(Int(workoutManager.heartRateBPM)) BPM" : "-- BPM")
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundStyle(OverloadTheme.textSecondary)
                            .monospacedDigit()
                    }

                    if let startHR = workoutManager.startHeartRateBPM,
                       workoutManager.heartRateBPM > 0,
                       startHR - workoutManager.heartRateBPM >= 3
                    {
                        let drop = Int((startHR - workoutManager.heartRateBPM).rounded())
                        Text("−\(drop) BPM")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundStyle(OverloadTheme.healthy)
                            .monospacedDigit()
                    }
                }

                Button {
                    finishSession()
                } label: {
                    Text(isSaving ? "Saving..." : (remaining <= 1 ? "Complete" : "Finish & Log"))
                        .font(.system(.caption2, weight: .bold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(OverloadTheme.focus)
                .foregroundStyle(Color.black)
                .disabled(isSaving)
            }
            .padding(.horizontal, 8)
            .onChange(of: Int(elapsed)) { _, newSec in
                if newSec >= targetMinutes * 60 && !isSaving {
                    finishSession()
                }
            }
        }
    }

    private func breathingPhase(at elapsed: TimeInterval) -> (label: String, expansion: Double) {
        let t = elapsed.truncatingRemainder(dividingBy: cycleDuration)
        if t < 4.0 {
            // 4s Inhale: smooth ease-in-out 0 -> 1
            let p = t / 4.0
            let eased = 0.5 - 0.5 * cos(p * .pi)
            return ("Inhale", eased)
        } else if t < 6.0 {
            // 2s Hold at full expansion
            return ("Hold", 1.0)
        } else {
            // 6s Exhale: smooth ease-in-out 1 -> 0
            let p = (t - 6.0) / 6.0
            let eased = 0.5 + 0.5 * cos(p * .pi)
            return ("Exhale", eased)
        }
    }

    private func startSession() {
        isActive = true
        Task {
            await store.requestHealthKitAuthorization()
            await workoutManager.start(activity: .breathing)
        }
    }

    private func finishSession() {
        guard !isSaving else { return }
        isSaving = true
        Task {
            if let rawRecord = await workoutManager.endWorkout(
                estimatedMaxHeartRate: store.engine.config.recovery.estimatedMaxHeartRate
            ) {
                let mindfulUUID = await store.healthSync.saveMindfulSession(
                    startedAt: rawRecord.startedAt,
                    endedAt: rawRecord.endedAt
                )
                let finalRecord = WorkoutRecord(
                    id: rawRecord.id,
                    healthKitUUID: mindfulUUID ?? rawRecord.healthKitUUID,
                    activity: .breathing,
                    startedAt: rawRecord.startedAt,
                    endedAt: rawRecord.endedAt,
                    activeCalories: rawRecord.activeCalories,
                    averageHeartRate: rawRecord.averageHeartRate,
                    startHeartRate: rawRecord.startHeartRate,
                    endHeartRate: rawRecord.endHeartRate,
                    isBackfilled: false
                )
                let summary = store.recordCompletedWorkout(finalRecord)
                onFinish(summary)
            } else {
                onCancel()
            }
            isSaving = false
        }
    }
}
