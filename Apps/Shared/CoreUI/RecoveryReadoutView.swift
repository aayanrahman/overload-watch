import OverloadCore
import SwiftUI

/// Compact or full-size Recovery readout showing Resting HR & HRV (SDNN) vs 14-day baselines
/// (plus optional respiratory rate & sleep) on the Focus detail screen.
public struct RecoveryReadoutView: View {
    public let snapshot: RecoverySnapshot?
    public let dailyBonusEarnedToday: Bool
    public let compact: Bool

    public init(
        snapshot: RecoverySnapshot?,
        dailyBonusEarnedToday: Bool,
        compact: Bool = true
    ) {
        self.snapshot = snapshot
        self.dailyBonusEarnedToday = dailyBonusEarnedToday
        self.compact = compact
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: compact ? 5 : 8) {
            HStack(spacing: 4) {
                Image(systemName: "waveform.path.ecg")
                    .font(.system(size: compact ? 10 : 12, weight: .semibold))
                    .foregroundStyle(OverloadTheme.focus)
                Text("Recovery")
                    .font(.system(compact ? .caption2 : .subheadline, weight: .semibold))
                    .foregroundStyle(OverloadTheme.textPrimary)
                Spacer()
                if dailyBonusEarnedToday {
                    Text("+BONUS")
                        .font(.system(size: compact ? 8 : 10, weight: .bold, design: .rounded))
                        .foregroundStyle(OverloadTheme.healthy)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(OverloadTheme.healthy.opacity(0.16), in: Capsule())
                }
            }

            if let snapshot, (snapshot.restingHeartRateBPM != nil || snapshot.hrvSDNNMilliseconds != nil) {
                HStack(spacing: compact ? 6 : 10) {
                    metricBox(
                        label: "Resting HR",
                        value: snapshot.restingHeartRateBPM.map { "\(Int($0.rounded())) bpm" } ?? "--",
                        delta: formatRHRDelta(snapshot),
                        positive: snapshot.qualifiesForRestingHRBonus
                    )
                    metricBox(
                        label: "HRV (SDNN)",
                        value: snapshot.hrvSDNNMilliseconds.map { "\(Int($0.rounded())) ms" } ?? "--",
                        delta: formatHRVDelta(snapshot),
                        positive: snapshot.qualifiesForHRVBonus
                    )
                }

                if snapshot.respiratoryRateBrPM != nil || snapshot.sleepHoursLastNight != nil {
                    HStack(spacing: compact ? 6 : 12) {
                        if let resp = snapshot.respiratoryRateBrPM {
                            Text(String(format: "Resp %.1f/m", resp))
                                .font(.system(size: compact ? 9 : 11, design: .rounded))
                                .foregroundStyle(OverloadTheme.textMuted)
                                .monospacedDigit()
                        }
                        if let sleep = snapshot.sleepHoursLastNight {
                            Text(String(format: "Sleep %.1fh", sleep))
                                .font(.system(size: compact ? 9 : 11, design: .rounded))
                                .foregroundStyle(OverloadTheme.textMuted)
                                .monospacedDigit()
                        }
                        Spacer()
                    }
                }
            } else {
                Text("Sync Apple Health to compare resting HR & HRV against your 14-day baseline.")
                    .font(.system(size: compact ? 9 : 12))
                    .foregroundStyle(OverloadTheme.textMuted)
            }
        }
        .padding(compact ? 8 : 14)
        .background(OverloadTheme.focusWash, in: RoundedRectangle(cornerRadius: compact ? 10 : 14))
        .overlay(
            RoundedRectangle(cornerRadius: compact ? 10 : 14)
                .strokeBorder(OverloadTheme.focus.opacity(0.28), lineWidth: 1)
        )
    }

    private func metricBox(label: String, value: String, delta: String, positive: Bool) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label)
                .font(.system(size: compact ? 8 : 11, weight: .medium))
                .foregroundStyle(OverloadTheme.textMuted)
            Text(value)
                .font(.system(compact ? .caption2 : .subheadline, design: .rounded, weight: .bold))
                .foregroundStyle(OverloadTheme.textPrimary)
                .monospacedDigit()
            Text(delta)
                .font(.system(size: compact ? 8 : 11, weight: .semibold, design: .rounded))
                .foregroundStyle(positive ? OverloadTheme.healthy : OverloadTheme.textSecondary)
                .monospacedDigit()
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(compact ? 6 : 10)
        .background(OverloadTheme.surface.opacity(0.75), in: RoundedRectangle(cornerRadius: compact ? 8 : 10))
    }

    private func formatRHRDelta(_ s: RecoverySnapshot) -> String {
        guard let delta = s.restingHRDeltaBPM, let base = s.restingHeartRateBaselineBPM else {
            return "14d baseline"
        }
        let rounded = Int(delta.rounded())
        let sign = rounded > 0 ? "+" : ""
        return "\(sign)\(rounded) vs \(Int(base.rounded()))"
    }

    private func formatHRVDelta(_ s: RecoverySnapshot) -> String {
        guard let delta = s.hrvDeltaMilliseconds, let base = s.hrvBaselineMilliseconds else {
            return "14d baseline"
        }
        let rounded = Int(delta.rounded())
        let sign = rounded > 0 ? "+" : ""
        return "\(sign)\(rounded) vs \(Int(base.rounded()))"
    }
}
