import Foundation
import Testing
@testable import OverloadCore

@Suite("Window opening schedule for notifications")
struct WindowOpeningScheduleTests {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)
    private let config = FilmingDemoScript.config()

    private func lockedInStrengthState() -> PlayerState {
        let engine = OverloadEngine(config: config)
        var state = PlayerState.fresh(config: config, at: start)
        for (offset, exercise) in [(3.0, StrengthExercise.benchPress), (7, .latPulldown), (11, .squat)] {
            let at = start.addingTimeInterval(offset)
            _ = engine.logStrengthSet(FilmingDemoScript.strengthRecord(for: exercise, at: at), to: &state, at: at)
        }
        return state
    }

    @Test("A locked-in window reports when it reopens")
    func lockedInWindowReportsReopen() {
        let state = lockedInStrengthState()
        let window = state.window(for: .strength)!
        let openings = WindowOpeningSchedule.upcomingOpenings(in: state, after: start.addingTimeInterval(20))

        #expect(openings.contains(UpcomingWindowOpening(stat: .strength, opensAt: window.cooldownEndsAt)))
    }

    @Test("Open windows and cooldowns that already ended produce no openings")
    func openAndExpiredWindowsAreSkipped() {
        let fresh = PlayerState.fresh(config: config, at: start)
        #expect(WindowOpeningSchedule.upcomingOpenings(in: fresh, after: start).isEmpty)

        let state = lockedInStrengthState()
        let afterCooldown = state.window(for: .strength)!.cooldownEndsAt.addingTimeInterval(1)
        #expect(WindowOpeningSchedule.upcomingOpenings(in: state, after: afterCooldown).isEmpty)
    }
}
