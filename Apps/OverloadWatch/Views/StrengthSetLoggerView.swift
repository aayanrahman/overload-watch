import OverloadCore
import SwiftUI

/// Quick watchOS Strength set logger organized by muscle-group split (Push / Pull / Legs / Core)
/// with 48-hour split rotation suggestion and per-window equipment variety lockout.
struct StrengthSetLoggerView: View {
    @Bindable var store: OverloadStore
    @Environment(\.dismiss) private var dismiss

    @State private var selectedSplit: MuscleSplit
    @State private var feedbackMessage: String?
    @State private var didLockInWindow = false

    init(store: OverloadStore, initialSplit: MuscleSplit? = nil) {
        self.store = store
        self._selectedSplit = State(initialValue: initialSplit ?? store.suggestedStrengthSplit().recommended)
    }

    var body: some View {
        let state = store.playerState
        let progress = state.progress(for: .strength)
        let window = state.window(for: .strength)
        let isResting = window?.state.showsLockedWhiteRing == true
        let lockedSet = window?.lockedExercises ?? []
        let suggestion = store.suggestedStrengthSplit()

        ScrollView {
            VStack(spacing: 8) {
                // Live Strength ring header
                HStack(spacing: 10) {
                    OverloadRingView(
                        stat: .strength,
                        progress: progress,
                        window: window,
                        diameter: 52
                    )

                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(selectedSplit.displayName) Sets")
                            .font(.system(.subheadline, weight: .semibold))
                            .foregroundStyle(OverloadTheme.strength)
                        Text(progress.levelLabel)
                            .font(.system(.caption2, design: .rounded))
                            .foregroundStyle(OverloadTheme.textSecondary)
                        if isResting {
                            Text("Session complete. Rest and recover.")
                                .font(.system(size: 10))
                                .foregroundStyle(OverloadTheme.textSecondary)
                        } else {
                            let pct = Int(((window?.sliceCompletionFraction ?? 0) * 100).rounded())
                            Text("Window \(pct)% · \(lockedSet.count)/3 moves")
                                .font(.system(size: 10, weight: .medium, design: .rounded))
                                .foregroundStyle(OverloadTheme.textMuted)
                                .monospacedDigit()
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(9)
                .background(OverloadTheme.surface, in: RoundedRectangle(cornerRadius: 12))

                // Split selector (Push / Pull / Legs / Core)
                HStack(spacing: 4) {
                    ForEach(MuscleSplit.allCases) { split in
                        let isSelected = selectedSplit == split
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
                                    isSelected ? OverloadTheme.strength : OverloadTheme.surfaceElevated,
                                    in: RoundedRectangle(cornerRadius: 8)
                                )
                                .foregroundStyle(
                                    isSelected ? Color.black : (resting48h ? OverloadTheme.textMuted : OverloadTheme.textPrimary)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }

                Text(selectedSplit.muscleGroupsSubtitle + (suggestion.recommended == selectedSplit ? " · Suggested" : ""))
                    .font(.system(size: 9))
                    .foregroundStyle(OverloadTheme.textMuted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 4)

                if let feedbackMessage {
                    Text(feedbackMessage)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(didLockInWindow ? OverloadTheme.healthy : OverloadTheme.warning)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 4)
                }

                if isResting {
                    if window?.proteinRecoveryApplied == false {
                        Button {
                            WatchHaptics.ringClosed()
                            _ = store.applyRecoveryShortcut(for: .strength)
                            feedbackMessage = "Recovery fuel logged — cooldown shortened."
                        } label: {
                            Label("Log Recovery Protein", systemImage: "bolt.heart.fill")
                                .font(.system(.caption2, design: .rounded, weight: .bold))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(OverloadTheme.strength)
                        .foregroundStyle(Color.black)
                    }

                    Button("Done") {
                        store.acknowledgeWindowTransition(for: .strength)
                        dismiss()
                    }
                    .buttonStyle(.bordered)
                } else {
                    ForEach(selectedSplit.exercises) { exercise in
                        let isLocked = lockedSet.contains(exercise)

                        Button {
                            log(exercise)
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: isLocked ? "lock.fill" : exercise.symbolName)
                                    .font(.caption)
                                    .foregroundStyle(isLocked ? OverloadTheme.textMuted : OverloadTheme.strength)
                                    .frame(width: 20)

                                VStack(alignment: .leading, spacing: 1) {
                                    Text(exercise.displayName)
                                        .font(.system(.caption, weight: .semibold))
                                        .foregroundStyle(isLocked ? OverloadTheme.textMuted : OverloadTheme.textPrimary)
                                    Text(isLocked ? "Used this window — switch" : setSubtitle(for: exercise))
                                        .font(.system(size: 9, design: .rounded))
                                        .foregroundStyle(OverloadTheme.textMuted)
                                }

                                Spacer()

                                if !isLocked {
                                    Text("+SET")
                                        .font(.system(size: 9, weight: .bold, design: .rounded))
                                        .foregroundStyle(OverloadTheme.strength)
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .background(OverloadTheme.surface, in: RoundedRectangle(cornerRadius: 10))
                            .opacity(isLocked ? 0.55 : 1.0)
                        }
                        .buttonStyle(.plain)
                        .disabled(isLocked)
                    }
                }
            }
            .padding(.horizontal, 6)
            .padding(.bottom, 12)
        }
        .background(OverloadTheme.background)
    }

    private func log(_ exercise: StrengthExercise) {
        let record = StrengthSetRecord(
            exercise: exercise,
            sets: 3,
            reps: exercise.defaultReps,
            weightKg: exercise.defaultLoadKg,
            loggedAt: .now
        )
        let outcome = store.logStrengthSet(record)
        switch outcome {
        case .logged(let delta, _, _, let lockedIn, let levelUp, _):
            let pct = Int((delta * 100).rounded())
            if lockedIn {
                didLockInWindow = true
                if let levelUp {
                    feedbackMessage = "Reached Level \(levelUp.upperBound)! Rest and recover."
                } else {
                    feedbackMessage = "Session locked in! Rest and recover."
                }
            } else {
                feedbackMessage = "\(exercise.displayName) +\(pct)% — switch exercises to continue."
            }
        case .exerciseLockedForWindow:
            feedbackMessage = "Switch to another exercise to keep filling your ring."
        case .windowInCooldown:
            feedbackMessage = "Strength is resting — recover before next window."
        }
    }

    private func setSubtitle(for exercise: StrengthExercise) -> String {
        if exercise == .plank {
            return "3 × \(exercise.defaultReps)s hold"
        }
        if exercise.isBodyweight {
            return "3 × \(exercise.defaultReps) reps"
        }
        return "3 × \(exercise.defaultReps) @ \(Int(exercise.defaultLoadKg)) kg"
    }
}
