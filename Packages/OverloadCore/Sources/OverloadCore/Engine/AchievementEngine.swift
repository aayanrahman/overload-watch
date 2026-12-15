import Foundation

/// Evaluates player state against data-driven `AchievementDefinition` rules.
public enum AchievementEngine {
    /// Returns any newly unlocked achievements (and records them on `state`).
    public static func evaluateNewUnlocks(
        state: inout PlayerState,
        at now: Date,
        config: OverloadConfig
    ) -> [AchievementDefinition] {
        let alreadyUnlocked = state.unlockedAchievementIDs
        var newlyUnlocked: [AchievementDefinition] = []

        for definition in config.achievements where !alreadyUnlocked.contains(definition.id) {
            if isSatisfied(definition.criteria, state: state) {
                state.unlockedAchievements.append(
                    UnlockedAchievement(id: definition.id, unlockedAt: now)
                )
                newlyUnlocked.append(definition)
            }
        }

        return newlyUnlocked
    }

    public static func isSatisfied(_ criteria: AchievementCriteria, state: PlayerState) -> Bool {
        switch criteria {
        case .workoutsCompleted(let count):
            state.totalWorkoutsCompleted >= count
        case .ringsClosed(let count):
            state.totalRingsClosed >= count
        case .windowsCompleted(let count):
            state.totalWindowsCompleted >= count
        case .windowStreak(let count):
            state.streak.longestWindowStreak >= count
        case .statLevel(let stat, let level):
            state.progress(for: stat).level >= level
        case .playerLevel(let level):
            state.playerLevel >= level
        case .activityCount(let activity, let count):
            (state.activityCounts[activity] ?? 0) >= count
        case .overloadFactorReached(let factor):
            state.stats.values.contains { $0.overloadFactor + 1e-9 >= factor }
        case .allActivitiesSampled:
            ActivityType.allCases.allSatisfy { (state.activityCounts[$0] ?? 0) >= 1 }
        }
    }
}
