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
    case hiit
    case elliptical
    case stairClimbing
    /// Any other Apple Health workout. Import-only: capped per window and hidden from the pickers.
    case otherWorkout

    // Strength (Health & Muscle)
    case strengthTraining
    case functionalStrength

    // Focus (Permanent, No Window)
    case breathing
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
        case .hiit: "HIIT"
        case .elliptical: "Elliptical"
        case .stairClimbing: "Stairs"
        case .otherWorkout: "Other Workout"
        case .strengthTraining: "Strength Sets"
        case .functionalStrength: "Functional Strength"
        case .breathing: "Guided Breathing"
        case .meditation: "Meditation"
        case .yoga: "Yoga & Mobility"
        case .skillSport: "Skill Sport"
        }
    }

    public var primaryStat: Stat {
        switch self {
        case .running, .walking, .cycling, .swimming, .boxing, .rowing, .hiit, .elliptical, .stairClimbing, .otherWorkout:
            .cardio
        case .strengthTraining, .functionalStrength:
            .strength
        case .breathing, .meditation, .yoga, .skillSport:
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
        case .hiit: "figure.highintensity.intervaltraining"
        case .elliptical: "figure.elliptical"
        case .stairClimbing: "figure.stair.stepper"
        case .otherWorkout: "figure.mixed.cardio"
        case .strengthTraining: "figure.strengthtraining.traditional"
        case .functionalStrength: "figure.strengthtraining.functional"
        case .breathing: "wind"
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
        case .hiit: "High-intensity cardio intervals"
        case .elliptical: "Low-impact Zone 2+ aerobic flow"
        case .stairClimbing: "Vertical endurance & leg drive"
        case .otherWorkout: "Any other Health workout, capped per window"
        case .strengthTraining: "Barbell, dumbbell & machine sets"
        case .functionalStrength: "Kettlebells, bodyweight & circuits"
        case .breathing: "Guided breathwork & stress drop"
        case .meditation: "Mindful breath & calm (+1.2% / min)"
        case .yoga: "Mobility, flow & concentration"
        case .skillSport: "Golf, climbing, archery & precision"
        }
    }

    /// Activities created only by importing Apple Health workouts, never picked on the Watch.
    public var isImportOnly: Bool {
        self == .otherWorkout
    }

    public static func activities(for stat: Stat) -> [ActivityType] {
        allCases.filter { $0.primaryStat == stat && !$0.isImportOnly }
    }
}

/// Specific strength movements supporting logged sets, muscle-group splits, and per-window equipment variety lockout.
public enum StrengthExercise: String, CaseIterable, Codable, Sendable, Hashable, Identifiable {
    // Push (Chest, Shoulders, Triceps)
    case benchPress
    case shoulderPress
    case dip
    case inclinePress
    case tricepExtension

    // Pull (Back, Biceps)
    case deadlift
    case latPulldown
    case dumbbellRow
    case pullUp
    case bicepCurl

    // Legs (Quads, Hamstrings, Glutes, Calves)
    case squat
    case legPress
    case hipThrust
    case kettlebellSwing
    case calfRaise

    // Core (Abs, Obliques, Stability)
    case plank
    case hangingLegRaise
    case cableCrunch
    case russianTwist

    public var id: String { rawValue }

    public var split: MuscleSplit {
        switch self {
        case .benchPress, .shoulderPress, .dip, .inclinePress, .tricepExtension:
            .push
        case .deadlift, .latPulldown, .dumbbellRow, .pullUp, .bicepCurl:
            .pull
        case .squat, .legPress, .hipThrust, .kettlebellSwing, .calfRaise:
            .legs
        case .plank, .hangingLegRaise, .cableCrunch, .russianTwist:
            .core
        }
    }

    public var displayName: String {
        switch self {
        case .benchPress: "Bench Press"
        case .shoulderPress: "Shoulder Press"
        case .dip: "Dips"
        case .inclinePress: "Incline Press"
        case .tricepExtension: "Tricep Pushdown"
        case .deadlift: "Deadlift"
        case .latPulldown: "Lat Pulldown"
        case .dumbbellRow: "Dumbbell Row"
        case .pullUp: "Pull-Ups"
        case .bicepCurl: "Curls"
        case .squat: "Squat"
        case .legPress: "Leg Press"
        case .hipThrust: "Hip Thrust"
        case .kettlebellSwing: "Kettlebell Swings"
        case .calfRaise: "Calf Raise"
        case .plank: "Plank Hold"
        case .hangingLegRaise: "Hanging Leg Raise"
        case .cableCrunch: "Cable Crunch"
        case .russianTwist: "Russian Twist"
        }
    }

    public var symbolName: String {
        switch self {
        case .pullUp, .dip, .hangingLegRaise: "figure.gymnastics"
        case .kettlebellSwing: "figure.strengthtraining.functional"
        case .plank, .cableCrunch, .russianTwist: "figure.core.training"
        default: "dumbbell.fill"
        }
    }

    public var isBodyweight: Bool {
        switch self {
        case .pullUp, .dip, .plank, .hangingLegRaise, .russianTwist:
            true
        default:
            false
        }
    }

    /// Suggested default working load (kg) for quick logging on Apple Watch.
    public var defaultLoadKg: Double {
        switch self {
        case .benchPress: 60
        case .inclinePress: 50
        case .tricepExtension: 25
        case .deadlift: 100
        case .squat: 80
        case .shoulderPress: 30
        case .latPulldown: 50
        case .dumbbellRow: 24
        case .kettlebellSwing: 16
        case .pullUp, .dip, .plank, .hangingLegRaise, .russianTwist: 0
        case .bicepCurl: 16
        case .legPress: 140
        case .hipThrust: 80
        case .calfRaise: 60
        case .cableCrunch: 30
        }
    }

    /// Suggested default reps for quick logging on Apple Watch.
    public var defaultReps: Int {
        switch self {
        case .kettlebellSwing: 14
        case .pullUp: 8
        case .dip: 10
        case .calfRaise, .cableCrunch: 15
        case .plank: 60
        case .hangingLegRaise: 12
        case .russianTwist: 20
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
