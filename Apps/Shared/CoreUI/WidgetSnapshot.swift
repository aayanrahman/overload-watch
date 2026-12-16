import Foundation
import OverloadCore

/// Compact Codable snapshot shared between the Watch app and WidgetKit complications via App Group UserDefaults.
public struct WidgetSnapshot: Codable, Sendable, Equatable {
    public struct StatSnapshot: Codable, Sendable, Equatable, Identifiable {
        public var id: String { stat.rawValue }
        public let stat: Stat
        public let level: Int
        public let maxLevel: Int
        public let lockedLevelProgress: Double
        public let windowState: WindowState?
        public let lockedStartProgress: Double
        public let targetTickProgress: Double
        public let sessionProgress: Double
        public let windowOpenedAt: Date?
        public let windowExpiresAt: Date?
        public let cooldownEndsAt: Date?
        public let showCountdownBar: Bool

        public init(
            stat: Stat,
            level: Int,
            maxLevel: Int,
            lockedLevelProgress: Double,
            windowState: WindowState?,
            lockedStartProgress: Double,
            targetTickProgress: Double,
            sessionProgress: Double,
            windowOpenedAt: Date?,
            windowExpiresAt: Date?,
            cooldownEndsAt: Date?,
            showCountdownBar: Bool
        ) {
            self.stat = stat
            self.level = level
            self.maxLevel = maxLevel
            self.lockedLevelProgress = lockedLevelProgress
            self.windowState = windowState
            self.lockedStartProgress = lockedStartProgress
            self.targetTickProgress = targetTickProgress
            self.sessionProgress = sessionProgress
            self.windowOpenedAt = windowOpenedAt
            self.windowExpiresAt = windowExpiresAt
            self.cooldownEndsAt = cooldownEndsAt
            self.showCountdownBar = showCountdownBar
        }

        public func effectiveState(at date: Date) -> WindowState? {
            guard stat.hasWorkoutWindow, let windowState else { return nil }
            switch windowState {
            case .open, .inProgress:
                if let expires = windowExpiresAt, date >= expires { return .missed }
                return windowState
            case .completed, .cooldown, .missed:
                if let end = cooldownEndsAt, date >= end { return .open }
                return windowState
            }
        }

        public func earnedProgress(at date: Date) -> Double {
            guard let effective = effectiveState(at: date) else {
                return lockedLevelProgress
            }
            if effective.showsLockedWhiteRing {
                return lockedLevelProgress > 0.001 ? lockedLevelProgress : 1.0
            }
            if effective.isActiveForTraining {
                return min(1.0, lockedStartProgress + sessionProgress)
            }
            return lockedLevelProgress
        }

        public func openTimeFraction(at date: Date) -> Double {
            guard let opened = windowOpenedAt, let expires = windowExpiresAt else { return 0 }
            let total = max(1, expires.timeIntervalSince(opened))
            let remaining = max(0, expires.timeIntervalSince(date))
            return min(max(remaining / total, 0), 1.0)
        }
    }

    public let playerLevel: Int
    public let rankTitle: String
    public let readiness: ReadinessStatus
    public let currentWindowStreak: Int
    public let stats: [StatSnapshot]
    public let updatedAt: Date

    public init(
        playerLevel: Int,
        rankTitle: String,
        readiness: ReadinessStatus,
        currentWindowStreak: Int,
        stats: [StatSnapshot],
        updatedAt: Date = .now
    ) {
        self.playerLevel = playerLevel
        self.rankTitle = rankTitle
        self.readiness = readiness
        self.currentWindowStreak = currentWindowStreak
        self.stats = stats
        self.updatedAt = updatedAt
    }

    public func statSnapshot(for stat: Stat) -> StatSnapshot {
        stats.first(where: { $0.stat == stat }) ?? StatSnapshot(
            stat: stat,
            level: 1,
            maxLevel: 4,
            lockedLevelProgress: 0,
            windowState: stat.hasWorkoutWindow ? .open : nil,
            lockedStartProgress: 0,
            targetTickProgress: 1.0 / 3.0,
            sessionProgress: 0,
            windowOpenedAt: nil,
            windowExpiresAt: nil,
            cooldownEndsAt: nil,
            showCountdownBar: false
        )
    }

    /// Returns the most urgent open window (Strength or Cardio) for rectangular/inline complications.
    public func mostUrgentOpenWindow(at date: Date) -> StatSnapshot? {
        stats
            .filter { $0.stat.hasWorkoutWindow && ($0.effectiveState(at: date)?.isActiveForTraining == true) }
            .sorted { ($0.windowExpiresAt ?? .distantFuture) < ($1.windowExpiresAt ?? .distantFuture) }
            .first
    }

    public static func from(state: PlayerState, config: OverloadConfig = .default, at now: Date = .now) -> WidgetSnapshot {
        let items: [StatSnapshot] = Stat.allCases.map { stat in
            let prog = state.progress(for: stat)
            let window = state.window(for: stat)
            return StatSnapshot(
                stat: stat,
                level: prog.level,
                maxLevel: prog.maxLevel,
                lockedLevelProgress: prog.lockedLevelProgress,
                windowState: window?.state,
                lockedStartProgress: window?.lockedStartProgress ?? prog.lockedLevelProgress,
                targetTickProgress: window?.targetTickProgress ?? min(1.0, prog.lockedLevelProgress + 1.0 / 3.0),
                sessionProgress: window?.sessionProgress ?? 0,
                windowOpenedAt: window?.openedAt,
                windowExpiresAt: window?.expiresAt,
                cooldownEndsAt: window?.cooldownEndsAt,
                showCountdownBar: state.shouldShowWindowCountdownBar(for: stat)
            )
        }

        return WidgetSnapshot(
            playerLevel: state.playerLevel,
            rankTitle: state.playerRank.title,
            readiness: state.readiness(at: now, config: config),
            currentWindowStreak: state.streak.currentWindowStreak,
            stats: items,
            updatedAt: now
        )
    }

    public static var placeholder: WidgetSnapshot {
        let now = Date()
        return WidgetSnapshot(
            playerLevel: 5,
            rankTitle: "Contender",
            readiness: .ready,
            currentWindowStreak: 3,
            stats: [
                StatSnapshot(
                    stat: .strength,
                    level: 3,
                    maxLevel: 4,
                    lockedLevelProgress: 0.333,
                    windowState: .open,
                    lockedStartProgress: 0.333,
                    targetTickProgress: 0.667,
                    sessionProgress: 0.11,
                    windowOpenedAt: now.addingTimeInterval(-10 * 3600),
                    windowExpiresAt: now.addingTimeInterval(38 * 3600),
                    cooldownEndsAt: now.addingTimeInterval(62 * 3600),
                    showCountdownBar: true
                ),
                StatSnapshot(
                    stat: .cardio,
                    level: 2,
                    maxLevel: 4,
                    lockedLevelProgress: 0.667,
                    windowState: .cooldown,
                    lockedStartProgress: 0.333,
                    targetTickProgress: 0.667,
                    sessionProgress: 0.333,
                    windowOpenedAt: now.addingTimeInterval(-18 * 3600),
                    windowExpiresAt: now.addingTimeInterval(30 * 3600),
                    cooldownEndsAt: now.addingTimeInterval(14 * 3600),
                    showCountdownBar: false
                ),
                StatSnapshot(
                    stat: .focus,
                    level: 2,
                    maxLevel: 4,
                    lockedLevelProgress: 0.45,
                    windowState: nil,
                    lockedStartProgress: 0,
                    targetTickProgress: 0,
                    sessionProgress: 0,
                    windowOpenedAt: nil,
                    windowExpiresAt: nil,
                    cooldownEndsAt: nil,
                    showCountdownBar: false
                ),
            ],
            updatedAt: now
        )
    }
}

/// Reads and writes `WidgetSnapshot` to shared App Group UserDefaults when App Groups are enabled.
/// On a free Personal Team (no App Groups entitlement), `isAppGroupAvailable` is `false`:
/// `save` is a no-op and `load` returns `nil`, so WidgetKit falls back cleanly to `.placeholder`
/// and automatically switches to live data once a paid team enables App Groups.
public enum WidgetSnapshotStore {
    private static let key = "overload.widget.snapshot.v2"

    /// True only when the shared App Group container is entitled and reachable.
    public static var isAppGroupAvailable: Bool {
        FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: AppIdentifiers.appGroupID
        ) != nil
    }

    private static var sharedDefaults: UserDefaults? {
        guard isAppGroupAvailable else { return nil }
        return UserDefaults(suiteName: AppIdentifiers.appGroupID)
    }

    public static func save(_ snapshot: WidgetSnapshot) {
        guard let defaults = sharedDefaults,
              let data = try? JSONEncoder().encode(snapshot)
        else { return }
        defaults.set(data, forKey: key)
    }

    public static func load() -> WidgetSnapshot? {
        guard let defaults = sharedDefaults,
              let data = defaults.data(forKey: key)
        else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }
}
