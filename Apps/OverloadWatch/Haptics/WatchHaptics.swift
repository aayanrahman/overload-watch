import Foundation
import WatchKit

/// Tactile watchOS haptic feedback cues for Overload gameplay moments.
@MainActor
public enum WatchHaptics {
    public static func workoutStart() {
        WKInterfaceDevice.current().play(.start)
    }

    public static func workoutStop() {
        WKInterfaceDevice.current().play(.stop)
    }

    public static func tap() {
        WKInterfaceDevice.current().play(.click)
    }

    public static func ringClosed() {
        WKInterfaceDevice.current().play(.notification)
    }

    public static func windowCompleted() {
        WKInterfaceDevice.current().play(.success)
    }

    /// Punchy two-beat haptic burst for level-up and rank-up moments.
    public static func levelUp() {
        WKInterfaceDevice.current().play(.directionUp)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(220))
            WKInterfaceDevice.current().play(.success)
        }
    }
}
