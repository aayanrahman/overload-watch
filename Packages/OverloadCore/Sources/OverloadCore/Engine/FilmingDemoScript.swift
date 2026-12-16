import Foundation

/// One cue in the on-device filming demo. Cues run against an in-memory sandbox, never persisted stats or HealthKit.
public enum FilmingDemoAction: Sendable, Equatable {
    /// Opens any Strength or Cardio window that is due (a fresh window, or a cooldown that has finished).
    case openWindows
    /// Logs three sets of one Strength exercise, which credits one window slice.
    case strengthSet(StrengthExercise)
    /// Credits a completed workout, as if it came from a Watch session.
    case workout(ActivityType, durationMinutes: Double, activeCalories: Double, averageHeartRate: Double)
    /// Runs a periodic window refresh, which can fire the closing warning or expire a window on cue.
    case refreshWindows
}

/// Which filmable scene to run. The full scene locks in three Strength windows and a Cardio lock.
/// The missed-window scene shows the closing warning and a partial-progress reset on expiry.
public enum FilmingDemoSceneKind: Sendable, Equatable {
    case fullPlay
    case missedWindow
}

public struct FilmingDemoStep: Sendable, Equatable {
    /// Seconds after the scene starts.
    public let offset: TimeInterval
    public let action: FilmingDemoAction

    public init(offset: TimeInterval, action: FilmingDemoAction) {
        self.offset = offset
        self.action = action
    }
}

/// Deterministic, retake-safe timeline for the filming demo: three Strength locks (one level up),
/// a Cardio lock in two segments, and a Focus gain, with windows lasting about a minute and 10s cooldowns.
public enum FilmingDemoScript {
    public static let windowDurationSeconds: TimeInterval = 75
    public static let cooldownSeconds: TimeInterval = 10
    /// Idle time after the last cue so the finished rings stay on screen for the close-up.
    public static let holdSeconds: TimeInterval = 12

    /// Missed-window scene: one partial Strength set, the closing warning at 60s (15s before the 75s expiry),
    /// then the expiry at 76s that resets the partial progress and counts a missed window.
    public static let missedWindowSteps: [FilmingDemoStep] = [
        FilmingDemoStep(offset: 0, action: .openWindows),
        FilmingDemoStep(offset: 3, action: .strengthSet(.benchPress)),
        FilmingDemoStep(offset: 61, action: .refreshWindows),
        FilmingDemoStep(offset: 76, action: .refreshWindows),
    ]

    public static func timeline(for scene: FilmingDemoSceneKind) -> [FilmingDemoStep] {
        switch scene {
        case .fullPlay: steps
        case .missedWindow: missedWindowSteps
        }
    }

    public static func totalDuration(for scene: FilmingDemoSceneKind) -> TimeInterval {
        (timeline(for: scene).map(\.offset).max() ?? 0) + holdSeconds
    }

    /// Each Strength `openWindows` cue lands 0.5s after the previous lock's cooldown ends.
    public static let steps: [FilmingDemoStep] = [
        FilmingDemoStep(offset: 0, action: .openWindows),
        FilmingDemoStep(offset: 3, action: .strengthSet(.benchPress)),
        FilmingDemoStep(offset: 7, action: .strengthSet(.latPulldown)),
        FilmingDemoStep(offset: 11, action: .strengthSet(.squat)),
        FilmingDemoStep(offset: 15, action: .workout(.running, durationMinutes: 12, activeCalories: 110, averageHeartRate: 146)),
        FilmingDemoStep(offset: 21.5, action: .openWindows),
        FilmingDemoStep(offset: 24, action: .strengthSet(.shoulderPress)),
        FilmingDemoStep(offset: 28, action: .strengthSet(.dumbbellRow)),
        FilmingDemoStep(offset: 32, action: .strengthSet(.legPress)),
        FilmingDemoStep(offset: 36, action: .workout(.running, durationMinutes: 25, activeCalories: 300, averageHeartRate: 160)),
        FilmingDemoStep(offset: 42.5, action: .openWindows),
        FilmingDemoStep(offset: 46, action: .strengthSet(.dip)),
        FilmingDemoStep(offset: 50, action: .strengthSet(.pullUp)),
        FilmingDemoStep(offset: 54, action: .strengthSet(.hipThrust)),
        FilmingDemoStep(offset: 58, action: .workout(.meditation, durationMinutes: 10, activeCalories: 14, averageHeartRate: 68)),
    ]

    public static var duration: TimeInterval {
        (steps.map(\.offset).max() ?? 0) + holdSeconds
    }

    /// The live config with demo window timing: 75s windows, 10s cooldowns, and a 15s closing warning.
    public static func config(base: OverloadConfig = .default) -> OverloadConfig {
        base.replacingWindowSchedule(
            WindowScheduleConfig(
                filmingDemoTimingFrom: base.windowSchedule,
                windowDurationSeconds: windowDurationSeconds,
                cooldownSeconds: cooldownSeconds,
                closingWarningSeconds: 15
            )
        )
    }

    /// Starts a scene with no windows so the first `openWindows` cue opens them on cue (sound and haptic).
    public static func freshState(at date: Date, config: OverloadConfig) -> PlayerState {
        var state = PlayerState.fresh(config: config, at: date)
        state.windows = [:]
        return state
    }

    public static func strengthRecord(for exercise: StrengthExercise, at date: Date) -> StrengthSetRecord {
        StrengthSetRecord(
            exercise: exercise,
            sets: 3,
            reps: exercise.defaultReps,
            weightKg: exercise.defaultLoadKg,
            loggedAt: date
        )
    }

    public static func workoutRecord(
        activity: ActivityType,
        durationMinutes: Double,
        activeCalories: Double,
        averageHeartRate: Double,
        endingAt date: Date
    ) -> WorkoutRecord {
        WorkoutRecord(
            activity: activity,
            startedAt: date.addingTimeInterval(-durationMinutes * 60),
            endedAt: date,
            activeCalories: activeCalories,
            averageHeartRate: averageHeartRate
        )
    }
}
