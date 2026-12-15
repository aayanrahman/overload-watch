import Foundation
import Testing
@testable import OverloadCore

@Suite("Streaks, Achievements & Data-Driven Config Serialization")
struct StreaksAchievementsAndConfigTests {
    private let baseDate = Date(timeIntervalSince1970: 1_760_000_000)

    @Test("Window streak boosts XP multiplier up to configured cap")
    func streakMultiplierRespectsCap() {
        let config = StreakConfig(xpBonusPerWindowStreak: 0.10, maxStreakXPBonus: 0.50)
        #expect(config.xpMultiplier(forWindowStreak: 0) == 1.0)
        #expect(abs(config.xpMultiplier(forWindowStreak: 3) - 1.30) < 1e-9)
        #expect(abs(config.xpMultiplier(forWindowStreak: 9) - 1.50) < 1e-9)
    }

    @Test("Locking in a window unlocks First Session and Locked In achievements")
    func unlocksCoreAchievements() {
        let engine = OverloadEngine()
        var state = PlayerState.fresh(config: .default, at: baseDate)

        let run = WorkoutRecord(
            activity: .running,
            startedAt: baseDate,
            endedAt: baseDate.addingTimeInterval(26 * 60),
            activeCalories: 320,
            averageHeartRate: 162
        )
        let summary = engine.applyWorkout(run, to: &state, at: run.endedAt)
        let ids = Set(summary.newlyUnlockedAchievements.map(\.id))
        #expect(ids.contains("first_session"))
        #expect(ids.contains("first_lock_in"))
    }

    @Test("Daily streak increments on consecutive UTC days and resets after a gap")
    func dailyStreakTracksConsecutiveDays() {
        let engine = OverloadEngine()
        var state = PlayerState.fresh(config: .default, at: baseDate)

        for dayOffset in [0, 1] {
            let start = baseDate.addingTimeInterval(Double(dayOffset) * 86_400)
            let session = WorkoutRecord(
                activity: .meditation,
                startedAt: start,
                endedAt: start.addingTimeInterval(10 * 60)
            )
            _ = engine.applyWorkout(session, to: &state, at: session.endedAt)
        }
        #expect(state.streak.currentDailyStreak == 2)
        #expect(state.streak.longestDailyStreak == 2)

        let afterGap = baseDate.addingTimeInterval(4 * 86_400)
        let gapSession = WorkoutRecord(
            activity: .meditation,
            startedAt: afterGap,
            endedAt: afterGap.addingTimeInterval(10 * 60)
        )
        _ = engine.applyWorkout(gapSession, to: &state, at: gapSession.endedAt)
        #expect(state.streak.currentDailyStreak == 1)
        #expect(state.streak.longestDailyStreak == 2)
    }

    @Test("OverloadConfig round-trips cleanly through JSON for data-driven retuning")
    func configRoundTripsJSON() throws {
        let original = OverloadConfig.default
        let data = try original.encodeJSON()
        let decoded = try OverloadConfig.decodeJSON(data)
        #expect(decoded == original)
    }

    @Test("PlayerState round-trips cleanly through JSON for SwiftData & WatchConnectivity")
    func playerStateRoundTripsJSON() throws {
        let engine = OverloadEngine()
        var state = PlayerState.fresh(config: .default, at: baseDate)
        let set = StrengthSetRecord(exercise: .benchPress, sets: 3, reps: 8, weightKg: 60, loggedAt: baseDate)
        _ = engine.logStrengthSet(set, to: &state, at: baseDate)

        let encoded = try JSONEncoder().encode(state)
        let decoded = try JSONDecoder().decode(PlayerState.self, from: encoded)
        #expect(decoded == state)
    }
}
