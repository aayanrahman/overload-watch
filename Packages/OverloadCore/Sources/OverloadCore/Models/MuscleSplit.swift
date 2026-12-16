import Foundation

/// Muscle-group training splits for Strength sessions, rotated with a 48-hour recovery rule.
public enum MuscleSplit: String, CaseIterable, Codable, Sendable, Hashable, Identifiable {
    case push
    case pull
    case legs
    case core

    /// HealthKit workout metadata key storing the chosen split on saved Strength sessions.
    public static let healthKitMetadataKey = "overload_muscle_split"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .push: "Push"
        case .pull: "Pull"
        case .legs: "Legs"
        case .core: "Core"
        }
    }

    public var muscleGroupsSubtitle: String {
        switch self {
        case .push: "Chest · Shoulders · Triceps"
        case .pull: "Back · Biceps"
        case .legs: "Quads · Hamstrings · Glutes · Calves"
        case .core: "Abs · Obliques · Stability"
        }
    }

    public var symbolName: String {
        switch self {
        case .push: "figure.strengthtraining.traditional"
        case .pull: "dumbbell.fill"
        case .legs: "figure.strengthtraining.functional"
        case .core: "figure.core.training"
        }
    }

    /// Exercises belonging to this muscle-group split.
    public var exercises: [StrengthExercise] {
        StrengthExercise.allCases.filter { $0.split == self }
    }
}
