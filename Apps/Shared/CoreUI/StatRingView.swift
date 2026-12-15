import OverloadCore
import SwiftUI

/// Full 360° clockwise stat ring faithfully implementing all Overload visual states:
/// - Dark track `#222428`
/// - Translucent ~35% target band covering the next 33.3% (120°) slice for an open/in-progress window
/// - Crisp white `#FFFFFF` radial tick at the end of the target band
/// - Earned arc in stat color while open, turning crisp white `#F2F4F8` when locked in cooldown
/// - Permanent solid lavender arc for Focus (no target band, no tick, no cooldown)
public struct OverloadRingView: View {
    public let stat: Stat
    /// Total earned arc to display (0.0...1.0).
    public let earnedProgress: Double
    /// Start of the translucent 33.3% target band (banked progress when window opened).
    public let targetBandStart: Double
    /// End of the translucent 33.3% target band (where the crisp white radial tick sits).
    public let targetBandEnd: Double
    /// Whether to show the translucent target band and crisp white radial tick (open / in-progress windows).
    public let showsTargetBand: Bool
    /// Whether the earned arc is locked in resting white (`#F2F4F8`) during cooldown.
    public let isLockedWhite: Bool
    public let diameter: CGFloat
    public let lineWidth: CGFloat?

    public init(
        stat: Stat,
        earnedProgress: Double,
        targetBandStart: Double = 0,
        targetBandEnd: Double = 1.0 / 3.0,
        showsTargetBand: Bool = false,
        isLockedWhite: Bool = false,
        diameter: CGFloat = 56,
        lineWidth: CGFloat? = nil
    ) {
        self.stat = stat
        self.earnedProgress = min(max(earnedProgress, 0), 1.0)
        self.targetBandStart = min(max(targetBandStart, 0), 1.0)
        self.targetBandEnd = min(max(targetBandEnd, self.targetBandStart), 1.0)
        self.showsTargetBand = showsTargetBand && stat.hasWorkoutWindow
        self.isLockedWhite = isLockedWhite && stat.hasWorkoutWindow
        self.diameter = diameter
        self.lineWidth = lineWidth
    }

    public init(
        stat: Stat,
        progress: StatProgress,
        window: WorkoutWindow?,
        liveAddedProgress: Double = 0,
        diameter: CGFloat = 56,
        lineWidth: CGFloat? = nil
    ) {
        self.stat = stat
        self.diameter = diameter
        self.lineWidth = lineWidth

        if !stat.hasWorkoutWindow {
            self.earnedProgress = progress.lockedLevelProgress
            self.targetBandStart = 0
            self.targetBandEnd = 0
            self.showsTargetBand = false
            self.isLockedWhite = false
        } else if let window {
            let locked = window.state.showsLockedWhiteRing
            self.isLockedWhite = locked
            self.showsTargetBand = window.state.isActiveForTraining && !progress.isAtMaxLevel
            self.targetBandStart = window.lockedStartProgress
            self.targetBandEnd = window.targetTickProgress
            if locked {
                // If leveling wrapped lockedLevelProgress to 0, show full crisp white ring on completion!
                self.earnedProgress = progress.lockedLevelProgress > 0.001 ? progress.lockedLevelProgress : 1.0
            } else {
                self.earnedProgress = min(1.0, window.lockedStartProgress + window.sessionProgress + max(0, liveAddedProgress))
            }
        } else {
            self.earnedProgress = progress.lockedLevelProgress
            self.targetBandStart = progress.lockedLevelProgress
            self.targetBandEnd = min(1.0, progress.lockedLevelProgress + (1.0 / 3.0))
            self.showsTargetBand = !progress.isAtMaxLevel
            self.isLockedWhite = false
        }
    }

    private var stroke: CGFloat {
        lineWidth ?? max(3.5, diameter * 0.125)
    }

    private var accent: Color {
        OverloadTheme.color(for: stat)
    }

    private var glyphSize: CGFloat {
        max(11, diameter * 0.32)
    }

    public var body: some View {
        let ringRadius = (diameter - stroke) / 2

        ZStack {
            // 1. Dark base track (#222428)
            Circle()
                .stroke(OverloadTheme.ringTrack, lineWidth: stroke)

            // 2. Translucent ~35% target band covering the next 33.3% (120°) slice
            if showsTargetBand && targetBandEnd > targetBandStart {
                Circle()
                    .trim(from: targetBandStart, to: targetBandEnd)
                    .stroke(
                        accent.opacity(0.35),
                        style: StrokeStyle(lineWidth: stroke, lineCap: .butt)
                    )
                    .rotationEffect(.degrees(-90))
            }

            // 3. Earned arc (stat color while open, crisp white #F2F4F8 when locked in cooldown)
            if earnedProgress > 0.001 {
                Circle()
                    .trim(from: 0, to: earnedProgress)
                    .stroke(
                        isLockedWhite ? OverloadTheme.ringLockedWhite : accent,
                        style: StrokeStyle(lineWidth: stroke, lineCap: .butt)
                    )
                    .rotationEffect(.degrees(-90))
                    .animation(.spring(response: 0.45, dampingFraction: 0.82), value: earnedProgress)
                    .animation(.easeInOut(duration: 0.4), value: isLockedWhite)
            }

            // 4. Crisp white radial tick mark at the end of the active window's 33.3% slice
            if showsTargetBand {
                let tickDegrees = targetBandEnd * 360.0 - 90.0
                Capsule()
                    .fill(OverloadTheme.ringTargetTick)
                    .frame(width: stroke + 2.5, height: max(2.0, stroke * 0.28))
                    .offset(x: ringRadius)
                    .rotationEffect(.degrees(tickDegrees))
            }

            // 5. Center stat glyph (Heart / Lightning / Eye)
            Image(systemName: stat.symbolName)
                .font(.system(size: glyphSize, weight: .bold))
                .foregroundStyle(accent)
        }
        .frame(width: diameter, height: diameter)
    }
}

/// Nested sub-card beneath Strength or Cardio showing either:
/// - Tinted `Workout window` + hourglass + draining capsule countdown bar (or closing-soon warning), OR
/// - Neutral gray `Session complete. Rest and recover.` + clock icon (no numeric timer), OR
/// - Missed window banner.
public struct WorkoutWindowSubCardView: View {
    public let stat: Stat
    public let window: WorkoutWindow
    public let now: Date
    public let closingWarningSeconds: TimeInterval
    public let compact: Bool

    public init(
        stat: Stat,
        window: WorkoutWindow,
        now: Date,
        closingWarningSeconds: TimeInterval = 8 * 3600,
        compact: Bool = false
    ) {
        self.stat = stat
        self.window = window
        self.now = now
        self.closingWarningSeconds = closingWarningSeconds
        self.compact = compact
    }

    public var body: some View {
        switch window.state {
        case .open, .inProgress:
            activeWindowCard
        case .completed, .cooldown:
            restingCooldownCard
        case .missed:
            missedWindowCard
        }
    }

    private var activeWindowCard: some View {
        let closingSoon = window.isClosingSoon(at: now, warningThreshold: closingWarningSeconds)
        let fraction = window.openTimeFractionRemaining(at: now)
        let accent = closingSoon ? OverloadTheme.warning : OverloadTheme.color(for: stat)
        let bg = closingSoon ? OverloadTheme.warningWash : OverloadTheme.windowWash(for: stat)

        return VStack(alignment: .leading, spacing: compact ? 5 : 7) {
            HStack(spacing: 6) {
                Text(closingSoon ? "Window closing soon..." : "Workout window")
                    .font(.system(compact ? .caption2 : .footnote, weight: .medium))
                    .foregroundStyle(closingSoon ? OverloadTheme.warning : OverloadTheme.textPrimary)
                    .lineLimit(1)

                Spacer(minLength: 4)

                Image(systemName: "hourglass")
                    .font(.system(size: compact ? 11 : 13, weight: .medium))
                    .foregroundStyle(accent)
            }

            // Draining horizontal capsule countdown bar (drains right-to-left)
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(accent.opacity(0.22))
                    Capsule()
                        .fill(accent)
                        .frame(width: max(4, proxy.size.width * fraction))
                }
            }
            .frame(height: compact ? 4.5 : 5.5)

            if window.state == .inProgress && !window.hasCrossedTargetTick {
                Text("Finish the session to lock in your gains.")
                    .font(.system(size: compact ? 9 : 11, weight: .medium))
                    .foregroundStyle(OverloadTheme.warning)
                    .lineLimit(2)
            }
        }
        .padding(.horizontal, compact ? 9 : 12)
        .padding(.vertical, compact ? 7 : 10)
        .background(bg, in: RoundedRectangle(cornerRadius: compact ? 8 : 10))
    }

    private var restingCooldownCard: some View {
        HStack(spacing: 8) {
            Text("Session complete. Rest and recover.")
                .font(.system(compact ? .caption2 : .footnote, weight: .regular))
                .foregroundStyle(OverloadTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 4)

            Image(systemName: "clock")
                .font(.system(size: compact ? 12 : 14, weight: .medium))
                .foregroundStyle(OverloadTheme.textSecondary)
        }
        .padding(.horizontal, compact ? 9 : 12)
        .padding(.vertical, compact ? 7 : 10)
        .background(OverloadTheme.cooldownSurface, in: RoundedRectangle(cornerRadius: compact ? 8 : 10))
    }

    private var missedWindowCard: some View {
        HStack(spacing: 8) {
            Text("Window missed — progress decayed.")
                .font(.system(compact ? .caption2 : .footnote, weight: .medium))
                .foregroundStyle(OverloadTheme.decay)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 4)

            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: compact ? 12 : 14))
                .foregroundStyle(OverloadTheme.decay)
        }
        .padding(.horizontal, compact ? 9 : 12)
        .padding(.vertical, compact ? 7 : 10)
        .background(OverloadTheme.decayWash, in: RoundedRectangle(cornerRadius: compact ? 8 : 10))
    }
}

/// Complete dark-OLED stat card matching the calm two-column + nested sub-card architecture.
public struct StatDashboardCardView: View {
    public let stat: Stat
    public let progress: StatProgress
    public let window: WorkoutWindow?
    public let showWindowCountdown: Bool
    public let now: Date
    public let closingWarningSeconds: TimeInterval
    public let compact: Bool

    public init(
        stat: Stat,
        progress: StatProgress,
        window: WorkoutWindow?,
        showWindowCountdown: Bool,
        now: Date,
        closingWarningSeconds: TimeInterval = 8 * 3600,
        compact: Bool = false
    ) {
        self.stat = stat
        self.progress = progress
        self.window = window
        self.showWindowCountdown = showWindowCountdown
        self.now = now
        self.closingWarningSeconds = closingWarningSeconds
        self.compact = compact
    }

    public var body: some View {
        let accent = OverloadTheme.color(for: stat)

        VStack(alignment: .leading, spacing: compact ? 8 : 12) {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: compact ? 2 : 4) {
                    Text(compact ? stat.displayName : stat.cardTitle)
                        .font(.system(compact ? .subheadline : .headline, weight: .semibold))
                        .foregroundStyle(accent)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)

                    Text(progress.levelLabel)
                        .font(.system(compact ? .caption2 : .subheadline, design: .rounded, weight: .regular))
                        .foregroundStyle(OverloadTheme.textSecondary)
                        .monospacedDigit()

                    if !compact {
                        Text(stat.subtitleHint)
                            .font(.caption2)
                            .foregroundStyle(OverloadTheme.textMuted)
                    }
                }

                Spacer(minLength: 6)

                OverloadRingView(
                    stat: stat,
                    progress: progress,
                    window: window,
                    diameter: compact ? 48 : 62
                )
            }

            if stat.hasWorkoutWindow, let window {
                if window.state.showsLockedWhiteRing || window.state == .missed || showWindowCountdown {
                    WorkoutWindowSubCardView(
                        stat: stat,
                        window: window,
                        now: now,
                        closingWarningSeconds: closingWarningSeconds,
                        compact: compact
                    )
                }
            }
        }
        .padding(compact ? 10 : 14)
        .background(OverloadTheme.surface, in: RoundedRectangle(cornerRadius: compact ? 13 : 14))
        .overlay(
            RoundedRectangle(cornerRadius: compact ? 13 : 14)
                .strokeBorder(OverloadTheme.border, lineWidth: 1)
        )
    }
}
