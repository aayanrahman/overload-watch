import Foundation
import Testing
@testable import OverloadCore

@Suite("Window closing warning, partial-progress reset, and missed-window decay")
struct WindowClosingAndResetTests {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)
    private let config = FilmingDemoScript.config()

    private func partialStrengthState() -> (engine: OverloadEngine, state: PlayerState) {
        let engine = OverloadEngine(config: config)
        var state = PlayerState.fresh(config: config, at: start)
        let at = start.addingTimeInterval(3)
        _ = engine.logStrengthSet(FilmingDemoScript.strengthRecord(for: .benchPress, at: at), to: &state, at: at)
        return (engine, state)
    }

    private func warningThreshold(for state: PlayerState) -> Date {
        state.window(for: .strength)!.expiresAt.addingTimeInterval(-config.windowSchedule.closingWarningSeconds)
    }

    @Test("Closing warning fires exactly once when a partly filled window enters the threshold")
    func warningFiresOnceAtThreshold() {
        let (engine, initial) = partialStrengthState()
        var state = initial
        let threshold = warningThreshold(for: state)

        let early = engine.refresh(state: &state, at: threshold.addingTimeInterval(-1))
        #expect(!early.closingSoonStats.contains(.strength))

        let first = engine.refresh(state: &state, at: threshold.addingTimeInterval(1))
        #expect(first.closingSoonStats == [.strength])
        #expect(FeedbackMapper.event(for: first) == .windowClosingWarning)

        let second = engine.refresh(state: &state, at: threshold.addingTimeInterval(20))
        #expect(second.closingSoonStats.isEmpty)
        #expect(FeedbackMapper.event(for: second) != .windowClosingWarning)
    }

    @Test("Closing warning is skipped for a window with no partial progress")
    func noWarningWithoutPartialProgress() {
        let engine = OverloadEngine(config: config)
        var state = PlayerState.fresh(config: config, at: start)
        let threshold = warningThreshold(for: state)

        let report = engine.refresh(state: &state, at: threshold.addingTimeInterval(1))
        #expect(report.closingSoonStats.isEmpty)
    }

    @Test("Expiry before lock-in resets partial progress to zero and counts a missed window")
    func expiryResetsPartialProgress() {
        let (engine, initial) = partialStrengthState()
        var state = initial
        let before = state.window(for: .strength)!
        #expect(before.sessionProgress > 0)

        let report = engine.refresh(state: &state, at: before.expiresAt.addingTimeInterval(1))

        #expect(report.abandonedUnbankedStats.contains(.strength))
        #expect(report.missedWindows.contains { $0.stat == .strength && $0.finalState == .missed })
        let after = state.window(for: .strength)!
        #expect(after.state == .missed)
        #expect(after.sessionProgress == 0)
        #expect(after.lockedStartProgress == before.lockedStartProgress)
        #expect(state.windowHistory.last?.finalState == .missed)
        #expect(FeedbackMapper.event(for: report) == .equipmentLockedOrResting)
    }

    @Test("Missed window accounts toward decay and drops a level when the threshold is met")
    func missedWindowDecayAccounting() {
        let (engine, initial) = partialStrengthState()
        var state = initial
        state.stats[.strength] = StatProgress(
            stat: .strength,
            level: 2,
            maxLevel: config.defaultMaxStatLevel,
            lockedLevelProgress: 0.2
        )
        let expiresAt = state.window(for: .strength)!.expiresAt

        let report = engine.refresh(state: &state, at: expiresAt.addingTimeInterval(1))

        #expect(state.progress(for: .strength).consecutiveMissedWindows == 1)
        #expect(state.streak.currentWindowStreak == 0)
        let outcome = report.decayOutcomes.first { $0.stat == .strength }
        #expect(outcome != nil)
        #expect(report.missedWindows.first?.lostLevel == (outcome?.didLoseLevel ?? false))
        let progress = state.progress(for: .strength)
        #expect(progress.level < 2 || progress.lockedLevelProgress < 0.2)
    }

    @Test("A locked-in window never resets and never triggers the closing warning")
    func noResetAfterLockIn() {
        let engine = OverloadEngine(config: config)
        var state = PlayerState.fresh(config: config, at: start)
        var lockedIn = false
        for (offset, exercise) in [(3.0, StrengthExercise.benchPress), (7, .latPulldown), (11, .squat)] {
            let at = start.addingTimeInterval(offset)
            if case .logged(_, _, _, let locked, _, _) = engine.logStrengthSet(
                FilmingDemoScript.strengthRecord(for: exercise, at: at),
                to: &state,
                at: at
            ) {
                lockedIn = locked
            }
        }
        #expect(lockedIn)
        let expiresAt = state.window(for: .strength)!.expiresAt
        let progressAfterLock = state.progress(for: .strength).lockedLevelProgress

        let threshold = expiresAt.addingTimeInterval(-config.windowSchedule.closingWarningSeconds)
        let nearEnd = engine.refresh(state: &state, at: threshold.addingTimeInterval(1))
        #expect(!nearEnd.closingSoonStats.contains(.strength))

        let afterExpiry = engine.refresh(state: &state, at: expiresAt.addingTimeInterval(1))
        #expect(afterExpiry.missedWindows.isEmpty)
        #expect(afterExpiry.abandonedUnbankedStats.isEmpty)
        #expect(state.progress(for: .strength).lockedLevelProgress == progressAfterLock)
        #expect(state.progress(for: .strength).consecutiveMissedWindows == 0)
        #expect(state.windowHistory.contains { $0.stat == .strength && $0.finalState == .completed })
        #expect(!state.windowHistory.contains { $0.stat == .strength && $0.finalState == .missed })
    }

    @Test("Missed-window demo scene warns once and resets the partial window on expiry")
    func missedWindowDemoScene() {
        let engine = OverloadEngine(config: config)
        var state = FilmingDemoScript.freshState(at: start, config: config)
        var warnings = 0
        var missed = 0

        for step in FilmingDemoScript.timeline(for: .missedWindow) {
            let now = start.addingTimeInterval(step.offset)
            switch step.action {
            case .openWindows, .refreshWindows:
                let report = engine.refresh(state: &state, at: now)
                warnings += report.closingSoonStats.count
                missed += report.missedWindows.count
            case .strengthSet(let exercise):
                _ = engine.logStrengthSet(FilmingDemoScript.strengthRecord(for: exercise, at: now), to: &state, at: now)
            case .workout:
                break
            }
        }

        #expect(warnings == 1)
        #expect(missed == 1)
        #expect(state.window(for: .strength)?.sessionProgress == 0)
        #expect(FilmingDemoScript.totalDuration(for: .missedWindow) > 76)
    }
}
