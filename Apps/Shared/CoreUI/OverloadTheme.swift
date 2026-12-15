import OverloadCore
import SwiftUI

/// Original dark-obsidian visual design system for Overload.
public enum OverloadTheme {
    // MARK: - Surfaces

    public static let background = Color(red: 0.031, green: 0.035, blue: 0.047)       // #08090C
    public static let surface = Color(red: 0.075, green: 0.086, blue: 0.114)          // #13161D
    public static let surfaceElevated = Color(red: 0.114, green: 0.129, blue: 0.169)  // #1D212B
    public static let border = Color.white.opacity(0.09)

    // MARK: - Stat Accents

    public static let cardio = Color(red: 1.000, green: 0.231, blue: 0.361)           // #FF3B5C
    public static let endurance = Color(red: 0.000, green: 0.898, blue: 0.765)        // #00E5C3
    public static let strength = Color(red: 1.000, green: 0.690, blue: 0.125)         // #FFB020

    // MARK: - System Accents

    public static let rankAccent = Color(red: 0.659, green: 0.333, blue: 0.969)       // #A855F7
    public static let windowOpen = Color(red: 0.180, green: 0.922, blue: 0.569)       // #2EEB91
    public static let cooldownTint = Color(red: 0.369, green: 0.588, blue: 1.000)     // #5E96FF
    public static let missedTint = Color(red: 1.000, green: 0.341, blue: 0.341)       // #FF5757

    // MARK: - Text

    public static let textPrimary = Color.white
    public static let textSecondary = Color(white: 0.66)
    public static let textMuted = Color(white: 0.44)

    public static func color(for stat: Stat) -> Color {
        switch stat {
        case .cardio: cardio
        case .endurance: endurance
        case .strength: strength
        }
    }

    public static func gradient(for stat: Stat) -> LinearGradient {
        let base = color(for: stat)
        return LinearGradient(
            colors: [base, base.opacity(0.75)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    public static func color(for windowState: WindowState) -> Color {
        switch windowState {
        case .open, .inProgress: windowOpen
        case .completed: endurance
        case .missed: missedTint
        case .cooldown: cooldownTint
        }
    }
}
