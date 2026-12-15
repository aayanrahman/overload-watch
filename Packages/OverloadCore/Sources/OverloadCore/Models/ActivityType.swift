import Foundation

/// Supported gamified training activities mapped to Overload stats and rings.
public enum ActivityType: String, CaseIterable, Codable, Sendable, Hashable, Identifiable {
    case running
    case walking
    case cycling
    case swimming
    case boxing
    case strengthTraining

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .running: "Running"
        case .walking: "Walking"
        case .cycling: "Cycling"
        case .swimming: "Swimming"
        case .boxing: "Boxing"
        case .strengthTraining: "Strength"
        }
    }

    public var symbolName: String {
        switch self {
        case .running: "figure.run"
        case .walking: "figure.walk"
        case .cycling: "figure.outdoor.cycle"
        case .swimming: "figure.pool.swim"
        case .boxing: "figure.boxing"
        case .strengthTraining: "figure.strengthtraining.traditional"
        }
    }

    public var tagline: String {
        switch self {
        case .running: "High-tempo Cardio & Endurance burn"
        case .walking: "Steady Endurance builder"
        case .cycling: "Cadence Cardio with leg drive"
        case .swimming: "Full-body Endurance & Cardio flow"
        case .boxing: "Explosive Cardio & Strength rounds"
        case .strengthTraining: "Heavy Strength overload"
        }
    }
}

/// Data-driven tuning profile controlling how an activity earns XP and fills stat rings.
public struct ActivityProfile: Codable, Sendable, Equatable, Hashable {
    public let activity: ActivityType
    /// Normalized stat weights; automatically normalized if sum != 1.0.
    public let statWeights: [Stat: Double]
    /// Base XP earned per active minute before intensity, window, and streak multipliers.
    public let baseXPPerMinute: Double
    /// Base ring-fill effort points earned per active minute before intensity scaling.
    public let baseRingPointsPerMinute: Double
    /// Bonus XP per active kilocalorie burned.
    public let xpPerKilocalorie: Double
    /// Bonus XP per kilometer covered (0 for non-distance activities).
    public let xpPerKilometer: Double

    public init(
        activity: ActivityType,
        statWeights: [Stat: Double],
        baseXPPerMinute: Double,
        baseRingPointsPerMinute: Double,
        xpPerKilocalorie: Double,
        xpPerKilometer: Double
    ) {
        self.activity = activity
        self.statWeights = statWeights
        self.baseXPPerMinute = baseXPPerMinute
        self.baseRingPointsPerMinute = baseRingPointsPerMinute
        self.xpPerKilocalorie = xpPerKilocalorie
        self.xpPerKilometer = xpPerKilometer
    }

    /// Returns weights normalized to sum to 1.0 across the three stats.
    public var normalizedWeights: [Stat: Double] {
        let positive = statWeights.mapValues { max(0, $0) }
        let total = positive.values.reduce(0, +)
        guard total > 0 else {
            let uniform = 1.0 / Double(Stat.allCases.count)
            return Dictionary(uniqueKeysWithValues: Stat.allCases.map { ($0, uniform) })
        }
        return positive.mapValues { $0 / total }
    }

    /// Primary stat receiving the largest share of XP and ring fill.
    public var primaryStat: Stat {
        normalizedWeights.max(by: { $0.value < $1.value })?.key ?? .cardio
    }
}
