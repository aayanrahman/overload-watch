import OverloadCore
import SwiftUI

/// Single glowing circular progress ring for one stat circle.
public struct StatRingView: View {
    public let progress: Double
    public let color: Color
    public let lineWidth: CGFloat
    public let trackOpacity: Double

    public init(
        progress: Double,
        color: Color,
        lineWidth: CGFloat = 10,
        trackOpacity: Double = 0.22
    ) {
        self.progress = min(max(progress, 0), 1.0)
        self.color = color
        self.lineWidth = lineWidth
        self.trackOpacity = trackOpacity
    }

    public var body: some View {
        ZStack {
            Circle()
                .stroke(color.opacity(trackOpacity), lineWidth: lineWidth)

            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    AngularGradient(
                        gradient: Gradient(colors: [color.opacity(0.8), color]),
                        center: .center,
                        startAngle: .degrees(0),
                        endAngle: .degrees(360)
                    ),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .shadow(color: progress >= 1.0 ? color.opacity(0.7) : color.opacity(0.35), radius: progress >= 1.0 ? 5 : 2)
                .animation(.spring(response: 0.55, dampingFraction: 0.78), value: progress)
        }
    }
}

/// Concentric triple-circle cluster representing the active WorkoutWindow's three stat rings:
/// Outer = Cardio, Middle = Endurance, Inner = Strength.
public struct WindowRingsClusterView: View {
    public let cardioProgress: Double
    public let enduranceProgress: Double
    public let strengthProgress: Double
    public let outerDiameter: CGFloat
    public let ringWidth: CGFloat
    public let spacing: CGFloat

    public init(
        cardioProgress: Double,
        enduranceProgress: Double,
        strengthProgress: Double,
        outerDiameter: CGFloat = 112,
        ringWidth: CGFloat = 10,
        spacing: CGFloat = 4
    ) {
        self.cardioProgress = cardioProgress
        self.enduranceProgress = enduranceProgress
        self.strengthProgress = strengthProgress
        self.outerDiameter = outerDiameter
        self.ringWidth = ringWidth
        self.spacing = spacing
    }

    public init(window: WorkoutWindow?, outerDiameter: CGFloat = 112, ringWidth: CGFloat = 10, spacing: CGFloat = 4) {
        self.cardioProgress = window?.goal(for: .cardio)?.progress ?? 0
        self.enduranceProgress = window?.goal(for: .endurance)?.progress ?? 0
        self.strengthProgress = window?.goal(for: .strength)?.progress ?? 0
        self.outerDiameter = outerDiameter
        self.ringWidth = ringWidth
        self.spacing = spacing
    }

    private var middleDiameter: CGFloat {
        max(16, outerDiameter - (ringWidth + spacing) * 2)
    }

    private var innerDiameter: CGFloat {
        max(12, middleDiameter - (ringWidth + spacing) * 2)
    }

    public var body: some View {
        ZStack {
            StatRingView(
                progress: cardioProgress,
                color: OverloadTheme.cardio,
                lineWidth: ringWidth
            )
            .frame(width: outerDiameter, height: outerDiameter)

            StatRingView(
                progress: enduranceProgress,
                color: OverloadTheme.endurance,
                lineWidth: ringWidth
            )
            .frame(width: middleDiameter, height: middleDiameter)

            StatRingView(
                progress: strengthProgress,
                color: OverloadTheme.strength,
                lineWidth: ringWidth
            )
            .frame(width: innerDiameter, height: innerDiameter)
        }
        .frame(width: outerDiameter, height: outerDiameter)
    }
}

/// Bold in-game-style horizontal stat bar for Cardio / Endurance / Strength.
public struct StatBarView: View {
    public let stat: Stat
    public let progress: StatProgress
    public let compact: Bool

    public init(stat: Stat, progress: StatProgress, compact: Bool = false) {
        self.stat = stat
        self.progress = progress
        self.compact = compact
    }

    public var body: some View {
        let accent = OverloadTheme.color(for: stat)
        VStack(alignment: .leading, spacing: compact ? 4 : 6) {
            HStack(spacing: 6) {
                Image(systemName: stat.symbolName)
                    .font(compact ? .caption2 : .caption)
                    .foregroundStyle(accent)

                Text(stat.displayName.uppercased())
                    .font(.system(compact ? .caption2 : .caption, design: .rounded, weight: .bold))
                    .foregroundStyle(OverloadTheme.textPrimary)

                Spacer()

                if progress.overloadPercentDelta != 0 && !compact {
                    let sign = progress.overloadPercentDelta > 0 ? "+" : ""
                    Text("\(sign)\(progress.overloadPercentDelta)% OVL")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(accent)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(accent.opacity(0.16), in: Capsule())
                }

                Text("LV \(progress.level)")
                    .font(.system(compact ? .caption2 : .caption, design: .monospaced, weight: .heavy))
                    .foregroundStyle(accent)
                    .monospacedDigit()
            }

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(accent.opacity(0.18))

                    Capsule()
                        .fill(OverloadTheme.gradient(for: stat))
                        .frame(width: max(4, proxy.size.width * progress.levelProgress))
                        .shadow(color: accent.opacity(0.45), radius: 3)
                        .animation(.easeOut(duration: 0.45), value: progress.levelProgress)
                }
            }
            .frame(height: compact ? 6 : 8)

            if !compact {
                HStack {
                    Text("\(Int(progress.xpIntoLevel)) / \(Int(progress.xpForNextLevel)) XP")
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(OverloadTheme.textSecondary)
                        .monospacedDigit()
                    Spacer()
                    Text("TOTAL \(Int(progress.totalXP))")
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(OverloadTheme.textMuted)
                        .monospacedDigit()
                }
            }
        }
    }
}
