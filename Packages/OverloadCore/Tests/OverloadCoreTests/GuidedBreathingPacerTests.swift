import Testing
@testable import OverloadCore

@Suite("Guided breathing pacer")
struct GuidedBreathingPacerTests {
    @Test("Phases alternate every 5.5 seconds starting with inhale")
    func phaseBoundaries() {
        #expect(GuidedBreathingPacer.phase(atElapsed: 0) == .inhale)
        #expect(GuidedBreathingPacer.phase(atElapsed: 5.4) == .inhale)
        #expect(GuidedBreathingPacer.phase(atElapsed: 5.5) == .exhale)
        #expect(GuidedBreathingPacer.phase(atElapsed: 10.9) == .exhale)
        #expect(GuidedBreathingPacer.phase(atElapsed: 11.0) == .inhale)
    }

    @Test("Phase progress runs 0 to 1 inside each phase")
    func phaseProgress() {
        #expect(GuidedBreathingPacer.phaseProgress(atElapsed: 0) == 0)
        #expect(abs(GuidedBreathingPacer.phaseProgress(atElapsed: 2.75) - 0.5) < 1e-9)
        #expect(GuidedBreathingPacer.phaseProgress(atElapsed: 5.5) == 0)
        #expect(abs(GuidedBreathingPacer.phaseProgress(atElapsed: 8.25) - 0.5) < 1e-9)
    }

    @Test("Seconds remaining counts down to the next phase change")
    func secondsRemaining() {
        #expect(abs(GuidedBreathingPacer.secondsRemainingInPhase(atElapsed: 0) - 5.5) < 1e-9)
        #expect(abs(GuidedBreathingPacer.secondsRemainingInPhase(atElapsed: 2.75) - 2.75) < 1e-9)
        #expect(abs(GuidedBreathingPacer.secondsRemainingInPhase(atElapsed: 6) - 5.0) < 1e-9)
    }

    @Test("Completed cycles count full 11-second breaths")
    func completedCycles() {
        #expect(GuidedBreathingPacer.completedCycles(atElapsed: 0) == 0)
        #expect(GuidedBreathingPacer.completedCycles(atElapsed: 10.9) == 0)
        #expect(GuidedBreathingPacer.completedCycles(atElapsed: 11) == 1)
        #expect(GuidedBreathingPacer.completedCycles(atElapsed: 180) == 16)
    }

    @Test("Negative elapsed time clamps to the start of the first inhale")
    func negativeElapsedClamps() {
        #expect(GuidedBreathingPacer.phase(atElapsed: -3) == .inhale)
        #expect(GuidedBreathingPacer.phaseProgress(atElapsed: -3) == 0)
        #expect(GuidedBreathingPacer.completedCycles(atElapsed: -3) == 0)
    }

    @Test("Session completes at its target duration and offers 1, 2, and 3 minute choices")
    func completionAndDurations() {
        #expect(!GuidedBreathingPacer.isComplete(atElapsed: 59.9, targetSeconds: 60))
        #expect(GuidedBreathingPacer.isComplete(atElapsed: 60, targetSeconds: 60))
        #expect(GuidedBreathingPacer.durationOptionsMinutes == [1, 2, 3])
    }
}
