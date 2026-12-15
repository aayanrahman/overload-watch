import Foundation

/// The three core physical and mental attributes tracked in Overload.
public enum Stat: String, CaseIterable, Codable, Sendable, Hashable, Identifiable {
    /// Pink Heart (#FBB4D0) — maps to health & muscle; independent workout window and decay.
    case strength
    /// Mint Lightning (#85ECDA) — maps to stamina & endurance; independent workout window and decay.
    case cardio
    /// Lavender Eye (#B799FF) — permanent mental & skill progress; no window, no cooldown, no decay.
    case focus

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .strength: "Strength"
        case .cardio: "Cardio"
        case .focus: "Focus"
        }
    }

    public var cardTitle: String {
        switch self {
        case .strength: "Strength Workout"
        case .cardio: "Cardio Workout"
        case .focus: "Focus"
        }
    }

    public var subtitleHint: String {
        switch self {
        case .strength: "Health & muscle"
        case .cardio: "Stamina & endurance"
        case .focus: "Permanent skill & calm"
        }
    }

    public var shortName: String {
        switch self {
        case .strength: "STR"
        case .cardio: "CRD"
        case .focus: "FOC"
        }
    }

    /// SF Symbol name representing this stat on Apple platforms.
    public var symbolName: String {
        switch self {
        case .strength: "heart.fill"
        case .cardio: "bolt.fill"
        case .focus: "eye.fill"
        }
    }

    /// Primary ring & accent color hex matching the Overload dark-OLED palette.
    public var accentHex: String {
        switch self {
        case .strength: "#FBB4D0"
        case .cardio: "#85ECDA"
        case .focus: "#B799FF"
        }
    }

    /// Tinted dark wash hex used for the active workout window sub-card.
    public var windowTintHex: String {
        switch self {
        case .strength: "#392031"
        case .cardio: "#113036"
        case .focus: "#251D4B"
        }
    }

    /// Whether this stat uses timed workout windows and recovery cooldowns.
    public var hasWorkoutWindow: Bool {
        switch self {
        case .strength, .cardio: true
        case .focus: false
        }
    }

    /// Whether missed windows can decay this stat's progress or drop a level.
    public var canDecay: Bool {
        hasWorkoutWindow
    }

    /// Stats that operate on independent workout windows.
    public static let windowedStats: [Stat] = [.strength, .cardio]
}
