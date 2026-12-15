import Foundation

/// Real-world activities mapped to Overload's three stats (Strength, Cardio, Focus).
public enum ActivityType: String, CaseIterable, Codable, Sendable, Hashable, Identifiable {
    // Cardio (Stamina & Endurance)
    case running
    case walking
    case cycling
    case swimming
    case boxing
    case rowing

    // Strength (Health & Muscle)
    case strengthTraining
    case functionalStrength

    // Focus (Permanent, No Window)
    case meditation
    case yoga
    case skillSport

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .running: "Running"
        case .walking: "Walking"
        case .cycling: "Cycling"
        case .swimming: "Swimming"
        case .boxing: "Heavy Bag / Boxing"
        case .rowing: "Rowing"
        case .strengthTraining: "Strength Sets"
        case .functionalStrength: "Functional Strength"
        case .meditation: "Meditation"
        case .yoga: "Yoga & Mobility"
        case .skillSport: "Skill Sport"
        }
    }

    public var primaryStat: Stat {
        switch self {
        case .running, .walking, .cycling, .swimming, .boxing, .rowing:
            .cardio
        case .strengthTraining, .functionalStrength:
            .strength
        case .meditation, .yoga, .skillSport:
            .focus
        }
    }

    public var symbolName: String {
        switch self {
        case .running: "figure.run"
        case .walking: "figure.walk"
        case .cycling: "figure.outdoor.cycle"
        case .swimming: "figure.pool.swim"
        case .boxing: "figure.boxing"
        case .rowing: "figure.rower"
        case .strengthTraining: "figure.strengthtraining.traditional"
        case .functionalStrength: "figure.strengthtraining.functional"
        case .meditation: "brain.head.profile"
        case .yoga: "figure.mind.and.body"
        case .skillSport: "figure.golf"
        }
    }

    public var tagline: String {
        switch self {
        case .running: "Outdoor or treadmill endurance"
        case .walking: "Steady low-impact stamina"
        case .cycling: "Road or stationary spin"
        case .swimming: "Full-body pool or open water"
        case .boxing: "Explosive heavy bag rounds (capped per window)"
        case .rowing: "Full-body cardio drive"
        case .strengthTraining: "Barbell, dumbbell & machine sets"
        case .functionalStrength: "Kettlebells, bodyweight & circuits"
        case .meditation: "Mindful breath & calm (+1.2% / min)"
        case .yoga: "Mobility, flow & concentration"
        case .skillSport: "Golf, climbing, archery & precision"
        }
    }

    public static func activities(for stat: Stat) -> [ActivityType] {
        allCases.filter { $0.primaryStat == stat }
    }
}

/// Specific strength movements supporting logged sets and per-window equipment variety lockout.
public enum StrengthExercise: String, CaseIterable, Codable, Sendable, Hashable, Identifiable {
    case benchPress
    case deadlift
    case squat
    case shoulderPress
    case latPulldown
    case dumbbellRow
    case kettlebellSwing
    case pullUp
    case dip
    case bicepCurl
    case legPress
    case hipThrust

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .benchPress: "Bench Press"
        case .deadlift: "Deadlift"
        case .squat: "Squat"
        case .shoulderPress: "Shoulder Press"
        case .latPulldown: "Lat Pulldown"
        case .dumbbellRow: "Dumbbell Row"
        case .kettlebellSwing: "Kettlebell Swings"
        case .pullUp: "Pull-Ups"
        case .dip: "Dips"
        case .bicepCurl: "Curls"
        case .legPress: "Leg Press"
        case .hipThrust: "Hip Thrust"
        }
    }

    public var symbolName: String {
        switch self {
        case .pullUp, .dip: "figure.gymnastics"
        case .kettlebellSwing: "figure.strengthtraining.functional"
        default: "dumbbell.fill"
        }
    }

    public var isBodyweight: Bool {
        self == .pullUp || self == .dip
    }

    /// Suggested default working load (kg) for quick logging on Apple Watch.
    public var defaultLoadKg: Double {
        switch self {
        case .benchPress: 60
        case .deadlift: 100
        case .squat: 80
        case .shoulderPress: 30
        case .latPulldown: 50
        case .dumbbellRow: 24
        case .kettlebellSwing: 16
        case .pullUp: 0
        case .dip: 0
        case .bicepCurl: 16
        case .legPress: 140
        case .hipThrust: 80
        }
    }

    /// Suggested default reps for quick logging on Apple Watch.
    public var defaultReps: Int {
        switch self {
        case .kettlebellSwing: 14
        case .pullUp: 8
        case .dip: 10
        default: 8
        }
    }
}

/// Data-driven tuning profile controlling how an activity awards ring progress and XP.
public struct ActivityProfile: Codable, Sendable, Equatable, Hashable {
    public let activity: ActivityType
    public let primaryStat: Stat
    /// Target active minutes at Level 1 to fill an entire 33.3% window (or 10% Focus for Focus activities).
    public let baseMinutesForFullSlice: Double
    /// Optional fraction of a window's 33.3% slice this activity is capped at (e.g. 0.50 for Heavy Bag).
    public let maxWindowShare: Double?
    /// Base XP earned per active minute for overall Player Level / Rank progression.
    public let baseXPPerMinute: Double
    /// Focus progress gained per minute (0.012 = 1.2% per minute) for Focus activities.
    public let focusProgressPerMinute: Double
    /// Optional per-session cap on Focus progress (e.g., 0.15 = 15%).
    public let maxFocusProgressPerSession: Double?

    public init(
        activity: ActivityType,
        primaryStat: Stat,
        baseMinutesForFullSlice: Double,
        maxWindowShare: Double? = nil,
        baseXPPerMinute: Double,
        focusProgressPerMinute: Double = 0,
        maxFocusProgressPerSession: Double? = nil
    ) {
        self.activity = activity
        self.primaryStat = primaryStat
        self.baseMinutesForFullSlice = max(1, baseMinutesForFullSlice)
        self.maxWindowShare = maxWindowShare.map { min(max($0, 0.1), 1.0) }
        self.baseXPPerMinute = max(0, baseXPPerMinute)
        self.focusProgressPerMinute = max(0, focusProgressPerMinute)
        self.maxFocusProgressPerSession = maxFocusProgressPerSession
    }
}
