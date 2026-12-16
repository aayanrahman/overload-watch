import Foundation

public struct UpcomingWindowOpening: Sendable, Equatable {
    public let stat: Stat
    public let opensAt: Date

    public init(stat: Stat, opensAt: Date) {
        self.stat = stat
        self.opensAt = opensAt
    }
}

public enum WindowOpeningSchedule {
    /// Windows resting after a lock-in, with the moment each one reopens. Stats in the cooldown
    /// that has already ended are excluded because the next refresh opens them.
    public static func upcomingOpenings(in state: PlayerState, after now: Date) -> [UpcomingWindowOpening] {
        state.windows.values
            .filter { $0.state.showsLockedWhiteRing && $0.cooldownEndsAt > now }
            .map { UpcomingWindowOpening(stat: $0.stat, opensAt: $0.cooldownEndsAt) }
            .sorted { $0.opensAt < $1.opensAt }
    }
}
