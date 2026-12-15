import Foundation
import OverloadCore

/// Compact, Codable snapshot shared between the Watch app and WidgetKit complications via App Group UserDefaults.
public struct WidgetSnapshot: Codable, Sendable, Equatable {
    public struct RingEntry: Codable, Sendable, Equatable {
        public let stat: Stat
        public let progress: Double
        public let currentPoints: Double
        public let targetPoints: Double
        public let isFilled: Bool

        public init(
            stat: Stat,
            progress: Double,
            currentPoints: Double,
            targetPoints: Double,
            isFilled: Bool
        ) {
            self.stat = stat
            self.progress = progress
            self.currentPoints = currentPoints
            self.targetPoints = targetPoints
            self.isFilled = isFilled
        }
    }

    public let playerLevel: Int
    public let rankTitle: String
    public let rankSymbol: String
    public let playerLevelProgress: Double
    public let currentWindowStreak: Int
    public let windowIndex: Int
    public let windowState: WindowState
    public let windowOpenedAt: Date
    public let windowExpiresAt: Date
    public let cooldownEndsAt: Date
    public let rings: [RingEntry]
    public let updatedAt: Date

    public init(
        playerLevel: Int,
        rankTitle: String,
        rankSymbol: String,
        playerLevelProgress: Double,
        currentWindowStreak: Int,
        windowIndex: Int,
        windowState: WindowState,
        windowOpenedAt: Date,
        windowExpiresAt: Date,
        cooldownEndsAt: Date,
        rings: [RingEntry],
        updatedAt: Date = .now
    ) {
        self.playerLevel = playerLevel
        self.rankTitle = rankTitle
        self.rankSymbol = rankSymbol
        self.playerLevelProgress = playerLevelProgress
        self.currentWindowStreak = currentWindowStreak
        self.windowIndex = windowIndex
        self.windowState = windowState
        self.windowOpenedAt = windowOpenedAt
        self.windowExpiresAt = windowExpiresAt
        self.cooldownEndsAt = cooldownEndsAt
        self.rings = rings
        self.updatedAt = updatedAt
    }

    public static func from(state: PlayerState, at now: Date = .now) -> WidgetSnapshot {
        let window = state.currentWindow
        let rings: [RingEntry] = Stat.allCases.map { stat in
            if let goal = window?.goal(for: stat) {
                return RingEntry(
                    stat: stat,
                    progress: goal.progress,
                    currentPoints: goal.currentPoints,
                    targetPoints: goal.targetPoints,
                    isFilled: goal.isFilled
                )
            }
            return RingEntry(stat: stat, progress: 0, currentPoints: 0, targetPoints: 100, isFilled: false)
        }

        return WidgetSnapshot(
            playerLevel: state.playerLevel,
            rankTitle: state.playerRank.title,
            rankSymbol: state.playerRank.badgeSymbol,
            playerLevelProgress: state.playerLevelProgress,
            currentWindowStreak: state.streak.currentWindowStreak,
            windowIndex: window?.index ?? 1,
            windowState: window?.state ?? .open,
            windowOpenedAt: window?.openedAt ?? now,
            windowExpiresAt: window?.expiresAt ?? now.addingTimeInterval(4 * 3600),
            cooldownEndsAt: window?.cooldownEndsAt ?? now.addingTimeInterval(8 * 3600),
            rings: rings,
            updatedAt: now
        )
    }

    public var overallRingProgress: Double {
        guard !rings.isEmpty else { return 0 }
        return rings.map(\.progress).reduce(0, +) / Double(rings.count)
    }

    public var filledRingsCount: Int {
        rings.filter(\.isFilled).count
    }

    public func progress(for stat: Stat) -> Double {
        rings.first(where: { $0.stat == stat })?.progress ?? 0
    }

    /// Computes effective window state at a future widget timeline date.
    public func effectiveState(at date: Date) -> WindowState {
        switch windowState {
        case .open, .inProgress:
            if date >= cooldownEndsAt { return .open }
            if date >= windowExpiresAt { return .missed }
            return windowState
        case .completed, .missed, .cooldown:
            if date >= cooldownEndsAt { return .open }
            return windowState
        }
    }

    public func countdownTarget(at date: Date) -> Date {
        let state = effectiveState(at: date)
        switch state {
        case .open, .inProgress:
            return date < windowExpiresAt ? windowExpiresAt : date.addingTimeInterval(4 * 3600)
        case .completed, .missed, .cooldown:
            return cooldownEndsAt
        }
    }

    public static var placeholder: WidgetSnapshot {
        let now = Date()
        return WidgetSnapshot(
            playerLevel: 7,
            rankTitle: "Contender",
            rankSymbol: "flame.fill",
            playerLevelProgress: 0.64,
            currentWindowStreak: 3,
            windowIndex: 4,
            windowState: .inProgress,
            windowOpenedAt: now.addingTimeInterval(-3600),
            windowExpiresAt: now.addingTimeInterval(3 * 3600),
            cooldownEndsAt: now.addingTimeInterval(9 * 3600),
            rings: [
                RingEntry(stat: .cardio, progress: 1.0, currentPoints: 105, targetPoints: 100, isFilled: true),
                RingEntry(stat: .endurance, progress: 0.68, currentPoints: 68, targetPoints: 100, isFilled: false),
                RingEntry(stat: .strength, progress: 0.35, currentPoints: 35, targetPoints: 100, isFilled: false),
            ],
            updatedAt: now
        )
    }
}

/// Reads and writes `WidgetSnapshot` to the shared App Group UserDefaults (with `.standard` fallback).
public enum WidgetSnapshotStore {
    private static let key = "overload.widget.snapshot.v1"

    private static var defaults: UserDefaults {
        UserDefaults(suiteName: AppIdentifiers.appGroupID) ?? .standard
    }

    public static func save(_ snapshot: WidgetSnapshot) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        defaults.set(data, forKey: key)
    }

    public static func load() -> WidgetSnapshot? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }
}
