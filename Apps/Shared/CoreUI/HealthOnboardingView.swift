import OverloadCore
import SwiftUI

/// First-launch Apple Health permissions onboarding screen shared by watchOS and iOS.
public struct HealthOnboardingView: View {
    public let compact: Bool
    public let onConnect: () async -> Void
    public let onSkip: () -> Void

    @State private var isConnecting = false

    public init(
        compact: Bool,
        onConnect: @escaping () async -> Void,
        onSkip: @escaping () -> Void
    ) {
        self.compact = compact
        self.onConnect = onConnect
        self.onSkip = onSkip
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: compact ? 8 : 16) {
                HStack(spacing: 8) {
                    Image(systemName: "heart.text.square.fill")
                        .font(compact ? .title3 : .largeTitle)
                        .foregroundStyle(OverloadTheme.strength)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Connect Apple Health")
                            .font(compact ? .system(.subheadline, weight: .bold) : .title2.bold())
                            .foregroundStyle(OverloadTheme.textPrimary)
                        Text("On-device only. Nothing uploaded.")
                            .font(compact ? .system(size: 9) : .footnote)
                            .foregroundStyle(OverloadTheme.textMuted)
                    }
                }

                VStack(alignment: .leading, spacing: compact ? 6 : 10) {
                    permissionRow(
                        icon: "heart.fill",
                        tint: OverloadTheme.strength,
                        title: "Strength",
                        detail: "Logs your lifting sets and saves Strength workouts to Health."
                    )
                    permissionRow(
                        icon: "bolt.fill",
                        tint: OverloadTheme.cardio,
                        title: "Cardio",
                        detail: "Counts runs, rides, swims, HIIT and other workouts, using heart rate and calories."
                    )
                    permissionRow(
                        icon: "eye.fill",
                        tint: OverloadTheme.focus,
                        title: "Focus",
                        detail: "Counts mindful minutes, and uses resting heart rate and HRV for a daily recovery bonus."
                    )
                }

                Text("Everything stays on your device. No backend, no accounts, no analytics. Overload only writes the workouts and mindful minutes you record.")
                    .font(.system(size: compact ? 8 : 11))
                    .foregroundStyle(OverloadTheme.textMuted)
                    .fixedSize(horizontal: false, vertical: true)

                Button {
                    guard !isConnecting else { return }
                    isConnecting = true
                    Task {
                        await onConnect()
                        isConnecting = false
                    }
                } label: {
                    HStack {
                        if isConnecting {
                            ProgressView()
                        } else {
                            Image(systemName: "checkmark.shield.fill")
                        }
                        Text(isConnecting ? "Connecting..." : "Allow Apple Health")
                            .font(.system(compact ? .caption2 : .subheadline, weight: .bold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, compact ? 2 : 6)
                }
                .buttonStyle(.borderedProminent)
                .tint(OverloadTheme.cardio)
                .foregroundStyle(Color.black)
                .disabled(isConnecting)

                Button {
                    onSkip()
                } label: {
                    Text("Not Now")
                        .font(.system(compact ? .caption2 : .footnote, weight: .medium))
                        .foregroundStyle(OverloadTheme.textSecondary)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
                .disabled(isConnecting)
            }
            .padding(compact ? 8 : 20)
        }
        .background(OverloadTheme.background)
    }

    private func permissionRow(icon: String, tint: Color, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: compact ? 11 : 14, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: compact ? 16 : 22, alignment: .center)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(compact ? .caption2 : .subheadline, weight: .semibold))
                    .foregroundStyle(OverloadTheme.textPrimary)
                Text(detail)
                    .font(.system(size: compact ? 9 : 12))
                    .foregroundStyle(OverloadTheme.textSecondary)
            }
        }
        .padding(compact ? 7 : 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(OverloadTheme.surface, in: RoundedRectangle(cornerRadius: compact ? 10 : 12))
    }
}
