import OverloadCore
import SwiftUI

/// Hidden filming controls. Reached by pressing and holding the Overload title on the home screen.
struct FilmingDemoPanelView: View {
    @Bindable var controller: FilmingDemoController
    let onPlayScene: (FilmingDemoSceneKind) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text("Filming Demo")
                    .font(.system(.caption, weight: .bold))
                    .foregroundStyle(OverloadTheme.textPrimary)

                Toggle(isOn: $controller.isEnabled) {
                    Text("Demo mode")
                        .font(.system(.caption2, weight: .semibold))
                }
                .tint(OverloadTheme.cardio)

                Text("Demo progress is in memory. Your stats and Apple Health are not changed.")
                    .font(.system(size: 9))
                    .foregroundStyle(OverloadTheme.textMuted)

                Button {
                    WatchHaptics.tap()
                    controller.playScene(.fullPlay)
                    onPlayScene(.fullPlay)
                } label: {
                    Label(controller.isPlayingScene ? "Playing..." : "Play Scene", systemImage: "play.fill")
                        .font(.system(.caption2, weight: .bold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(OverloadTheme.cardio)
                .foregroundStyle(Color.black)
                .disabled(!controller.isEnabled || controller.isPlayingScene)

                Button {
                    WatchHaptics.tap()
                    controller.playScene(.missedWindow)
                    onPlayScene(.missedWindow)
                } label: {
                    Label("Play Missed Window", systemImage: "clock.badge.exclamationmark")
                        .font(.system(.caption2, weight: .bold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(!controller.isEnabled || controller.isPlayingScene)

                Button {
                    WatchHaptics.tap()
                    controller.resetProgress()
                } label: {
                    Label("Reset Demo", systemImage: "arrow.counterclockwise")
                        .font(.system(.caption2, weight: .semibold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(!controller.isEnabled)
            }
            .padding(8)
        }
        .background(OverloadTheme.background)
    }
}
