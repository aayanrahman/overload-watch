import Foundation
import Testing
@testable import OverloadCore

@Suite("Streaks, Achievements & Data-Driven Config")
struct StreaksAchievementsAndConfigTests {
    private let baseDate = Date(timeIntervalSince1970: 1_760_000_000)

    @Test("Window streak boosts XP multiplier up to configured cap")
    func streakMultiplierRespectsCap() {
        let config = StreakConfig(xpBonusPerWindowStreak: 0.10, maxStreakXPBonus: 0.50)
        #expect(config.xpMultiplier(forWindowStreak: 0) == 1.0)
        #expect(abs(config.xpMultiplier(forWindowStreak: 3) - 1.30) < 1e-9)
        #expect(abs(config.xpMultiplier(forWindowStreak: 10) - 1.50) < 1e-9)
    }

    @Test("Completing a full window unlocks First Rep, Ring Closer, and Full Sweep achievements")
    func unlocksCoreAchievements() {
        let engine = OverloadEngine()
        var state = PlayerState.fresh(config: .default, at: baseDate)

        let workout = WorkoutRecord(
            activity: .boxing,
            startedAt: baseDate,
            endedAt: baseDate.addingTimeInterval(60 * 60),
            activeCalories: 750,
            averageHeartRate: 170
        )
        let summary = engine.applyWorkout(workout, to: &state, at: workout.endedAt)
        let ids = Set(summary.newlyUnlockedAchievements.map(\.id))

        #expect(ids.contains("first_blood"))
        #expect(ids.contains("first_ring"))
        #expect(ids.contains("full_sweep"))
        #expect(state.unlockedAchievementIDs.isSuperset(of: ids))
    }

    @Test("Sampling all six activities unlocks Hybrid Athlete achievement")
    func unlocksHybridAthleteAchievement() {
        let engine = OverloadEngine()
        var state = PlayerState.fresh(config: .default, at: baseDate)

        var cursor = baseDate
        for activity in ActivityType.allCases {
            let workout = WorkoutRecord(
                activity: activity,
                startedAt: cursor,
                endedAt: cursor.addingTimeInterval(12 * 60),
                activeCalories: 100
            )
            _ = engine.applyWorkout(workout, to: &state, at: workout.endedAt)
            cursor = cursor.addingTimeInterval(20 * 60)
        }

        #expect(state.unlockedAchievementIDs.contains("all_rounder"))
    }

    @Test("Daily streak increments on consecutive UTC days and resets after a gap")
    func dailyStreakTracksConsecutiveDays() {
        let engine = OverloadEngine()
        var state = PlayerState.fresh(config: .default, at: baseDate)

        let day1 = baseDate
        let day2 = baseDate.addingTimeInterval(86_400)
        let day5 = baseDate.addingTimeInterval(4 * 86_400)

        for date in [day1, day2] {
            let w = WorkoutRecord(
                activity: .walking,
                startedAt: date,
                endedAt: date.addingTimeInterval(15 * 60),
                activeCalories: 80
            )
            _ = engine.applyWorkout(w, to: &state, at: w.endedAt)
        }
        #expect(state.streak.currentDailyStreak == 2)
        #expect(state.streak.longestDailyStreak == 2)

        let afterGap = WorkoutRecord(
            activity: .walking,
            startedAt: day5,
            endedAt: day5.addingTimeInterval(15 * 60),
            activeCalories: 80
        )
        _ = engine.applyWorkout(afterGap, to: &state, at: afterGap.endedAt)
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

    @Test("PlayerState round-trips through JSON for WatchConnectivity sync")
    func playerStateRoundTripsJSON() throws {
        let engine = OverloadEngine()
        var state = PlayerState.fresh(config: .default, at: baseDate)
        let workout = WorkoutRecord(
            healthKitUUID: UUID(),
            activity: .cycling,
            startedAt: baseDate,
            endedAt: baseDate.addingTimeInterval(25 * 60),
            activeCalories: 280,
            distanceMeters: 9_000,
            averageHeartRate: 155
        )
        _ = engine.applyWorkout(workout, to: &state, at: workout.endedAt)

        let encoded = try JSONEncoder().encode(state)
        let decoded = try JSONDecoder().decode(PlayerState.self, from: encoded)
        #expect(decoded == state)
    }

    @Test("Custom window goal templates allow data-driven retuning of circle targets")
    func customGoalTemplatesRetuneCircles() {
        let customSchedule = WindowScheduleConfig(
            windowDurationSeconds: 7200,
            cooldownAfterCompletionSeconds: 3600,
            goalTemplates: [
                WindowGoalTemplate(id: "sprint_ring", stat: .cardio, title: "Sprint", baseTargetPoints: 60),
                WindowGoalTemplate(id: "iron_ring", stat: .strength, title: "Iron", baseTargetPoints: 80),
            ]
        )
        let config = OverloadConfig(
            statLevelCurve: OverloadConfig.default.statLevelCurve,
            playerLevelCurve: OverloadConfig.default.playerLevelCurve,
            ranks: OverloadConfig.defaultRanks,
            activityProfiles: OverloadConfig.defaultActivityProfiles,
            windowSchedule: customSchedule,
            progressiveOverload: OverloadConfig.default.progressiveOverload,
            decay: OverloadConfig.default.decay,
            streak: OverloadConfig.default.streak,
            achievements: OverloadConfig.defaultAchievements
        )
        let state = PlayerState.fresh(config: config, at: baseDate)
        #expect(state.currentWindow?.goals.count == 2)
        #expect(state.currentWindow?.goals.first?.id == "sprint_ring")
        #expect(state.currentWindow?.goals.first?.targetPoints == 60)
        #expect(state.currentWindow?.goals.last?.title == "Iron")
    }
}
