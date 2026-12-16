import Foundation

public enum BreathingPhase: Sendable, Equatable {
    case inhale
    case exhale
}

/// Paces Focus guided breathing at a slow, steady rhythm (5.5s in, 5.5s out, about 5.5 breaths per minute).
public enum GuidedBreathingPacer {
    public static let inhaleSeconds: TimeInterval = 5.5
    public static let exhaleSeconds: TimeInterval = 5.5
    public static let cycleSeconds: TimeInterval = inhaleSeconds + exhaleSeconds
    public static let durationOptionsMinutes: [Int] = [1, 2, 3]

    public static func phase(atElapsed elapsed: TimeInterval) -> BreathingPhase {
        position(atElapsed: elapsed) < inhaleSeconds ? .inhale : .exhale
    }

    /// Fraction of the current phase that has elapsed, from 0 at phase start to 1 at phase end.
    public static func phaseProgress(atElapsed elapsed: TimeInterval) -> Double {
        let current = position(atElapsed: elapsed)
        switch phase(atElapsed: elapsed) {
        case .inhale:
            return current / inhaleSeconds
        case .exhale:
            return (current - inhaleSeconds) / exhaleSeconds
        }
    }

    public static func secondsRemainingInPhase(atElapsed elapsed: TimeInterval) -> TimeInterval {
        let current = position(atElapsed: elapsed)
        switch phase(atElapsed: elapsed) {
        case .inhale:
            return inhaleSeconds - current
        case .exhale:
            return cycleSeconds - current
        }
    }

    public static func completedCycles(atElapsed elapsed: TimeInterval) -> Int {
        Int(max(0, elapsed) / cycleSeconds)
    }

    public static func isComplete(atElapsed elapsed: TimeInterval, targetSeconds: TimeInterval) -> Bool {
        elapsed >= targetSeconds
    }

    private static func position(atElapsed elapsed: TimeInterval) -> TimeInterval {
        max(0, elapsed).truncatingRemainder(dividingBy: cycleSeconds)
    }
}
