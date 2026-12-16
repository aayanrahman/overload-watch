import Foundation
import OverloadCore
import WatchKit

/// Tactile watchOS haptic feedback cues for Overload gameplay moments.
@MainActor
public enum WatchHaptics {
    public static func play(_ cue: HapticCue) {
        let type: WKHapticType = switch cue {
        case .notification: .notification
        case .directionUp: .directionUp
        case .directionDown: .directionDown
        case .success: .success
        case .failure: .failure
        case .retry: .retry
        case .start: .start
        case .stop: .stop
        case .click: .click
        }
        WKInterfaceDevice.current().play(type)
    }

    public static func workoutStart() {
        play(.start)
    }

    public static func workoutStop() {
        play(.stop)
    }

    public static func tap() {
        play(.click)
    }

    public static func ringClosed() {
        play(.notification)
    }

    public static func windowCompleted() {
        play(.success)
    }

    /// Punchy two-beat haptic burst for level-up and rank-up moments.
    public static func levelUp() {
        play(.success)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(180))
            play(.directionUp)
        }
    }
}
