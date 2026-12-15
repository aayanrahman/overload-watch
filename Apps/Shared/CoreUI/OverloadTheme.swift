import OverloadCore
import SwiftUI

/// Original dark-OLED color palette for Overload.
public enum OverloadTheme {
    // MARK: - Surfaces

    #if os(watchOS)
    public static let background = Color.black                                           // #000000 OLED
    public static let surface = Color(red: 0.078, green: 0.086, blue: 0.102)             // #14161A
    #else
    public static let background = Color(red: 0.078, green: 0.086, blue: 0.098)          // #141619
    public static let surface = Color(red: 0.043, green: 0.047, blue: 0.055)             // #0B0C0E
    #endif
    public static let surfaceElevated = Color(red: 0.114, green: 0.122, blue: 0.141)     // #1D1F24
    public static let cooldownSurface = Color(red: 0.157, green: 0.165, blue: 0.180)     // #282A2E
    public static let border = Color.white.opacity(0.09)

    // MARK: - Ring Tokens

    public static let ringTrack = Color(red: 0.133, green: 0.141, blue: 0.157)           // #222428
    public static let ringLockedWhite = Color(red: 0.949, green: 0.957, blue: 0.973)     // #F2F4F8
    public static let ringTargetTick = Color.white                                       // #FFFFFF

    // MARK: - Stat Accents

    public static let strength = Color(red: 0.984, green: 0.706, blue: 0.816)            // #FBB4D0
    public static let strengthWash = Color(red: 0.224, green: 0.125, blue: 0.192)        // #392031

    public static let cardio = Color(red: 0.522, green: 0.925, blue: 0.855)              // #85ECDA
    public static let cardioWash = Color(red: 0.067, green: 0.188, blue: 0.212)          // #113036

    public static let focus = Color(red: 0.718, green: 0.600, blue: 1.000)               // #B799FF
    public static let focusWash = Color(red: 0.145, green: 0.114, blue: 0.294)           // #251D4B

    // MARK: - Semantic Status

    public static let healthy = Color(red: 0.408, green: 0.725, blue: 0.471)             // #68B978
    public static let warning = Color(red: 0.902, green: 0.722, blue: 0.298)             // #E6B84C
    public static let warningWash = Color(red: 0.235, green: 0.192, blue: 0.090)
    public static let decay = Color(red: 0.941, green: 0.416, blue: 0.471)               // #F06A78
    public static let decayWash = Color(red: 0.245, green: 0.110, blue: 0.130)

    // MARK: - Text

    public static let textPrimary = Color.white
    public static let textSecondary = Color(red: 0.784, green: 0.804, blue: 0.827)       // #C8CDD3
    public static let textMuted = Color(red: 0.557, green: 0.584, blue: 0.627)           // #8E95A0

    public static func color(for stat: Stat) -> Color {
        switch stat {
        case .strength: strength
        case .cardio: cardio
        case .focus: focus
        }
    }

    public static func windowWash(for stat: Stat) -> Color {
        switch stat {
        case .strength: strengthWash
        case .cardio: cardioWash
        case .focus: focusWash
        }
    }

    public static func color(for readiness: ReadinessStatus) -> Color {
        switch readiness {
        case .ready: healthy
        case .recovering: textSecondary
        case .windowClosing: warning
        case .freezeActive: focus
        }
    }
}
