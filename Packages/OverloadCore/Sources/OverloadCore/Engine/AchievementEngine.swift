import Foundation

/// Evaluates player state against data-driven `AchievementDefinition` rules.
public enum AchievementEngine {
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
        case .strengthSetsLogged(let count):
            state.totalSetsLogged >= count
        case .allCoreStatsTrained:
            Stat.allCases.allSatisfy { stat in
                let p = state.progress(for: stat)
                return p.level > 1 || p.lockedLevelProgress > 0 || p.totalXP > 0
            }
        }
    }
}
