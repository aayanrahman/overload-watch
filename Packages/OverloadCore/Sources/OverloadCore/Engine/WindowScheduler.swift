import Foundation

/// Outcome of advancing all independent stat workout windows to a given timestamp.
public struct WindowRefreshReport: Sendable, Equatable {
    public let missedWindows: [WindowHistoryEntry]
    public let decayOutcomes: [StatDecayOutcome]
    public let openedWindows: [WorkoutWindow]
    public let closingSoonStats: [Stat]
    public let abandonedUnbankedStats: [Stat]

    public var lostLevelStats: [Stat] {
        decayOutcomes.filter(\.didLoseLevel).map(\.stat)
    }

    public var didAnyChange: Bool {
        !missedWindows.isEmpty || !decayOutcomes.isEmpty || !openedWindows.isEmpty
    }
}

/// Manages independent per-stat `WorkoutWindow` lifecycles for Strength and Cardio.
/// Focus never has a window or cooldown.
public enum WindowScheduler {
    /// Opens a fresh `.open` workout window for `stat` (`.strength` or `.cardio`).
    public static func openNewWindow(
        for stat: Stat,
        index: Int,
        at now: Date,
        statProgress: StatProgress,
        config: OverloadConfig
    ) -> WorkoutWindow {
        let schedule = config.windowSchedule
        let expiresAt = now.addingTimeInterval(schedule.windowDurationSeconds)
        let defaultCooldownEnd = expiresAt.addingTimeInterval(schedule.cooldownAfterCompletionSeconds)

        return WorkoutWindow(
            stat: stat,
            index: max(1, index),
            openedAt: now,
            expiresAt: expiresAt,
            cooldownStartedAt: nil,
            cooldownEndsAt: defaultCooldownEnd,
            completedAt: nil,
            state: .open,
            lockedStartProgress: statProgress.lockedLevelProgress,
            windowCap: schedule.windowProgressCap,
            sessionProgress: 0,
            lockedExercises: [],
            activityProgress: [:],
            cappedActivities: [],
            proteinRecoveryApplied: false,
            loggedWorkoutIDs: []
        )
    }

    /// Evaluates every windowed stat independently at `now`:
    /// - Respects Rest / Injury Freeze (`state.isFrozen(at: now)`).
    /// - Expires uncompleted windows -> clears unbanked progress, marks `.missed`, applies decay (may drop a level).
    /// - Reopens fresh `.open` windows once cooldown finishes.
    /// - Reports stats currently inside the closing-soon warning threshold.
    public static func advanceAllWindows(
        state: inout PlayerState,
        at now: Date,
        config: OverloadConfig
    ) -> WindowRefreshReport {
        var missedWindows: [WindowHistoryEntry] = []
        var decayOutcomes: [StatDecayOutcome] = []
        var openedWindows: [WorkoutWindow] = []
        var closingSoonStats: [Stat] = []
        var abandonedStats: [Stat] = []

        let frozen = state.isFrozen(at: now)
        let schedule = config.windowSchedule

        for stat in Stat.windowedStats {
            var statProg = state.progress(for: stat)

            guard var window = state.windows[stat] else {
                let nextIdx = (state.windowHistory.filter { $0.stat == stat }.last?.index ?? 0) + 1
                let fresh = openNewWindow(for: stat, index: nextIdx, at: now, statProgress: statProg, config: config)
                state.windows[stat] = fresh
                openedWindows.append(fresh)
                continue
            }

            switch window.state {
            case .open, .inProgress:
                if frozen {
                    continue
                }

                if now >= window.expiresAt {
                    let hadUnbanked = window.sessionProgress > 1e-4
                    if hadUnbanked {
                        abandonedStats.append(stat)
                    }

                    // Level 1 at 0% with no partial session simply rolls over cleanly without decay.
                    if statProg.isUnstartedBaseline && !hadUnbanked {
                        let fresh = openNewWindow(
                            for: stat,
                            index: window.index + 1,
                            at: now,
                            statProgress: statProg,
                            config: config
                        )
                        state.windows[stat] = fresh
                        openedWindows.append(fresh)
                        continue
                    }

                    // Window missed: clear unbanked session progress, break streak, evaluate decay
                    statProg.consecutiveMissedWindows += 1
                    statProg.consecutiveCompletedWindows = 0
                    state.streak.currentWindowStreak = 0

                    let decayOutcome = ProgressiveOverloadEngine.applyMissedWindowDecay(
                        to: &statProg,
                        config: config
                    )
                    if let decayOutcome {
                        decayOutcomes.append(decayOutcome)
                    }
                    state.stats[stat] = statProg

                    let historyEntry = WindowHistoryEntry(
                        id: window.id,
                        stat: stat,
                        index: window.index,
                        openedAt: window.openedAt,
                        closedAt: window.expiresAt,
                        finalState: .missed,
                        sliceCompletion: window.sliceCompletionFraction,
                        lostLevel: decayOutcome?.didLoseLevel ?? false
                    )
                    state.windowHistory.append(historyEntry)
                    missedWindows.append(historyEntry)

                    // Mark missed briefly, or immediately open next window if far past expiry
                    window.sessionProgress = 0
                    window.state = .missed
                    window.completedAt = window.expiresAt
                    window.cooldownStartedAt = window.expiresAt
                    window.cooldownEndsAt = window.expiresAt.addingTimeInterval(
                        min(schedule.cooldownAfterCompletionSeconds, 3600)
                    )
                    state.windows[stat] = window
                } else if window.isClosingSoon(at: now, warningThreshold: schedule.closingWarningSeconds),
                          !statProg.isUnstartedBaseline || window.sessionProgress > 1e-4,
                          !state.closingWarnedWindowIDs.contains(window.id)
                {
                    state.closingWarnedWindowIDs.insert(window.id)
                    closingSoonStats.append(stat)
                }

            case .completed, .cooldown, .missed:
                if now >= window.cooldownEndsAt {
                    let fresh = openNewWindow(
                        for: stat,
                        index: window.index + 1,
                        at: now,
                        statProgress: statProg,
                        config: config
                    )
                    state.windows[stat] = fresh
                    openedWindows.append(fresh)
                }
            }
        }

        let activeWindowIDs = Set(state.windows.values.filter { $0.state.isActiveForTraining }.map(\.id))
        state.closingWarnedWindowIDs.formIntersection(activeWindowIDs)

        return WindowRefreshReport(
            missedWindows: missedWindows,
            decayOutcomes: decayOutcomes,
            openedWindows: openedWindows,
            closingSoonStats: closingSoonStats,
            abandonedUnbankedStats: abandonedStats
        )
    }

    /// Locks in a stat's completed window when the user crosses the white target tick:
    /// banks the session slice into `StatProgress`, turns the ring white (`.completed`), and starts cooldown.
    public static func lockInWindow(
        for stat: Stat,
        state: inout PlayerState,
        at now: Date,
        config: OverloadConfig
    ) -> (history: WindowHistoryEntry, leveledUp: ClosedRange<Int>?)? {
        guard stat.hasWorkoutWindow,
              let window = state.windows[stat],
              window.state.isActiveForTraining
        else { return nil }

        var statProg = state.progress(for: stat)
        let bankedDelta = max(window.sessionProgress, window.targetTickProgress - window.lockedStartProgress)
        let leveledUp = LevelCurve.advanceStatProgress(&statProg, by: bankedDelta)
        statProg.consecutiveCompletedWindows += 1
        statProg.consecutiveMissedWindows = 0
        statProg.lastTrainedAt = now
        state.stats[stat] = statProg

        let cooldownEnd = now.addingTimeInterval(config.windowSchedule.cooldownAfterCompletionSeconds)
        let completedWindow = WorkoutWindow(
            id: window.id,
            stat: stat,
            index: window.index,
            openedAt: window.openedAt,
            expiresAt: window.expiresAt,
            cooldownStartedAt: now,
            cooldownEndsAt: cooldownEnd,
            completedAt: now,
            state: .completed,
            lockedStartProgress: window.lockedStartProgress,
            windowCap: window.windowCap,
            sessionProgress: window.windowCap,
            lockedExercises: window.lockedExercises,
            activityProgress: window.activityProgress,
            cappedActivities: window.cappedActivities,
            proteinRecoveryApplied: false,
            loggedWorkoutIDs: window.loggedWorkoutIDs
        )
        state.windows[stat] = completedWindow
        state.totalWindowsCompleted += 1

        state.streak.currentWindowStreak += 1
        state.streak.longestWindowStreak = max(
            state.streak.longestWindowStreak,
            state.streak.currentWindowStreak
        )
        state.streak.lastCompletedWindowAt = now

        let historyEntry = WindowHistoryEntry(
            id: completedWindow.id,
            stat: stat,
            index: completedWindow.index,
            openedAt: completedWindow.openedAt,
            closedAt: now,
            finalState: .completed,
            sliceCompletion: 1.0,
            lostLevel: false
        )
        state.windowHistory.append(historyEntry)
        return (historyEntry, leveledUp)
    }

    /// Transitions a `.completed` window into `.cooldown` (or `.missed` into a fresh `.open` window).
    @discardableResult
    public static func acknowledgeTransition(
        for stat: Stat,
        state: inout PlayerState,
        at now: Date,
        config: OverloadConfig
    ) -> Bool {
        guard var window = state.windows[stat] else { return false }

        switch window.state {
        case .completed:
            if now >= window.cooldownEndsAt {
                let fresh = openNewWindow(
                    for: stat,
                    index: window.index + 1,
                    at: now,
                    statProgress: state.progress(for: stat),
                    config: config
                )
                state.windows[stat] = fresh
                return false
            }
            window.state = .cooldown
            state.windows[stat] = window
            return true

        case .missed:
            let fresh = openNewWindow(
                for: stat,
                index: window.index + 1,
                at: now,
                statProgress: state.progress(for: stat),
                config: config
            )
            state.windows[stat] = fresh
            return true

        default:
            return false
        }
    }

    /// Applies the optional protein / recovery shortcut to shorten a resting window's cooldown
    /// by `proteinRecoveryReductionFraction` (respecting `minimumCooldownFloorSeconds`).
    public static func applyRecoveryShortcut(
        for stat: Stat,
        state: inout PlayerState,
        at now: Date,
        config: OverloadConfig
    ) -> TimeInterval? {
        guard var window = state.windows[stat],
              window.state.showsLockedWhiteRing,
              !window.proteinRecoveryApplied
        else { return nil }

        let schedule = config.windowSchedule
        let started = window.cooldownStartedAt ?? window.completedAt ?? now
        let currentTotal = max(0, window.cooldownEndsAt.timeIntervalSince(started))
        let reducedTotal = max(
            schedule.minimumCooldownFloorSeconds,
            currentTotal * (1.0 - schedule.proteinRecoveryReductionFraction)
        )
        let newEnd = started.addingTimeInterval(reducedTotal)
        let reduction = max(0, window.cooldownEndsAt.timeIntervalSince(newEnd))

        window.cooldownEndsAt = newEnd
        window.proteinRecoveryApplied = true
        window.state = .cooldown
        state.windows[stat] = window

        // If the shortened cooldown has already elapsed, open the next window immediately
        if now >= newEnd {
            state.windows[stat] = openNewWindow(
                for: stat,
                index: window.index + 1,
                at: now,
                statProgress: state.progress(for: stat),
                config: config
            )
        }
        return reduction
    }
}
