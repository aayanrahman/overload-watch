import Foundation
import Testing
@testable import OverloadCore

private struct DemoRunResult {
    var strengthLockOffsets: [TimeInterval] = []
    var cardioLockCount = 0
    var openWindowEvents = 0
    var lockEvents = 0
    var sessionCompleteEvents = 0
    var ringClosedEvents = 0
    var levelUpEvents = 0
    var ringCloseSequences: [[ScheduledFeedbackCue]] = []
    var strengthLevelBefore = 0
    var strengthLevelAfter = 0
    var focusXPGained = 0.0
    var cardioProgressAfterFirstSegment = 0.0
    var cardioLockedAfterFirstSegment = true
    var missedWindows = 0
    var healthKitIdentifiersUsed = 0
    var strengthWindowActiveAtEachOpenCue = true
}

private func runScene(startingAt start: Date = Date(timeIntervalSince1970: 1_800_000_000)) -> DemoRunResult {
    let config = FilmingDemoScript.config()
    let engine = OverloadEngine(config: config)
    var state = FilmingDemoScript.freshState(at: start, config: config)
    var result = DemoRunResult()
    result.strengthLevelBefore = state.progress(for: .strength).level
    var cardioSegmentsSeen = 0

    for step in FilmingDemoScript.steps {
        let now = start.addingTimeInterval(step.offset)
        switch step.action {
        case .refreshWindows:
            _ = engine.refresh(state: &state, at: now)

        case .openWindows:
            let report = engine.refresh(state: &state, at: now)
            if FeedbackMapper.event(for: report) == .windowOpened { result.openWindowEvents += 1 }
            if state.windows[.strength]?.state.isActiveForTraining != true {
                result.strengthWindowActiveAtEachOpenCue = false
            }

        case .strengthSet(let exercise):
            let record = FilmingDemoScript.strengthRecord(for: exercise, at: now)
            let outcome = engine.logStrengthSet(record, to: &state, at: now)
            if case .logged(_, _, _, let locked, _, _) = outcome, locked {
                result.strengthLockOffsets.append(step.offset)
                let events = FeedbackMapper.events(for: outcome)
                if events.contains(.windowLockedIn) || events.contains(.ringClosed) {
                    result.lockEvents += 1
                }
                if events.contains(.ringClosed) {
                    result.ringClosedEvents += 1
                    result.ringCloseSequences.append(FeedbackMapper.sequence(for: outcome))
                }
                if events.contains(.levelUp) {
                    result.levelUpEvents += 1
                }
            }

        case .workout(let activity, let minutes, let calories, let heartRate):
            let record = FilmingDemoScript.workoutRecord(
                activity: activity,
                durationMinutes: minutes,
                activeCalories: calories,
                averageHeartRate: heartRate,
                endingAt: now
            )
            if record.healthKitUUID != nil { result.healthKitIdentifiersUsed += 1 }
            let summary = engine.applyWorkout(record, to: &state, at: now)
            let events = FeedbackMapper.events(for: summary)
            if events.contains(.sessionComplete) {
                result.sessionCompleteEvents += 1
            }
            switch activity.primaryStat {
            case .cardio:
                cardioSegmentsSeen += 1
                if cardioSegmentsSeen == 1 {
                    result.cardioLockedAfterFirstSegment = summary.windowLockedIn
                    result.cardioProgressAfterFirstSegment = state.windows[.cardio]?.sessionProgress ?? 0
                } else if summary.windowLockedIn {
                    result.cardioLockCount += 1
                }
            case .focus:
                result.focusXPGained += summary.totalXPGained
            default:
                break
            }
        }
    }

    result.strengthLevelAfter = state.progress(for: .strength).level
    result.missedWindows = state.windowHistory.filter { $0.finalState == .missed }.count
    return result
}

@Suite("Filming demo scene timing")
struct FilmingDemoScriptTests {
    @Test("Scene runs 60 to 90 seconds with 75-second windows and 10-second cooldowns")
    func timingBounds() {
        #expect((60...90).contains(FilmingDemoScript.duration))
        let config = FilmingDemoScript.config()
        #expect(config.windowSchedule.windowDurationSeconds == 75)
        #expect(config.windowSchedule.cooldownAfterCompletionSeconds == 10)
        #expect(config.windowSchedule.windowProgressCap == OverloadConfig.default.windowSchedule.windowProgressCap)
    }

    @Test("Filming timing leaves production window defaults unchanged")
    func productionDefaultsUnchanged() {
        #expect(OverloadConfig.default.windowSchedule.windowDurationSeconds == 48 * 3600)
        #expect(OverloadConfig.default.windowSchedule.cooldownAfterCompletionSeconds == 24 * 3600)
    }

    @Test("Cues are ordered and fit inside the scene duration")
    func cueOrdering() {
        let offsets = FilmingDemoScript.steps.map(\.offset)
        #expect(offsets == offsets.sorted())
        #expect(offsets.allSatisfy { $0 >= 0 && $0 < FilmingDemoScript.duration })
    }

    @Test("Scene covers Strength, Cardio, and Focus")
    func coverage() {
        let actions = FilmingDemoScript.steps.map(\.action)
        let strengthSets = actions.filter { if case .strengthSet = $0 { true } else { false } }
        let workouts = actions.compactMap { action -> ActivityType? in
            if case .workout(let activity, _, _, _) = action { activity } else { nil }
        }
        #expect(strengthSets.count == 9)
        #expect(workouts.contains { $0.primaryStat == .cardio })
        #expect(workouts.contains { $0.primaryStat == .focus })
    }

    @Test("Scene locks three Strength windows, sequences ringClosed->levelUp, and fires sessionComplete on Cardio")
    func sceneOutcome() {
        let run = runScene()
        #expect(run.strengthLockOffsets.count == 3)
        #expect(run.lockEvents == 3)
        #expect(run.sessionCompleteEvents == 1)
        #expect(run.ringClosedEvents == 1)
        #expect(run.levelUpEvents == 1)
        #expect(run.ringCloseSequences.count == 1)
        if let seq = run.ringCloseSequences.first {
            #expect(seq.map(\.cue.event) == [.ringClosed, .levelUp])
            #expect(seq[0].delaySeconds == 0)
            #expect(seq[1].delaySeconds >= 0.5)
        }
        #expect(run.strengthLevelAfter == run.strengthLevelBefore + 1)
        #expect(run.cardioLockedAfterFirstSegment == false)
        #expect(run.cardioProgressAfterFirstSegment > 0)
        #expect(run.cardioLockCount == 1)
        #expect(run.focusXPGained > 0)
        #expect(run.missedWindows == 0)
    }

    @Test("Each window opens on its cue and every open cue lands after the previous cooldown")
    func windowCueTiming() {
        let run = runScene()
        #expect(run.strengthWindowActiveAtEachOpenCue)
        #expect(run.openWindowEvents == 3)

        let cooldown = FilmingDemoScript.cooldownSeconds
        let openOffsets = FilmingDemoScript.steps.filter { $0.action == .openWindows }.map(\.offset)
        for lockOffset in run.strengthLockOffsets.dropLast() {
            #expect(openOffsets.contains { $0 >= lockOffset + cooldown && $0 < lockOffset + cooldown + 2 })
        }
    }

    @Test("Retakes produce the same result")
    func retakesAreConsistent() {
        let first = runScene()
        let second = runScene(startingAt: Date(timeIntervalSince1970: 1_900_000_000))
        #expect(first.strengthLockOffsets == second.strengthLockOffsets)
        #expect(first.strengthLevelAfter == second.strengthLevelAfter)
        #expect(first.cardioLockCount == second.cardioLockCount)
        #expect(first.focusXPGained == second.focusXPGained)
    }

    @Test("Scene workouts never carry HealthKit identifiers")
    func noHealthKitIdentifiers() {
        #expect(runScene().healthKitIdentifiersUsed == 0)
    }
}
