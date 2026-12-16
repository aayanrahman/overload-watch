import Foundation

/// Discrete app events in the Overload ring & window loop that trigger audio + haptic feedback.
public enum FeedbackEvent: String, CaseIterable, Codable, Sendable, Hashable {
    /// An independent Strength or Cardio workout window opened.
    case windowOpened
    /// An active workout window entered its closing-soon warning threshold.
    case windowClosingWarning
    /// Ring progress advanced (strength set logged, cardio progress tick, or partial workout).
    case progressTick
    /// User crossed the crisp white target tick mid-session and locked in the 33.3% window slice.
    case windowLockedIn
    /// A workout session ended and completed one 1/3 workout cycle of the ring.
    case sessionComplete
    /// The third workout cycle (or Focus 100%) closed the full 360-degree ring (biggest payoff).
    case ringClosed
    /// A stat or overall player level increased.
    case levelUp
    /// A missed workout window triggered decay that dropped a stat level.
    case levelLost
    /// User tapped a padlocked strength exercise or attempted training during resting cooldown.
    case equipmentLockedOrResting
    /// Permanent Focus progress earned (meditation, yoga, or skill sport).
    case focusGain
}

/// Identifiers for Overload's original synthesized sound effect assets (`Apps/Shared/Resources/Sounds`).
public enum SoundEffectID: String, CaseIterable, Codable, Sendable, Hashable {
    case windowOpen = "overload_window_open"
    case windowClosing = "overload_window_closing"
    case progressTick = "overload_progress_tick"
    case windowLockIn = "overload_window_lock_in"
    case sessionComplete = "overload_session_complete"
    case ringClosed = "overload_ring_closed"
    case levelUp = "overload_level_up"
    case levelLost = "overload_level_lost"
    case lockedOrResting = "overload_locked_or_resting"
    case focusGain = "overload_focus_gain"

    public var resourceName: String { rawValue }
    public var fileExtension: String { "wav" }
    public var filename: String { "\(rawValue).\(fileExtension)" }

    public var displayName: String {
        switch self {
        case .windowOpen: "Workout Window Open"
        case .windowClosing: "Window Closing Warning"
        case .progressTick: "Progress Tick"
        case .windowLockIn: "White-Tick Lock-In"
        case .sessionComplete: "Session / Cycle Complete"
        case .ringClosed: "Full Ring Closed"
        case .levelUp: "Level Up"
        case .levelLost: "Level Lost / Decay"
        case .lockedOrResting: "Locked / Resting"
        case .focusGain: "Focus Gain"
        }
    }
}

/// Platform-agnostic haptic cue mapped to watchOS `WKHapticType` in the Watch target.
public enum HapticCue: String, CaseIterable, Codable, Sendable, Hashable {
    case notification
    case directionUp
    case directionDown
    case success
    case failure
    case retry
    case start
    case stop
    case click

    /// True for `WKHapticType` variants that play an audible Apple Watch system chime alongside the tap.
    /// Avoid firing these simultaneously with a custom `overload_*.wav` or the two chimes will clash.
    public var carriesAudibleSystemChime: Bool {
        switch self {
        case .click, .directionUp, .directionDown:
            false
        case .notification, .success, .failure, .retry, .start, .stop:
            true
        }
    }

    /// Quiet tactile-only equivalent used when a custom WAV is already playing, so only Overload's
    /// synthesized chime is heard while preserving the physical wrist tap.
    public var quietTactileEquivalent: HapticCue {
        switch self {
        case .click, .directionUp, .directionDown:
            self
        case .success, .notification, .start:
            .directionUp
        case .failure, .retry, .stop:
            .directionDown
        }
    }
}

/// Paired audio + haptic instruction produced by `FeedbackMapper`.
public struct FeedbackCue: Codable, Sendable, Equatable, Hashable {
    public let event: FeedbackEvent
    public let sound: SoundEffectID
    public let primaryHaptic: HapticCue
    /// Optional follow-up haptic (e.g. `.directionUp` 0.18s after `.success` on level-up).
    public let secondaryHaptic: HapticCue?
    public let secondaryHapticDelaySeconds: TimeInterval
    /// Suggested playback volume (`0.0...1.0`) relative to device media/ambient level.
    public let defaultVolume: Float

    public init(
        event: FeedbackEvent,
        sound: SoundEffectID,
        primaryHaptic: HapticCue,
        secondaryHaptic: HapticCue? = nil,
        secondaryHapticDelaySeconds: TimeInterval = 0,
        defaultVolume: Float = 0.8
    ) {
        self.event = event
        self.sound = sound
        self.primaryHaptic = primaryHaptic
        self.secondaryHaptic = secondaryHaptic
        self.secondaryHapticDelaySeconds = max(0, secondaryHapticDelaySeconds)
        self.defaultVolume = min(max(defaultVolume, 0), 1)
    }

    /// Resolves the primary/secondary haptics to play for this cue.
    /// When a custom WAV plays (`customSoundPlaying == true`), any haptic carrying an audible watchOS
    /// system chime is downgraded to its quiet tactile equivalent (`.click`, `.directionUp`, `.directionDown`).
    /// When custom sound cannot play (sound disabled, missing asset, or silent fallback), full haptics fire.
    public func resolvedHaptics(customSoundPlaying: Bool) -> (primary: HapticCue, secondary: HapticCue?) {
        guard customSoundPlaying else {
            return (primaryHaptic, secondaryHaptic)
        }
        return (primaryHaptic.quietTactileEquivalent, secondaryHaptic?.quietTactileEquivalent)
    }
}

/// A feedback cue scheduled at a specific offset in a non-overlapping sequence (e.g. ring close -> level up).
public struct ScheduledFeedbackCue: Codable, Sendable, Equatable, Hashable {
    public let delaySeconds: TimeInterval
    public let cue: FeedbackCue

    public init(delaySeconds: TimeInterval, cue: FeedbackCue) {
        self.delaySeconds = max(0, delaySeconds)
        self.cue = cue
    }
}

/// Pure, deterministic mapping from Overload domain events & engine outcomes to sound + haptic cues.
public enum FeedbackMapper {
    /// Gap after `.ringClosed` (0.58s shimmer tail) before `.levelUp` begins so chords never smear into mush.
    public static let ringCloseToLevelUpDelaySeconds: TimeInterval = 0.62
    /// Gap after `.sessionComplete` / `.windowLockedIn` before a follow-up `.levelUp`.
    public static let sessionCompleteToLevelUpDelaySeconds: TimeInterval = 0.44
    /// Default gap between any other consecutive sequenced cues.
    public static let defaultSequenceGapSeconds: TimeInterval = 0.38

    public static func cue(for event: FeedbackEvent) -> FeedbackCue {
        switch event {
        case .windowOpened:
            FeedbackCue(
                event: .windowOpened,
                sound: .windowOpen,
                primaryHaptic: .notification,
                defaultVolume: 0.78
            )
        case .windowClosingWarning:
            FeedbackCue(
                event: .windowClosingWarning,
                sound: .windowClosing,
                primaryHaptic: .retry,
                defaultVolume: 0.75
            )
        case .progressTick:
            FeedbackCue(
                event: .progressTick,
                sound: .progressTick,
                primaryHaptic: .click,
                defaultVolume: 0.62
            )
        case .windowLockedIn:
            FeedbackCue(
                event: .windowLockedIn,
                sound: .windowLockIn,
                primaryHaptic: .success,
                defaultVolume: 0.90
            )
        case .sessionComplete:
            FeedbackCue(
                event: .sessionComplete,
                sound: .sessionComplete,
                primaryHaptic: .success,
                secondaryHaptic: .click,
                secondaryHapticDelaySeconds: 0.14,
                defaultVolume: 0.94
            )
        case .ringClosed:
            FeedbackCue(
                event: .ringClosed,
                sound: .ringClosed,
                primaryHaptic: .success,
                secondaryHaptic: .notification,
                secondaryHapticDelaySeconds: 0.16,
                defaultVolume: 1.0
            )
        case .levelUp:
            FeedbackCue(
                event: .levelUp,
                sound: .levelUp,
                primaryHaptic: .success,
                secondaryHaptic: .directionUp,
                secondaryHapticDelaySeconds: 0.18,
                defaultVolume: 0.98
            )
        case .levelLost:
            FeedbackCue(
                event: .levelLost,
                sound: .levelLost,
                primaryHaptic: .failure,
                secondaryHaptic: .directionDown,
                secondaryHapticDelaySeconds: 0.16,
                defaultVolume: 0.82
            )
        case .equipmentLockedOrResting:
            FeedbackCue(
                event: .equipmentLockedOrResting,
                sound: .lockedOrResting,
                primaryHaptic: .retry,
                defaultVolume: 0.58
            )
        case .focusGain:
            FeedbackCue(
                event: .focusGain,
                sound: .focusGain,
                primaryHaptic: .success,
                defaultVolume: 0.76
            )
        }
    }

    /// Converts an ordered list of events into a non-overlapping, time-staggered sequence of cues.
    public static func sequence(for events: [FeedbackEvent]) -> [ScheduledFeedbackCue] {
        guard !events.isEmpty else { return [] }
        var scheduled: [ScheduledFeedbackCue] = []
        var elapsed: TimeInterval = 0
        var previous: FeedbackEvent?

        for event in events {
            if let prev = previous {
                elapsed += spacing(after: prev, before: event)
            }
            scheduled.append(ScheduledFeedbackCue(delaySeconds: elapsed, cue: cue(for: event)))
            previous = event
        }
        return scheduled
    }

    /// Ordered feedback events for a logged strength set.
    /// Closing the full 360-degree ring on the 3rd cycle sequences `.ringClosed` followed by `.levelUp`.
    public static func events(for outcome: StrengthSetOutcome) -> [FeedbackEvent] {
        switch outcome {
        case .logged(_, _, _, let windowLockedIn, let statLeveledUp, _):
            if windowLockedIn && statLeveledUp != nil {
                return [.ringClosed, .levelUp]
            }
            if statLeveledUp != nil {
                return [.levelUp]
            }
            if windowLockedIn {
                return [.windowLockedIn]
            }
            return [.progressTick]
        case .exerciseLockedForWindow, .windowInCooldown:
            return [.equipmentLockedOrResting]
        }
    }

    public static func sequence(for outcome: StrengthSetOutcome) -> [ScheduledFeedbackCue] {
        sequence(for: events(for: outcome))
    }

    /// Selects the primary feedback event for a logged strength set outcome.
    public static func event(for outcome: StrengthSetOutcome) -> FeedbackEvent {
        events(for: outcome).first ?? .progressTick
    }

    /// Ordered feedback events for a completed workout session (Strength session end, Cardio auto-credit, or Focus).
    /// - Cycle 1/3 or 2/3 completion emits `.sessionComplete` (plus sequenced `.levelUp` if overall player level rose).
    /// - Cycle 3/3 full ring close (stat leveled up) emits `.ringClosed` followed by sequenced `.levelUp`.
    public static func events(for summary: WorkoutRewardSummary) -> [FeedbackEvent] {
        if summary.windowLockedIn {
            if summary.didStatLevelUp {
                return [.ringClosed, .levelUp]
            }
            if summary.didPlayerLevelUp {
                return [.sessionComplete, .levelUp]
            }
            return [.sessionComplete]
        }
        if summary.primaryStat == .focus {
            if summary.didStatLevelUp {
                return [.ringClosed, .levelUp]
            }
            if summary.didPlayerLevelUp {
                return [.focusGain, .levelUp]
            }
            if summary.ringProgressDelta > 0 {
                return [.focusGain]
            }
        }
        if summary.didStatLevelUp || summary.didPlayerLevelUp {
            return [.levelUp]
        }
        if summary.ringProgressDelta > 0 || summary.totalXPGained > 0 {
            return [.progressTick]
        }
        if summary.hitActivityWindowCap || !summary.wasInsideActiveWindow {
            return [.equipmentLockedOrResting]
        }
        return []
    }

    public static func sequence(for summary: WorkoutRewardSummary) -> [ScheduledFeedbackCue] {
        sequence(for: events(for: summary))
    }

    /// Selects the primary feedback event for a completed workout summary.
    public static func event(for summary: WorkoutRewardSummary) -> FeedbackEvent? {
        events(for: summary).first
    }

    /// Selects the single highest-priority feedback event for a periodic window refresh report.
    public static func event(for report: WindowRefreshReport) -> FeedbackEvent? {
        if !report.lostLevelStats.isEmpty {
            return .levelLost
        }
        if !report.missedWindows.isEmpty {
            return .equipmentLockedOrResting
        }
        if !report.closingSoonStats.isEmpty {
            return .windowClosingWarning
        }
        if !report.openedWindows.isEmpty {
            return .windowOpened
        }
        return nil
    }

    /// Priority rank used when multiple live HealthKit workouts sync in a single batch.
    public static func priority(of event: FeedbackEvent) -> Int {
        switch event {
        case .ringClosed: 100
        case .levelUp: 90
        case .sessionComplete: 80
        case .windowLockedIn: 70
        case .levelLost: 65
        case .focusGain: 50
        case .windowOpened: 40
        case .windowClosingWarning: 35
        case .progressTick: 20
        case .equipmentLockedOrResting: 10
        }
    }

    private static func spacing(after previous: FeedbackEvent, before next: FeedbackEvent) -> TimeInterval {
        switch (previous, next) {
        case (.ringClosed, .levelUp):
            ringCloseToLevelUpDelaySeconds
        case (.sessionComplete, .levelUp), (.windowLockedIn, .levelUp), (.focusGain, .levelUp):
            sessionCompleteToLevelUpDelaySeconds
        default:
            defaultSequenceGapSeconds
        }
    }
}
