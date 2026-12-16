import Foundation
import Testing
@testable import OverloadCore

@Suite("Sound & Haptic Feedback Mapping")
struct FeedbackMapperTests {
    @Test("Every FeedbackEvent maps to a distinct SoundEffectID with valid filename and volume")
    func allEventsMapCleanly() {
        var seenSounds: Set<SoundEffectID> = []

        for event in FeedbackEvent.allCases {
            let cue = FeedbackMapper.cue(for: event)
            #expect(cue.event == event)
            #expect(cue.sound.filename.hasSuffix(".wav"))
            #expect(cue.defaultVolume > 0 && cue.defaultVolume <= 1.0)
            seenSounds.insert(cue.sound)
        }

        #expect(seenSounds.count == FeedbackEvent.allCases.count)
    }

    @Test("Hero white-tick lock-in and level-up cues match watchOS haptic choreography")
    func heroAndLevelUpHaptics() {
        let lockIn = FeedbackMapper.cue(for: .windowLockedIn)
        #expect(lockIn.sound == .windowLockIn)
        #expect(lockIn.primaryHaptic == .success)
        #expect(lockIn.secondaryHaptic == nil)

        let levelUp = FeedbackMapper.cue(for: .levelUp)
        #expect(levelUp.sound == .levelUp)
        #expect(levelUp.primaryHaptic == .success)
        #expect(levelUp.secondaryHaptic == .directionUp)
        #expect(abs(levelUp.secondaryHapticDelaySeconds - 0.18) < 0.001)

        let levelLost = FeedbackMapper.cue(for: .levelLost)
        #expect(levelLost.sound == .levelLost)
        #expect(levelLost.primaryHaptic == .failure)
        #expect(levelLost.secondaryHaptic == .directionDown)
    }

    @Test("StrengthSetOutcome maps logged sets, lock-in, level-up, and locked equipment accurately")
    func strengthSetOutcomeMapping() {
        let tick = StrengthSetOutcome.logged(
            ringProgressDelta: 0.11,
            xpGained: 55,
            overloadMultiplier: 1.05,
            windowLockedIn: false,
            statLeveledUp: nil,
            newlyUnlockedAchievements: []
        )
        #expect(FeedbackMapper.event(for: tick) == .progressTick)

        let lockedIn = StrengthSetOutcome.logged(
            ringProgressDelta: 0.12,
            xpGained: 180,
            overloadMultiplier: 1.1,
            windowLockedIn: true,
            statLeveledUp: nil,
            newlyUnlockedAchievements: []
        )
        #expect(FeedbackMapper.event(for: lockedIn) == .windowLockedIn)

        let leveled = StrengthSetOutcome.logged(
            ringProgressDelta: 0.12,
            xpGained: 240,
            overloadMultiplier: 1.15,
            windowLockedIn: true,
            statLeveledUp: 1...2,
            newlyUnlockedAchievements: []
        )
        #expect(FeedbackMapper.event(for: leveled) == .levelUp)

        #expect(FeedbackMapper.event(for: .exerciseLockedForWindow(.benchPress)) == .equipmentLockedOrResting)
        #expect(FeedbackMapper.event(for: .windowInCooldown) == .equipmentLockedOrResting)
    }

    @Test("WorkoutRewardSummary prioritizes levelUp > windowLockedIn > focusGain > progressTick")
    func workoutSummaryMapping() {
        let now = Date(timeIntervalSince1970: 1_765_000_000)
        let rank = OverloadConfig.default.rank(forLevel: 1)

        func makeSummary(
            activity: ActivityType,
            primaryStat: Stat,
            ringDelta: Double,
            xp: Double,
            windowLockedIn: Bool = false,
            statLevelUp: ClosedRange<Int>? = nil,
            newPlayerLevel: Int = 1,
            wasInsideActiveWindow: Bool = true,
            hitCap: Bool = false
        ) -> WorkoutRewardSummary {
            WorkoutRewardSummary(
                workout: WorkoutRecord(
                    activity: activity,
                    startedAt: now.addingTimeInterval(-1200),
                    endedAt: now
                ),
                primaryStat: primaryStat,
                ringProgressDelta: ringDelta,
                totalXPGained: xp,
                overloadMultiplier: 1.0,
                wasInsideActiveWindow: wasInsideActiveWindow,
                windowLockedIn: windowLockedIn,
                needsFinishToLockIn: false,
                hitActivityWindowCap: hitCap,
                statLevelUp: statLevelUp,
                previousPlayerLevel: 1,
                newPlayerLevel: newPlayerLevel,
                previousRank: rank,
                newRank: rank,
                newlyUnlockedAchievements: [],
                updatedWindow: nil
            )
        }

        let focusSummary = makeSummary(activity: .meditation, primaryStat: .focus, ringDelta: 0.12, xp: 90)
        #expect(FeedbackMapper.event(for: focusSummary) == .focusGain)

        let cardioLockIn = makeSummary(activity: .running, primaryStat: .cardio, ringDelta: 0.333, xp: 240, windowLockedIn: true)
        #expect(FeedbackMapper.event(for: cardioLockIn) == .windowLockedIn)

        let levelUp = makeSummary(activity: .running, primaryStat: .cardio, ringDelta: 0.333, xp: 280, windowLockedIn: true, statLevelUp: 1...2)
        #expect(FeedbackMapper.event(for: levelUp) == .levelUp)

        let partial = makeSummary(activity: .boxing, primaryStat: .cardio, ringDelta: 0.16, xp: 110)
        #expect(FeedbackMapper.event(for: partial) == .progressTick)

        let resting = makeSummary(activity: .running, primaryStat: .cardio, ringDelta: 0, xp: 0, wasInsideActiveWindow: false)
        #expect(FeedbackMapper.event(for: resting) == .equipmentLockedOrResting)
    }

    @Test("WindowRefreshReport prioritizes levelLost > windowClosingWarning > windowOpened")
    func windowRefreshReportMapping() {
        let now = Date(timeIntervalSince1970: 1_765_000_000)
        let dummyWindow = WorkoutWindow(
            stat: .strength,
            index: 2,
            openedAt: now,
            expiresAt: now.addingTimeInterval(48 * 3600),
            cooldownEndsAt: now.addingTimeInterval(72 * 3600)
        )

        let lostDecay = StatDecayOutcome(
            stat: .strength,
            progressLost: 0.3333,
            previousLevel: 2,
            newLevel: 1
        )

        let lostReport = WindowRefreshReport(
            missedWindows: [],
            decayOutcomes: [lostDecay],
            openedWindows: [dummyWindow],
            closingSoonStats: [.cardio],
            abandonedUnbankedStats: []
        )
        #expect(FeedbackMapper.event(for: lostReport) == .levelLost)

        let closingReport = WindowRefreshReport(
            missedWindows: [],
            decayOutcomes: [],
            openedWindows: [dummyWindow],
            closingSoonStats: [.cardio],
            abandonedUnbankedStats: []
        )
        #expect(FeedbackMapper.event(for: closingReport) == .windowClosingWarning)

        let openedReport = WindowRefreshReport(
            missedWindows: [],
            decayOutcomes: [],
            openedWindows: [dummyWindow],
            closingSoonStats: [],
            abandonedUnbankedStats: []
        )
        #expect(FeedbackMapper.event(for: openedReport) == .windowOpened)

        let emptyReport = WindowRefreshReport(
            missedWindows: [],
            decayOutcomes: [],
            openedWindows: [],
            closingSoonStats: [],
            abandonedUnbankedStats: []
        )
        #expect(FeedbackMapper.event(for: emptyReport) == nil)
    }
}
