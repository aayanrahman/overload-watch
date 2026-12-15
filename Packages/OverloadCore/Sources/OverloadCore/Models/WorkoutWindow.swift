import Foundation

/// Lifecycle state of a timed Overload workout window.
public enum WindowState: String, Codable, Sendable, Equatable, Hashable {
    /// Window is open and waiting for the player to start filling circles.
    case open
    /// Player has logged progress on at least one circle; window is still active.
    case inProgress
    /// Player completed the window's circles and locked in the completion bonus.
    case completed
    /// Window expired before its circles were completed.
    case missed
    /// Previous window finished; player must wait until the next window opens.
    case cooldown

    public var isActiveForTraining: Bool {
        self == .open || self == .inProgress
    }

    public var displayBadge: String {
        switch self {
        case .open: "WINDOW OPEN"
        case .inProgress: "IN PROGRESS"
        case .completed: "WINDOW CLEAR"
        case .missed: "WINDOW MISSED"
        case .cooldown: "COOLDOWN"
        }
    }
}

/// A single ring (circle) to fill inside a workout window.
public struct WindowGoal: Codable, Sendable, Equatable, Hashable, Identifiable {
    public let id: String
    public let stat: Stat
    public let title: String
    public let targetPoints: Double
    public var currentPoints: Double
    public let overloadMultiplier: Double

    public init(
        id: String? = nil,
        stat: Stat,
        title: String? = nil,
        targetPoints: Double,
        currentPoints: Double = 0,
        overloadMultiplier: Double = 1.0
    ) {
        self.id = id ?? stat.rawValue
        self.stat = stat
        self.title = title ?? stat.displayName
        self.targetPoints = max(1.0, targetPoints)
        self.currentPoints = max(0, currentPoints)
        self.overloadMultiplier = overloadMultiplier
    }

    /// Clamped 0.0...1.0 fill ratio for ring rendering.
    public var progress: Double {
        min(max(currentPoints / targetPoints, 0), 1.0)
    }

    /// Unclamped fill ratio (values > 1.0 represent overfilling a ring).
    public var rawProgress: Double {
        max(currentPoints / targetPoints, 0)
    }

    public var isFilled: Bool {
        currentPoints + 1e-6 >= targetPoints
    }

    public var remainingPoints: Double {
        max(0, targetPoints - currentPoints)
    }
}

/// A timed workout window containing stat rings to fill before expiry, followed by a cooldown.
public struct WorkoutWindow: Codable, Sendable, Equatable, Hashable, Identifiable {
    public let id: UUID
    public let index: Int
    public let openedAt: Date
    public let expiresAt: Date
    public let cooldownEndsAt: Date
    public var completedAt: Date?
    public var state: WindowState
    public var goals: [WindowGoal]
    public var loggedWorkoutIDs: [UUID]

    public init(
        id: UUID = UUID(),
        index: Int,
        openedAt: Date,
        expiresAt: Date,
        cooldownEndsAt: Date,
        completedAt: Date? = nil,
        state: WindowState = .open,
        goals: [WindowGoal],
        loggedWorkoutIDs: [UUID] = []
    ) {
        self.id = id
        self.index = index
        self.openedAt = openedAt
        self.expiresAt = max(openedAt, expiresAt)
        self.cooldownEndsAt = max(self.expiresAt, cooldownEndsAt)
        self.completedAt = completedAt
        self.state = state
        self.goals = goals
        self.loggedWorkoutIDs = loggedWorkoutIDs
    }

    public var filledGoalsCount: Int {
        goals.filter(\.isFilled).count
    }

    public var allGoalsFilled: Bool {
        !goals.isEmpty && goals.allSatisfy(\.isFilled)
    }

    public var hasAnyProgress: Bool {
        goals.contains { $0.currentPoints > 0 }
    }

    /// Average clamped completion across all rings in this window (0.0...1.0).
    public var overallProgress: Double {
        guard !goals.isEmpty else { return 0 }
        return goals.map(\.progress).reduce(0, +) / Double(goals.count)
    }

    public func goal(for stat: Stat) -> WindowGoal? {
        goals.first { $0.stat == stat }
    }

    /// The relevant countdown deadline for the current window state:
    /// - While open/in-progress: when the window closes (`expiresAt`).
    /// - While completed/missed/cooldown: when the next window becomes available (`cooldownEndsAt`).
    public var countdownTarget: Date {
        switch state {
        case .open, .inProgress:
            expiresAt
        case .completed, .missed, .cooldown:
            cooldownEndsAt
        }
    }

    /// Seconds remaining until the current countdown target (clamped at 0).
    public func timeRemaining(at now: Date) -> TimeInterval {
        max(0, countdownTarget.timeIntervalSince(now))
    }

    /// True if the cooldown has elapsed and a fresh window is ready to open.
    public func isReadyForNextWindow(at now: Date) -> Bool {
        switch state {
        case .completed, .missed, .cooldown:
            now >= cooldownEndsAt
        case .open, .inProgress:
            false
        }
    }
}

/// Compact historical record of a finished (completed or missed) workout window.
public struct WindowHistoryEntry: Codable, Sendable, Equatable, Hashable, Identifiable {
    public let id: UUID
    public let index: Int
    public let openedAt: Date
    public let closedAt: Date
    public let finalState: WindowState
    public let filledRings: Int
    public let totalRings: Int
    public let overallProgress: Double

    public init(
        id: UUID,
        index: Int,
        openedAt: Date,
        closedAt: Date,
        finalState: WindowState,
        filledRings: Int,
        totalRings: Int,
        overallProgress: Double
    ) {
        self.id = id
        self.index = index
        self.openedAt = openedAt
        self.closedAt = closedAt
        self.finalState = finalState
        self.filledRings = filledRings
        self.totalRings = totalRings
        self.overallProgress = overallProgress
    }
}
