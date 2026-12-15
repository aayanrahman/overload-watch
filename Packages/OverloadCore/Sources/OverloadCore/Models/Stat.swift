import Foundation

/// The three core physical attributes leveled through real workouts.
public enum Stat: String, CaseIterable, Codable, Sendable, Hashable, Identifiable {
    case cardio
    case endurance
    case strength

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .cardio: "Cardio"
        case .endurance: "Endurance"
        case .strength: "Strength"
        }
    }

    public var shortName: String {
        switch self {
        case .cardio: "CRD"
        case .endurance: "END"
        case .strength: "STR"
        }
    }

    /// SF Symbol name representing this stat on Apple platforms.
    public var symbolName: String {
        switch self {
        case .cardio: "bolt.heart.fill"
        case .endurance: "lungs.fill"
        case .strength: "dumbbell.fill"
        }
    }

    /// Default ring accent color hex (original Overload palette).
    public var accentHex: String {
        switch self {
        case .cardio: "#FF3B5C"
        case .endurance: "#00E5C3"
        case .strength: "#FFB020"
        }
    }
}
