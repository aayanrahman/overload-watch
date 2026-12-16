import OverloadCore
import SwiftUI

/// Breathing guide for Focus sessions: the circle expands on inhale and contracts on exhale.
struct BreathingPacerView: View {
    let elapsed: TimeInterval
    let diameter: CGFloat

    var body: some View {
        let phase = GuidedBreathingPacer.phase(atElapsed: elapsed)
        let progress = GuidedBreathingPacer.phaseProgress(atElapsed: elapsed)
        let fraction = phase == .inhale ? progress : 1 - progress
        let scale = 0.45 + 0.55 * fraction
        let tint = OverloadTheme.color(for: .focus)

        ZStack {
            Circle()
                .stroke(tint.opacity(0.35), lineWidth: 2)
            Circle()
                .fill(tint.opacity(0.7))
                .scaleEffect(scale)
                .animation(.easeInOut(duration: 1), value: scale)
        }
        .frame(width: diameter, height: diameter)
    }
}
