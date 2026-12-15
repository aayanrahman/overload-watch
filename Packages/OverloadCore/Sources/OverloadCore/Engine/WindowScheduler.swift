import Foundation

/// Outcome of advancing the window state machine to a given timestamp.
public struct WindowTransitionEvent: Sendable, Equatable {
    public let missedWindow: WindowHistoryEntry?
    public let openedNewWindow: WorkoutWindow?
    public let enteredCooldown: Bool

    public init(
        missedWindow: WindowHistoryEntry? = nil,
        openedNewWindow: WorkoutWindow? = nil,
        enteredCooldown: Bool = false
    ) {
        self.missedWindow = missedWindow
        self.openedNewWindow = openedNewWindow
        self.enteredCooldown = enteredCooldown
    }
}

/// Manages the WorkoutWindow lifecycle:
/// `open` -> `inProgress` -> (`completed` | `missed`) -> `cooldown` -> next `open`.
public enum WindowScheduler {
    /// Creates a brand-new `.open` workout window with progressive overload targets for each ring.
    public static func openNewWindow(
        index: Int,
        at now: Date,
        stats: [Stat: StatProgress],
        config: OverloadConfig
    ) -> WorkoutWindow {
        let schedule = config.windowSchedule
        let expiresAt = now.addingTimeInterval(schedule.windowDurationSeconds)
        let defaultCooldownEnd = expiresAt.addingTimeInterval(schedule.cooldownAfterMissSeconds)

        let goals: [WindowGoal] = schedule.goalTemplates.map { template in
            let statProg = stats[template.stat] ?? StatProgress(stat: template.stat)
            let computed = ProgressiveOverloadEngine.ringTarget(
                baseTargetPoints: template.baseTargetPoints,
                statProgress: statProg,
                config: config.progressiveOverload
            )
            return WindowGoal(
                id: template.id,
                stat: template.stat,
                title: template.title,
                targetPoints: computed.targetPoints,
                currentPoints: 0,
                overloadMultiplier: computed.effectiveMultiplier
            )
        }

        return WorkoutWindow(
            index: max(1, index),
            openedAt: now,
            expiresAt: expiresAt,
            cooldownEndsAt: defaultCooldownEnd,
            completedAt: nil,
            state: .open,
            goals: goals,
            loggedWorkoutIDs: []
        )
    }

    /// Evaluates the current window at `now`, handling expiry (-> `.missed`) and cooldown expiry (-> next `.open`).
    public static func advanceState(
        state: inout PlayerState,
        at now: Date,
        config: OverloadConfig
    ) -> WindowTransitionEvent {
        let schedule = config.windowSchedule

        guard var window = state.currentWindow else {
            let nextIndex = (state.windowHistory.last?.index ?? 0) + 1
            let fresh = openNewWindow(index: nextIndex, at: now, stats: state.stats, config: config)
            state.currentWindow = fresh
            return WindowTransitionEvent(openedNewWindow: fresh)
        }

        switch window.state {
        case .open, .inProgress:
            if now >= window.expiresAt {
                // Window expired without being completed -> missed!
                let missedCooldownEnd = window.expiresAt.addingTimeInterval(schedule.cooldownAfterMissSeconds)
                window.state = .missed
                window.completedAt = window.expiresAt

                let historyEntry = WindowHistoryEntry(
                    id: window.id,
                    index: window.index,
                    openedAt: window.openedAt,
                    closedAt: window.expiresAt,
                    finalState: .missed,
                    filledRings: window.filledGoalsCount,
                    totalRings: window.goals.count,
                    overallProgress: window.overallProgress
                )
                state.windowHistory.append(historyEntry)
                state.streak.currentWindowStreak = 0

                ProgressiveOverloadEngine.applyMissedWindowEaseOff(
                    window: window,
                    stats: &state.stats,
                    config: config.progressiveOverload
                )

                // If even the missed cooldown has already elapsed, open the next window right away.
                if now >= missedCooldownEnd {
                    let next = openNewWindow(
                        index: window.index + 1,
                        at: now,
                        stats: state.stats,
                        config: config
                    )
                    state.currentWindow = next
                    return WindowTransitionEvent(missedWindow: historyEntry, openedNewWindow: next)
                } else {
                    window = WorkoutWindow(
                        id: window.id,
                        index: window.index,
                        openedAt: window.openedAt,
                        expiresAt: window.expiresAt,
                        cooldownEndsAt: missedCooldownEnd,
                        completedAt: window.expiresAt,
                        state: .missed,
                        goals: window.goals,
                        loggedWorkoutIDs: window.loggedWorkoutIDs
                    )
                    state.currentWindow = window
                    return WindowTransitionEvent(missedWindow: historyEntry)
                }
            }
            return WindowTransitionEvent()

        case .completed, .missed, .cooldown:
            if now >= window.cooldownEndsAt {
                let next = openNewWindow(
                    index: window.index + 1,
                    at: now,
                    stats: state.stats,
                    config: config
                )
                state.currentWindow = next
                return WindowTransitionEvent(openedNewWindow: next)
            }
            return WindowTransitionEvent()
        }
    }

    /// Transitions a `.completed` or `.missed` window into `.cooldown` so the UI displays the
    /// waiting countdown until `cooldownEndsAt` (e.g. after dismissing the summary / missed banner).
    @discardableResult
    public static func enterCooldown(state: inout PlayerState, at now: Date, config: OverloadConfig) -> Bool {
        guard var window = state.currentWindow else { return false }
        guard window.state == .completed || window.state == .missed else { return false }

        if now >= window.cooldownEndsAt {
            let next = openNewWindow(
                index: window.index + 1,
                at: now,
                stats: state.stats,
                config: config
            )
            state.currentWindow = next
            return false
        }

        window.state = .cooldown
        state.currentWindow = window
        return true
    }

    /// Marks the active window completed, schedules its cooldown, updates streaks & progressive overload.
    /// Returns the recorded `WindowHistoryEntry`, or `nil` if the window was not active.
    public static func markWindowCompleted(
        state: inout PlayerState,
        at now: Date,
        config: OverloadConfig
    ) -> WindowHistoryEntry? {
        guard let window = state.currentWindow, window.state.isActiveForTraining else {
            return nil
        }

        let cooldownEnd = now.addingTimeInterval(config.windowSchedule.cooldownAfterCompletionSeconds)
        let completedWindow = WorkoutWindow(
            id: window.id,
            index: window.index,
            openedAt: window.openedAt,
            expiresAt: window.expiresAt,
            cooldownEndsAt: cooldownEnd,
            completedAt: now,
            state: .completed,
            goals: window.goals,
            loggedWorkoutIDs: window.loggedWorkoutIDs
        )
        state.currentWindow = completedWindow
        state.totalWindowsCompleted += 1

        // Update window streak
        state.streak.currentWindowStreak += 1
        state.streak.longestWindowStreak = max(
            state.streak.longestWindowStreak,
            state.streak.currentWindowStreak
        )
        state.streak.lastCompletedWindowAt = now

        // Ramp progressive overload for filled rings
        ProgressiveOverloadEngine.applyWindowCompletionOverload(
            window: completedWindow,
            stats: &state.stats,
            config: config.progressiveOverload
        )

        let entry = WindowHistoryEntry(
            id: completedWindow.id,
            index: completedWindow.index,
            openedAt: completedWindow.openedAt,
            closedAt: now,
            finalState: .completed,
            filledRings: completedWindow.filledGoalsCount,
            totalRings: completedWindow.goals.count,
            overallProgress: completedWindow.overallProgress
        )
        state.windowHistory.append(entry)
        return entry
    }
}
