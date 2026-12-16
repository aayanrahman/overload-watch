import Foundation

/// Recommendation for today's Strength muscle-group split.
public struct SplitSuggestion: Sendable, Equatable {
    public let recommended: MuscleSplit
    /// Splits not trained within the minimum rest window (default 48h).
    public let eligibleSplits: [MuscleSplit]
    /// Splits still inside the 48h rest window mapped to remaining rest seconds.
    public let restingSplits: [MuscleSplit: TimeInterval]
    public let reason: String

    public init(
        recommended: MuscleSplit,
        eligibleSplits: [MuscleSplit],
        restingSplits: [MuscleSplit: TimeInterval],
        reason: String
    ) {
        self.recommended = recommended
        self.eligibleSplits = eligibleSplits
        self.restingSplits = restingSplits
        self.reason = reason
    }

    public func isResting(_ split: MuscleSplit) -> Bool {
        restingSplits[split] != nil
    }
}

/// Pure rotation scheduler for Strength splits (Push -> Pull -> Legs -> Core),
/// avoiding any muscle group trained within the last 48 hours.
public enum SplitRotationEngine {
    public static let defaultMinimumRestSeconds: TimeInterval = 48 * 3600
    public static let rotationOrder: [MuscleSplit] = [.push, .pull, .legs, .core]

    public static func suggestSplit(
        lastTrainedBySplit: [MuscleSplit: Date],
        lastCompletedSplit: MuscleSplit?,
        at now: Date,
        minimumRestSeconds: TimeInterval = defaultMinimumRestSeconds
    ) -> SplitSuggestion {
        var eligible: [MuscleSplit] = []
        var resting: [MuscleSplit: TimeInterval] = [:]

        for split in rotationOrder {
            if let trainedAt = lastTrainedBySplit[split] {
                let elapsed = now.timeIntervalSince(trainedAt)
                if elapsed < minimumRestSeconds {
                    resting[split] = max(0, minimumRestSeconds - elapsed)
                } else {
                    eligible.append(split)
                }
            } else {
                eligible.append(split)
            }
        }

        // Build rotation order starting immediately after the most recently completed split.
        let startIndex: Int
        if let last = lastCompletedSplit, let idx = rotationOrder.firstIndex(of: last) {
            startIndex = (idx + 1) % rotationOrder.count
        } else {
            startIndex = 0
        }

        let rotatedOrder = (0..<rotationOrder.count).map { offset in
            rotationOrder[(startIndex + offset) % rotationOrder.count]
        }

        if let nextEligible = rotatedOrder.first(where: { resting[$0] == nil }) {
            let reason: String
            if let last = lastCompletedSplit {
                reason = "Next after \(last.displayName) · rested 48h+"
            } else {
                reason = "Ready to start your Push / Pull / Legs / Core rotation"
            }
            return SplitSuggestion(
                recommended: nextEligible,
                eligibleSplits: eligible,
                restingSplits: resting,
                reason: reason
            )
        }

        // All four splits were trained within 48h — pick the one trained longest ago.
        let mostRested = rotationOrder.min { lhs, rhs in
            let lDate = lastTrainedBySplit[lhs] ?? .distantPast
            let rDate = lastTrainedBySplit[rhs] ?? .distantPast
            return lDate < rDate
        } ?? .push

        return SplitSuggestion(
            recommended: mostRested,
            eligibleSplits: [],
            restingSplits: resting,
            reason: "All splits trained within 48h · \(mostRested.displayName) is most rested"
        )
    }
}
