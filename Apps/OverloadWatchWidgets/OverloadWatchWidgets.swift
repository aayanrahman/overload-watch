import OverloadCore
import SwiftUI
import WidgetKit

struct OverloadWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

struct OverloadWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> OverloadWidgetEntry {
        OverloadWidgetEntry(date: .now, snapshot: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (OverloadWidgetEntry) -> Void) {
        let snapshot = WidgetSnapshotStore.load() ?? .placeholder
        completion(OverloadWidgetEntry(date: .now, snapshot: snapshot))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<OverloadWidgetEntry>) -> Void) {
        let now = Date.now
        let snapshot = WidgetSnapshotStore.load() ?? .placeholder

        var entries: [OverloadWidgetEntry] = [
            OverloadWidgetEntry(date: now, snapshot: snapshot),
        ]

        if snapshot.windowExpiresAt > now {
            entries.append(OverloadWidgetEntry(date: snapshot.windowExpiresAt, snapshot: snapshot))
        }
        if snapshot.cooldownEndsAt > now {
            entries.append(OverloadWidgetEntry(date: snapshot.cooldownEndsAt, snapshot: snapshot))
        }

        let nextRefresh = [snapshot.windowExpiresAt, snapshot.cooldownEndsAt]
            .filter { $0 > now }
            .min() ?? now.addingTimeInterval(30 * 60)

        let timeline = Timeline(entries: entries, policy: .after(nextRefresh))
        completion(timeline)
    }
}

struct OverloadComplicationView: View {
    @Environment(\.widgetFamily) private var family
    let entry: OverloadWidgetEntry

    var body: some View {
        let snapshot = entry.snapshot
        let effectiveState = snapshot.effectiveState(at: entry.date)
        let countdownTarget = snapshot.countdownTarget(at: entry.date)

        switch family {
        case .accessoryCircular:
            circularView(snapshot: snapshot, state: effectiveState)
        case .accessoryRectangular:
            rectangularView(snapshot: snapshot, state: effectiveState, target: countdownTarget)
        case .accessoryCorner:
            cornerView(snapshot: snapshot, state: effectiveState)
        case .accessoryInline:
            inlineView(snapshot: snapshot, state: effectiveState, target: countdownTarget)
        default:
            circularView(snapshot: snapshot, state: effectiveState)
        }
    }

    private func circularView(snapshot: WidgetSnapshot, state: WindowState) -> some View {
        ZStack {
            WindowRingsClusterView(
                cardioProgress: snapshot.progress(for: .cardio),
                enduranceProgress: snapshot.progress(for: .endurance),
                strengthProgress: snapshot.progress(for: .strength),
                outerDiameter: 44,
                ringWidth: 3.5,
                spacing: 1.5
            )
            .opacity(state.isActiveForTraining ? 1.0 : 0.45)

            VStack(spacing: 0) {
                Text("\(snapshot.playerLevel)")
                    .font(.system(size: 13, weight: .black, design: .monospaced))
                    .monospacedDigit()
                Text("LV")
                    .font(.system(size: 7, weight: .bold, design: .rounded))
                    .foregroundStyle(.secondary)
            }
        }
        .containerBackground(.black, for: .widget)
    }

    private func rectangularView(snapshot: WidgetSnapshot, state: WindowState, target: Date) -> some View {
        let tint = OverloadTheme.color(for: state)
        return HStack(spacing: 8) {
            WindowRingsClusterView(
                cardioProgress: snapshot.progress(for: .cardio),
                enduranceProgress: snapshot.progress(for: .endurance),
                strengthProgress: snapshot.progress(for: .strength),
                outerDiameter: 38,
                ringWidth: 3.2,
                spacing: 1.5
            )

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text("LV \(snapshot.playerLevel)")
                        .font(.system(.caption, design: .monospaced, weight: .black))
                        .foregroundStyle(.white)
                    Text(snapshot.rankTitle.uppercased())
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .foregroundStyle(OverloadTheme.rankAccent)
                        .lineLimit(1)
                }

                Text(state.isActiveForTraining ? "WINDOW ENDS" : "NEXT WINDOW")
                    .font(.system(size: 8, weight: .black, design: .rounded))
                    .foregroundStyle(tint)

                Text(target, style: .timer)
                    .font(.system(.caption2, design: .monospaced, weight: .bold))
                    .foregroundStyle(.white)
                    .monospacedDigit()
            }
            Spacer(minLength: 0)
        }
        .containerBackground(.black, for: .widget)
    }

    private func cornerView(snapshot: WidgetSnapshot, state: WindowState) -> some View {
        let tint = OverloadTheme.color(for: state)
        return Text("LV \(snapshot.playerLevel)")
            .font(.system(.headline, design: .monospaced, weight: .black))
            .foregroundStyle(tint)
            .widgetCurvesContent()
            .widgetLabel {
                Gauge(value: snapshot.overallRingProgress) {
                    Text("OVL")
                } currentValueLabel: {
                    Text("\(snapshot.filledRingsCount)/3")
                }
                .tint(tint)
            }
            .containerBackground(.black, for: .widget)
    }

    private func inlineView(snapshot: WidgetSnapshot, state: WindowState, target: Date) -> some View {
        let prefix = state.isActiveForTraining ? "OPEN" : "NEXT"
        return Text("LV \(snapshot.playerLevel) · \(prefix) \(Text(target, style: .timer))")
            .containerBackground(.black, for: .widget)
    }
}

struct OverloadStatusWidget: Widget {
    let kind: String = AppIdentifiers.widgetKind

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: OverloadWidgetProvider()) { entry in
            OverloadComplicationView(entry: entry)
        }
        .configurationDisplayName("Overload Status")
        .description("Shows your player level, active stat circles, and countdown to the next workout window.")
        .supportedFamilies([
            .accessoryCircular,
            .accessoryRectangular,
            .accessoryCorner,
            .accessoryInline,
        ])
    }
}

@main
struct OverloadWatchWidgets: WidgetBundle {
    var body: some Widget {
        OverloadStatusWidget()
    }
}
