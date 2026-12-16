import OverloadCore
import SwiftUI

/// Main iPhone companion dashboard matching the calm dark vertical card stack:
/// Profile header -> Fitness section (Strength Workout, Cardio Workout, Focus) -> Recovery & HealthKit Sync.
struct ProfileView: View {
    @Bindable var store: OverloadStore
    @State private var selectedStatDetail: Stat?

    var body: some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 30)) { context in
                let now = context.date
                let state = store.playerState
                let readiness = state.readiness(at: now, config: store.engine.config)

                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        profileHeader(state: state, readiness: readiness)

                        if let dropMsg = store.levelDropBannerMessage {
                            levelDropBanner(dropMsg)
                        }

                        Text("Fitness")
                            .font(.subheadline)
                            .foregroundStyle(OverloadTheme.textMuted)
                            .padding(.horizontal, 4)

                        // Strength Workout, Cardio Workout, Focus cards
                        ForEach(Stat.allCases) { stat in
                            Button {
                                selectedStatDetail = stat
                            } label: {
                                StatDashboardCardView(
                                    stat: stat,
                                    progress: state.progress(for: stat),
                                    window: state.window(for: stat),
                                    showWindowCountdown: state.shouldShowWindowCountdownBar(for: stat),
                                    now: now,
                                    closingWarningSeconds: store.engine.config.windowSchedule.closingWarningSeconds,
                                    compact: false
                                )
                            }
                            .buttonStyle(.plain)
                        }

                        Text("Recovery & Sync")
                            .font(.subheadline)
                            .foregroundStyle(OverloadTheme.textMuted)
                            .padding(.top, 4)
                            .padding(.horizontal, 4)

                        recoveryAndSyncCard(state: state, now: now)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
                .background(OverloadTheme.background)
                .onChange(of: Int(now.timeIntervalSince1970) / 30) { _, _ in
                    store.refreshState(at: now)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .sheet(item: $selectedStatDetail) { stat in
                CompanionStatDetailSheet(stat: stat, store: store)
            }
        }
    }

    private func profileHeader(state: PlayerState, readiness: ReadinessStatus) -> some View {
        HStack(alignment: .center, spacing: 12) {
            OverloadRingsMark(size: 40)

            VStack(alignment: .leading, spacing: 3) {
                Text("Overload")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(OverloadTheme.textPrimary)

                HStack(spacing: 8) {
                    Text(readiness.displayTitle)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(OverloadTheme.color(for: readiness))

                    Text("·")
                        .foregroundStyle(OverloadTheme.textMuted)

                    Text("\(state.playerRank.title) · LV \(state.playerLevel)")
                        .font(.system(.footnote, design: .rounded, weight: .semibold))
                        .foregroundStyle(OverloadTheme.textSecondary)
                        .monospacedDigit()
                }
            }

            Spacer()

            ZStack {
                Circle()
                    .fill(OverloadTheme.focus.opacity(0.18))
                    .frame(width: 44, height: 44)
                Image(systemName: state.playerRank.badgeSymbol)
                    .font(.title3.bold())
                    .foregroundStyle(OverloadTheme.focus)
            }
            .overlay(
                Circle()
                    .strokeBorder(OverloadTheme.focus.opacity(0.55), lineWidth: 1.5)
            )
        }
        .padding(.horizontal, 4)
        .padding(.bottom, 4)
    }

    private func levelDropBanner(_ message: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "arrow.down.circle.fill")
                .foregroundStyle(OverloadTheme.decay)
            Text(message)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(OverloadTheme.textPrimary)
            Spacer()
            Button("Dismiss") {
                store.levelDropBannerMessage = nil
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(OverloadTheme.decay)
        }
        .padding(12)
        .background(OverloadTheme.decayWash, in: RoundedRectangle(cornerRadius: 12))
    }

    private func recoveryAndSyncCard(state: PlayerState, now: Date) -> some View {
        let isFrozen = state.isFrozen(at: now)

        return VStack(alignment: .leading, spacing: 12) {
            // Optional Recovery Protein Shortcuts for resting windows
            ForEach(Stat.windowedStats) { stat in
                if let window = state.window(for: stat),
                   window.state.showsLockedWhiteRing,
                   !window.proteinRecoveryApplied
                {
                    Button {
                        _ = store.applyRecoveryShortcut(for: stat)
                    } label: {
                        HStack {
                            Image(systemName: "bolt.heart.fill")
                            Text("Log Recovery Protein — Shorten \(stat.displayName) Cooldown")
                                .font(.footnote.weight(.semibold))
                            Spacer()
                        }
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(OverloadTheme.color(for: stat))
                    .foregroundStyle(Color.black)
                }
            }

            // Manual Sync Now + Last Synced timestamp
            VStack(alignment: .leading, spacing: 6) {
                Button {
                    Task {
                        await store.syncNow()
                    }
                } label: {
                    HStack {
                        if store.isSyncingHealthKit {
                            ProgressView()
                        } else {
                            Image(systemName: "arrow.triangle.2.circlepath")
                        }
                        Text(store.isSyncingHealthKit ? "Syncing Apple Health..." : "Sync Now")
                            .font(.footnote.weight(.semibold))
                        Spacer()
                        if let syncedAt = store.lastSyncedAt {
                            Text(syncedAt.formatted(.relative(presentation: .named)))
                                .font(.caption2.weight(.medium))
                                .opacity(0.75)
                        }
                    }
                    .padding(.vertical, 4)
                }
                .buttonStyle(.borderedProminent)
                .tint(OverloadTheme.cardio)
                .foregroundStyle(Color.black)
                .disabled(store.isSyncingHealthKit)

                HStack {
                    Text(store.lastSyncedAt.map { "Last synced \($0.formatted(date: .abbreviated, time: .shortened))" } ?? "Not synced with Apple Health yet")
                        .font(.caption2)
                        .foregroundStyle(OverloadTheme.textMuted)
                    Spacer()
                    Button("30d Backfill") {
                        Task {
                            await store.backfillFromHealthKit(days: 30)
                        }
                    }
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(OverloadTheme.cardio)
                    .disabled(store.isSyncingHealthKit)
                }
            }

            // Rest / Injury Freeze Toggle
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Rest / Injury Freeze")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(OverloadTheme.textPrimary)
                    Text(isFrozen ? "Window expiry & decay paused." : "Pause decay for travel, illness, or rest.")
                        .font(.caption)
                        .foregroundStyle(OverloadTheme.textMuted)
                }
                Spacer()
                Button(isFrozen ? "Resume" : "Freeze 3d") {
                    store.setRestFreeze(days: isFrozen ? nil : 3)
                }
                .buttonStyle(.bordered)
                .tint(OverloadTheme.focus)
            }

            Divider()
                .overlay(OverloadTheme.border)

            // Sound Effects Toggle (default on; respects Silent Mode)
            Toggle(isOn: $store.isSoundEnabled) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Sound Effects")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(OverloadTheme.textPrimary)
                    Text("Ring ticks, white-tick lock-in & level cues (respects Silent Mode).")
                        .font(.caption)
                        .foregroundStyle(OverloadTheme.textMuted)
                }
            }
            .tint(OverloadTheme.cardio)

            if let msg = store.lastStatusMessage {
                Text(msg)
                    .font(.caption)
                    .foregroundStyle(OverloadTheme.textSecondary)
            }
        }
        .padding(14)
        .background(OverloadTheme.surface, in: RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(OverloadTheme.border, lineWidth: 1)
        )
    }
}

/// Minimal three-ring Overload brand mark (pink, mint, lavender concentric arcs — circles only).
private struct OverloadRingsMark: View {
    let size: CGFloat

    var body: some View {
        let stroke = size * 0.085
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.094, green: 0.071, blue: 0.188),
                            Color(red: 0.031, green: 0.035, blue: 0.051),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            ring(diameter: size * 0.74, trim: 0.70, color: OverloadTheme.strength, stroke: stroke)
            ring(diameter: size * 0.54, trim: 0.58, color: OverloadTheme.cardio, stroke: stroke)
            ring(diameter: size * 0.34, trim: 0.44, color: OverloadTheme.focus, stroke: stroke)
        }
        .frame(width: size, height: size)
        .overlay(
            RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                .strokeBorder(OverloadTheme.border, lineWidth: 1)
        )
        .accessibilityHidden(true)
    }

    private func ring(diameter: CGFloat, trim: CGFloat, color: Color, stroke: CGFloat) -> some View {
        ZStack {
            Circle()
                .stroke(color.opacity(0.18), lineWidth: stroke)
            Circle()
                .trim(from: 0, to: trim)
                .stroke(color, style: StrokeStyle(lineWidth: stroke, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .frame(width: diameter, height: diameter)
    }
}

/// Tappable stat detail & quick set-logging sheet on iPhone companion.
private struct CompanionStatDetailSheet: View {
    let stat: Stat
    @Bindable var store: OverloadStore
    @Environment(\.dismiss) private var dismiss
    @State private var feedback: String?
    @State private var selectedSplit: MuscleSplit?

    var body: some View {
        let state = store.playerState
        let progress = state.progress(for: stat)
        let window = state.window(for: stat)
        let accent = OverloadTheme.color(for: stat)
        let isResting = window?.state.showsLockedWhiteRing == true
        let splitSuggestion = store.suggestedStrengthSplit()
        let activeSplit = selectedSplit ?? splitSuggestion.recommended

        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    OverloadRingView(
                        stat: stat,
                        progress: progress,
                        window: window,
                        diameter: 108
                    )
                    .padding(.top, 6)

                    VStack(spacing: 4) {
                        Text(stat.cardTitle)
                            .font(.title3.weight(.bold))
                            .foregroundStyle(accent)
                        Text("\(progress.levelLabel) · \(Int((progress.lockedLevelProgress * 100).rounded()))% toward next level")
                            .font(.system(.subheadline, design: .rounded))
                            .foregroundStyle(OverloadTheme.textSecondary)
                            .monospacedDigit()
                    }

                    if stat.hasWorkoutWindow, let window {
                        WorkoutWindowSubCardView(
                            stat: stat,
                            window: window,
                            now: .now,
                            closingWarningSeconds: store.engine.config.windowSchedule.closingWarningSeconds,
                            compact: false
                        )
                    }

                    // Rulebook guidance (paraphrased original copy)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("How \(stat.displayName) works")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(OverloadTheme.textPrimary)
                        Text(rulebookCopy(for: stat))
                            .font(.footnote)
                            .foregroundStyle(OverloadTheme.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(OverloadTheme.surface, in: RoundedRectangle(cornerRadius: 14))

                    if let feedback {
                        Text(feedback)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(OverloadTheme.healthy)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    // Strength set quick-logger with muscle-group split rotation & equipment variety padlocks
                    if stat == .strength && !isResting {
                        VStack(alignment: .leading, spacing: 10) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Suggested Split: \(splitSuggestion.recommended.displayName)")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(OverloadTheme.strength)
                                Text(splitSuggestion.reason)
                                    .font(.caption)
                                    .foregroundStyle(OverloadTheme.textMuted)
                            }

                            HStack(spacing: 8) {
                                ForEach(MuscleSplit.allCases) { split in
                                    let isSelected = activeSplit == split
                                    let resting48h = splitSuggestion.isResting(split)
                                    Button {
                                        selectedSplit = split
                                    } label: {
                                        Text(split.displayName)
                                            .font(.caption.weight(.bold))
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 7)
                                            .background(
                                                isSelected ? OverloadTheme.strength : OverloadTheme.surface,
                                                in: RoundedRectangle(cornerRadius: 9)
                                            )
                                            .foregroundStyle(
                                                isSelected ? Color.black : (resting48h ? OverloadTheme.textMuted : OverloadTheme.textPrimary)
                                            )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }

                            Text("\(activeSplit.displayName) · \(activeSplit.muscleGroupsSubtitle)")
                                .font(.caption)
                                .foregroundStyle(OverloadTheme.textSecondary)

                            let locked = window?.lockedExercises ?? []
                            ForEach(activeSplit.exercises) { exercise in
                                let isLocked = locked.contains(exercise)
                                Button {
                                    let rec = StrengthSetRecord(
                                        exercise: exercise,
                                        sets: 3,
                                        reps: exercise.defaultReps,
                                        weightKg: exercise.defaultLoadKg
                                    )
                                    let outcome = store.logStrengthSet(rec)
                                    if case .logged(let delta, _, _, let lockedIn, _, _) = outcome {
                                        feedback = lockedIn
                                            ? "Session locked in! Rest and recover."
                                            : "\(exercise.displayName) +\(Int((delta * 100).rounded()))% — switch exercises."
                                    }
                                } label: {
                                    HStack {
                                        Image(systemName: isLocked ? "lock.fill" : exercise.symbolName)
                                            .foregroundStyle(isLocked ? OverloadTheme.textMuted : accent)
                                        Text(exercise.displayName)
                                            .font(.subheadline.weight(.medium))
                                            .foregroundStyle(isLocked ? OverloadTheme.textMuted : OverloadTheme.textPrimary)
                                        Spacer()
                                        Text(isLocked ? "Used" : "Log 3×\(exercise.defaultReps)")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(isLocked ? OverloadTheme.textMuted : accent)
                                    }
                                    .padding(10)
                                    .background(OverloadTheme.surface, in: RoundedRectangle(cornerRadius: 10))
                                    .opacity(isLocked ? 0.55 : 1.0)
                                }
                                .buttonStyle(.plain)
                                .disabled(isLocked)
                            }
                        }
                    } else if !isResting {
                        Button {
                            let sample: ActivityType = stat == .cardio ? .running : .meditation
                            let summary = store.logSimulatedWorkout(activity: sample, durationMinutes: stat == .focus ? 10 : 25)
                            feedback = summary.windowLockedIn
                                ? "Window locked in! Rest and recover."
                                : "+\(Int((summary.ringProgressDelta * 100).rounded()))% \(stat.displayName) logged."
                        } label: {
                            Text(stat == .focus ? "Log 10m Focus Session" : "Log Quick \(stat.displayName) Session")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(accent)
                        .foregroundStyle(Color.black)
                    } else if window?.proteinRecoveryApplied == false {
                        Button {
                            _ = store.applyRecoveryShortcut(for: stat)
                            feedback = "Recovery fuel logged — cooldown shortened."
                        } label: {
                            Label("Log Recovery Protein", systemImage: "bolt.heart.fill")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(accent)
                        .foregroundStyle(Color.black)
                    }
                }
                .padding(16)
            }
            .background(OverloadTheme.background)
            .navigationTitle(stat.displayName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func rulebookCopy(for stat: Stat) -> String {
        switch stat {
        case .strength:
            "Start a Strength session on Apple Watch with today's suggested split (Push, Pull, Legs, or Core — rotated with 48h rest) and log distinct exercises to fill the 33% slice past the white tick. Each station locks after use, and completed sessions save to Apple Health with split metadata."
        case .cardio:
            "Any run, walk, cycle, swim, row, HIIT, boxing/kickboxing, elliptical, or stair workout recorded in Apple's Workout app, third-party apps, or Overload auto-credits this ring — scaled by duration, active calories, and HR Zone 2+ time. Heavy bag work caps halfway through a window."
        case .focus:
            "Build Focus permanently through meditation, yoga, and skill sessions. Focus never decays and has no window."
        }
    }
}
