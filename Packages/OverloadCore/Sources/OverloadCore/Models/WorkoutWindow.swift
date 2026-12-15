import Foundation

/// Lifecycle state of an independent per-stat WorkoutWindow (Strength or Cardio).
public enum WindowState: String, Codable, Sendable, Equatable, Hashable {
    /// Window is open with 0% logged in this session.
    case open
    /// Partial unbanked session progress exists; user must cross the white tick to lock in gains.
    case inProgress
    /// User crossed the white tick; gains locked in and ring turned crisp white (#F2F4F8).
    case completed
    /// Window expired before crossing the white tick; unbanked progress lost and decay evaluated.
    case missed
    /// Resting after completing a window until the next window opens (~1 day, configurable).
    case cooldown

    public var isActiveForTraining: Bool {
        self == .open || self == .inProgress
    }

    /// True when the earned ring arc should render in crisp resting white (#F2F4F8).
    public var showsLockedWhiteRing: Bool {
        self == .completed || self == .cooldown
    }

    public var displayBadge: String {
        switch self {
        case .open: "Workout window"
        case .inProgress: "In progress"
        case .completed: "Session complete"
        case .missed: "Window missed"
        case .cooldown: "Rest & recover"
        }
    }
}

/// Independent timed workout window for Strength or Cardio.
/// Each window offers up to `windowCap` (~33.34%, a 120° slice) of a level ending at a crisp white tick.
public struct WorkoutWindow: Codable, Sendable, Equatable, Hashable, Identifiable {
    public let id: UUID
    public let stat: Stat
    public let index: Int
    public let openedAt: Date
    public let expiresAt: Date
    public var cooldownStartedAt: Date?
    public var cooldownEndsAt: Date
    public var completedAt: Date?
    public var state: WindowState

    /// Banked progress (0.0..<1.0) when this window opened — defines where the translucent target band starts.
    public let lockedStartProgress: Double
    /// Maximum level fraction earnable in this window (default 1/3 ≈ 0.3334, i.e. 120° slice).
    public let windowCap: Double
    /// Unbanked progress earned so far inside this window (0.0...windowCap).
    public var sessionProgress: Double

    /// Strength exercises already used in this window (padlocked to enforce movement variety).
    public var lockedExercises: Set<StrengthExercise>
    /// Progress accumulated per activity in this window (used for caps like Heavy Bag).
    public var activityProgress: [ActivityType: Double]
    /// Activities that have reached their per-window cap (e.g., Heavy Bag).
    public var cappedActivities: Set<ActivityType>
    /// Whether the optional protein / recovery cooldown shortcut has already been applied.
    public var proteinRecoveryApplied: Bool
    /// Workout IDs logged during this window.
    public var loggedWorkoutIDs: [UUID]

    public init(
        id: UUID = UUID(),
        stat: Stat,
        index: Int,
        openedAt: Date,
        expiresAt: Date,
        cooldownStartedAt: Date? = nil,
        cooldownEndsAt: Date,
        completedAt: Date? = nil,
        state: WindowState = .open,
        lockedStartProgress: Double = 0,
        windowCap: Double = 1.0 / 3.0,
        sessionProgress: Double = 0,
        lockedExercises: Set<StrengthExercise> = [],
        activityProgress: [ActivityType: Double] = [:],
        cappedActivities: Set<ActivityType> = [],
        proteinRecoveryApplied: Bool = false,
        loggedWorkoutIDs: [UUID] = []
    ) {
        self.id = id
        self.stat = stat
        self.index = max(1, index)
        self.openedAt = openedAt
        self.expiresAt = max(openedAt, expiresAt)
        self.cooldownStartedAt = cooldownStartedAt
        self.cooldownEndsAt = max(openedAt, cooldownEndsAt)
        self.completedAt = completedAt
        self.state = state
        self.lockedStartProgress = min(max(lockedStartProgress, 0), 1.0)
        self.windowCap = min(max(windowCap, 0.05), 1.0)
        self.sessionProgress = min(max(sessionProgress, 0), self.windowCap)
        self.lockedExercises = lockedExercises
        self.activityProgress = activityProgress
        self.cappedActivities = cappedActivities
        self.proteinRecoveryApplied = proteinRecoveryApplied
        self.loggedWorkoutIDs = loggedWorkoutIDs
    }

    /// Exact ring position (0.0...1.0) where the crisp white daily goal tick mark sits.
    public var targetTickProgress: Double {
        min(1.0, lockedStartProgress + windowCap)
    }

    /// Total ring progress including banked + unbanked session progress while active.
    public var displayedRingProgress: Double {
        switch state {
        case .open, .inProgress:
            min(1.0, lockedStartProgress + sessionProgress)
        case .completed, .cooldown:
            // After lock-in, PlayerState.stats[stat].lockedLevelProgress holds the canonical arc.
            min(1.0, lockedStartProgress + windowCap)
        case .missed:
            lockedStartProgress
        }
    }

    /// Fraction of today's 33.3% window slice completed (0.0...1.0).
    public var sliceCompletionFraction: Double {
        let needed = max(0.0001, targetTickProgress - lockedStartProgress)
        return min(max(sessionProgress / needed, 0), 1.0)
    }

    /// True once session progress reaches/crosses the white tick threshold.
    public var hasCrossedTargetTick: Bool {
        let needed = max(0.0001, targetTickProgress - lockedStartProgress)
        return sessionProgress + 1e-4 >= needed
    }

    /// Remaining level progress needed to cross the white tick and lock in gains.
    public var remainingToLockIn: Double {
        let needed = max(0, targetTickProgress - lockedStartProgress)
        return max(0, needed - sessionProgress)
    }

    /// Fraction (1.0 -> 0.0) of the open window time left — drives the draining capsule bar.
    public func openTimeFractionRemaining(at now: Date) -> Double {
        let total = max(1, expiresAt.timeIntervalSince(openedAt))
        let remaining = max(0, expiresAt.timeIntervalSince(now))
        return min(max(remaining / total, 0), 1.0)
    }

    /// Seconds remaining until the active window closes or cooldown ends.
    public func timeRemaining(at now: Date) -> TimeInterval {
        switch state {
        case .open, .inProgress:
            max(0, expiresAt.timeIntervalSince(now))
        case .completed, .missed, .cooldown:
            max(0, cooldownEndsAt.timeIntervalSince(now))
        }
    }

    /// True when an open/in-progress window is inside its closing warning threshold.
    public func isClosingSoon(at now: Date, warningThreshold: TimeInterval) -> Bool {
        guard state.isActiveForTraining else { return false }
        let rem = expiresAt.timeIntervalSince(now)
        return rem > 0 && rem <= warningThreshold
    }
}

/// Compact historical record of a finished (completed or missed) workout window.
public struct WindowHistoryEntry: Codable, Sendable, Equatable, Hashable, Identifiable {
    public let id: UUID
    public let stat: Stat
    public let index: Int
    public let openedAt: Date
    public let closedAt: Date
    public let finalState: WindowState
    public let sliceCompletion: Double
    public let lostLevel: Bool

    public init(
        id: UUID,
        stat: Stat,
        index: Int,
        openedAt: Date,
        closedAt: Date,
        finalState: WindowState,
        sliceCompletion: Double,
        lostLevel: Bool = false
    ) {
        self.id = id
        self.stat = stat
        self.index = index
        self.openedAt = openedAt
        self.closedAt = closedAt
        self.finalState = finalState
        self.sliceCompletion = min(max(sliceCompletion, 0), 1.0)
        self.lostLevel = lostLevel
    }
}
