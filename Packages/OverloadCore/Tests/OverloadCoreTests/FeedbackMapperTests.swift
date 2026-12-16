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
        #expect(FeedbackEvent.allCases.count == 10)
    }

    @Test("Custom WAV playback uses quiet tactile haptics while silent fallback keeps full haptic choreography")
    func quietHapticsWhenCustomSoundPlays() {
        for event in FeedbackEvent.allCases {
            let cue = FeedbackMapper.cue(for: event)

            let withAudio = cue.resolvedHaptics(customSoundPlaying: true)
            #expect(!withAudio.primary.carriesAudibleSystemChime)
            if let secondary = withAudio.secondary {
                #expect(!secondary.carriesAudibleSystemChime)
            }

            let silentFallback = cue.resolvedHaptics(customSoundPlaying: false)
            #expect(silentFallback.primary == cue.primaryHaptic)
            #expect(silentFallback.secondary == cue.secondaryHaptic)
        }

        // Sequenced level-up clears ringClosed's 0.58s shimmer tail with no overlap.
        #expect(FeedbackMapper.ringCloseToLevelUpDelaySeconds >= 0.60)
    }

    @Test("Session complete, full ring close, lock-in, and level-up cues escalate cleanly")
    func escalationAndHaptics() {
        let lockIn = FeedbackMapper.cue(for: .windowLockedIn)
        let session = FeedbackMapper.cue(for: .sessionComplete)
        let ringClosed = FeedbackMapper.cue(for: .ringClosed)
        let levelUp = FeedbackMapper.cue(for: .levelUp)

        #expect(lockIn.sound == .windowLockIn)
        #expect(lockIn.primaryHaptic == .success)
        #expect(lockIn.secondaryHaptic == nil)

        #expect(session.sound == .sessionComplete)
        #expect(session.primaryHaptic == .success)
        #expect(session.secondaryHaptic == .click)
        #expect(abs(session.secondaryHapticDelaySeconds - 0.14) < 0.001)

        // Full ring close is the biggest payoff: distinct sound, strong two-beat haptic, highest volume
        #expect(ringClosed.sound == .ringClosed)
        #expect(ringClosed.sound != lockIn.sound)
        #expect(ringClosed.sound != session.sound)
        #expect(ringClosed.primaryHaptic == .success)
        #expect(ringClosed.secondaryHaptic == .notification)
        #expect(abs(ringClosed.secondaryHapticDelaySeconds - 0.16) < 0.001)
        #expect(ringClosed.defaultVolume > session.defaultVolume)
        #expect(session.defaultVolume > lockIn.defaultVolume)

        #expect(levelUp.sound == .levelUp)
        #expect(levelUp.primaryHaptic == .success)
        #expect(levelUp.secondaryHaptic == .directionUp)
        #expect(abs(levelUp.secondaryHapticDelaySeconds - 0.18) < 0.001)

        let levelLost = FeedbackMapper.cue(for: .levelLost)
        #expect(levelLost.sound == .levelLost)
        #expect(levelLost.primaryHaptic == .failure)
        #expect(levelLost.secondaryHaptic == .directionDown)
    }

    @Test("StrengthSetOutcome sequences ringClosed then levelUp on 3rd-cycle ring close")
    func strengthSetOutcomeMapping() {
        let tick = StrengthSetOutcome.logged(
            ringProgressDelta: 0.11,
            xpGained: 55,
            overloadMultiplier: 1.05,
            windowLockedIn: false,
            statLeveledUp: nil,
            newlyUnlockedAchievements: []
        )
        #expect(FeedbackMapper.events(for: tick) == [.progressTick])
        #expect(FeedbackMapper.event(for: tick) == .progressTick)

        let lockedIn = StrengthSetOutcome.logged(
            ringProgressDelta: 0.12,
            xpGained: 180,
            overloadMultiplier: 1.1,
            windowLockedIn: true,
            statLeveledUp: nil,
            newlyUnlockedAchievements: []
        )
        #expect(FeedbackMapper.events(for: lockedIn) == [.windowLockedIn])
        #expect(FeedbackMapper.event(for: lockedIn) == .windowLockedIn)

        let closedAndLeveled = StrengthSetOutcome.logged(
            ringProgressDelta: 0.12,
            xpGained: 240,
            overloadMultiplier: 1.15,
            windowLockedIn: true,
            statLeveledUp: 1...2,
            newlyUnlockedAchievements: []
        )
        #expect(FeedbackMapper.events(for: closedAndLeveled) == [.ringClosed, .levelUp])
        let seq = FeedbackMapper.sequence(for: closedAndLeveled)
        #expect(seq.count == 2)
        #expect(seq[0].cue.event == .ringClosed)
        #expect(seq[0].delaySeconds == 0)
        #expect(seq[1].cue.event == .levelUp)
        #expect(abs(seq[1].delaySeconds - FeedbackMapper.ringCloseToLevelUpDelaySeconds) < 0.001)
        #expect(seq[1].delaySeconds >= 0.5)

        #expect(FeedbackMapper.event(for: .exerciseLockedForWindow(.benchPress)) == .equipmentLockedOrResting)
        #expect(FeedbackMapper.event(for: .windowInCooldown) == .equipmentLockedOrResting)
    }

    @Test("WorkoutRewardSummary maps 1/3 sessionComplete, 3/3 ringClosed->levelUp sequence, focus, and partial ticks")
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

        // Cycle 1/3 or 2/3 Cardio auto-credit or Strength session end -> sessionComplete
        let cardioCycle = makeSummary(activity: .running, primaryStat: .cardio, ringDelta: 0.333, xp: 240, windowLockedIn: true)
        #expect(FeedbackMapper.events(for: cardioCycle) == [.sessionComplete])
        #expect(FeedbackMapper.sequence(for: cardioCycle).map(\.delaySeconds) == [0])

        // Cycle 1/3 or 2/3 that also bumps overall player level -> sessionComplete then sequenced levelUp
        let cyclePlusPlayerLevel = makeSummary(
            activity: .running,
            primaryStat: .cardio,
            ringDelta: 0.333,
            xp: 260,
            windowLockedIn: true,
            newPlayerLevel: 2
        )
        #expect(FeedbackMapper.events(for: cyclePlusPlayerLevel) == [.sessionComplete, .levelUp])
        let cycleSeq = FeedbackMapper.sequence(for: cyclePlusPlayerLevel)
        #expect(cycleSeq.count == 2)
        #expect(cycleSeq[0].delaySeconds == 0)
        #expect(abs(cycleSeq[1].delaySeconds - FeedbackMapper.sessionCompleteToLevelUpDelaySeconds) < 0.001)

        // Cycle 3/3 full ring close -> ringClosed followed by sequenced levelUp (no overlap)
        let fullRingClose = makeSummary(
            activity: .running,
            primaryStat: .cardio,
            ringDelta: 0.333,
            xp: 280,
            windowLockedIn: true,
            statLevelUp: 1...2
        )
        #expect(FeedbackMapper.events(for: fullRingClose) == [.ringClosed, .levelUp])
        let closeSeq = FeedbackMapper.sequence(for: fullRingClose)
        #expect(closeSeq.count == 2)
        #expect(closeSeq[0].cue.sound == .ringClosed)
        #expect(closeSeq[0].delaySeconds == 0)
        #expect(closeSeq[1].cue.sound == .levelUp)
        #expect(abs(closeSeq[1].delaySeconds - FeedbackMapper.ringCloseToLevelUpDelaySeconds) < 0.001)

        // Focus progress vs Focus full ring close
        let focusSummary = makeSummary(activity: .meditation, primaryStat: .focus, ringDelta: 0.12, xp: 90)
        #expect(FeedbackMapper.events(for: focusSummary) == [.focusGain])

        let focusRingClose = makeSummary(
            activity: .meditation,
            primaryStat: .focus,
            ringDelta: 0.12,
            xp: 120,
            statLevelUp: 1...2
        )
        #expect(FeedbackMapper.events(for: focusRingClose) == [.ringClosed, .levelUp])

        // Partial cardio & resting
        let partial = makeSummary(activity: .boxing, primaryStat: .cardio, ringDelta: 0.16, xp: 110)
        #expect(FeedbackMapper.events(for: partial) == [.progressTick])

        let resting = makeSummary(activity: .running, primaryStat: .cardio, ringDelta: 0, xp: 0, wasInsideActiveWindow: false)
        #expect(FeedbackMapper.events(for: resting) == [.equipmentLockedOrResting])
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
