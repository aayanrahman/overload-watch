import OverloadCore
import SwiftUI
import WidgetKit

struct OverloadWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
    let isPlaceholder: Bool
}

struct OverloadWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> OverloadWidgetEntry {
        OverloadWidgetEntry(date: .now, snapshot: .placeholder, isPlaceholder: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (OverloadWidgetEntry) -> Void) {
        if let live = WidgetSnapshotStore.load() {
            completion(OverloadWidgetEntry(date: .now, snapshot: live, isPlaceholder: false))
        } else {
            completion(OverloadWidgetEntry(date: .now, snapshot: .placeholder, isPlaceholder: true))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<OverloadWidgetEntry>) -> Void) {
        let now = Date.now
        guard let live = WidgetSnapshotStore.load() else {
            let entry = OverloadWidgetEntry(date: now, snapshot: .placeholder, isPlaceholder: true)
            let nextRefresh = now.addingTimeInterval(60 * 60)
            completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
            return
        }

        var keyDates: [Date] = [now]
        for statSnap in live.stats {
            if let exp = statSnap.windowExpiresAt, exp > now { keyDates.append(exp) }
            if let cd = statSnap.cooldownEndsAt, cd > now { keyDates.append(cd) }
        }

        let sortedDates = Array(Set(keyDates)).sorted()
        let entries = sortedDates.map { OverloadWidgetEntry(date: $0, snapshot: live, isPlaceholder: false) }
        let nextRefresh = sortedDates.first(where: { $0 > now }) ?? now.addingTimeInterval(30 * 60)

        completion(Timeline(entries: entries, policy: .after(nextRefresh)))
    }
}

struct OverloadComplicationView: View {
    @Environment(\.widgetFamily) private var family
    let entry: OverloadWidgetEntry

    var body: some View {
        let snapshot = entry.snapshot

        switch family {
        case .accessoryCircular:
            circularView(snapshot: snapshot)
        case .accessoryRectangular:
            rectangularView(snapshot: snapshot)
        case .accessoryCorner:
            cornerView(snapshot: snapshot)
        case .accessoryInline:
            inlineView(snapshot: snapshot)
        default:
            circularView(snapshot: snapshot)
        }
    }

    /// Signature circular complication: renders the active window's OverloadRingView
    /// (with translucent 33.3% slice + white tick, or crisp white resting ring!).
    private func circularView(snapshot: WidgetSnapshot) -> some View {
        let primary = snapshot.mostUrgentOpenWindow(at: entry.date) ?? snapshot.statSnapshot(for: .strength)
        let state = primary.effectiveState(at: entry.date)
        return OverloadRingView(
            stat: primary.stat,
            earnedProgress: primary.earnedProgress(at: entry.date),
            targetBandStart: primary.lockedStartProgress,
            targetBandEnd: primary.targetTickProgress,
            showsTargetBand: state?.isActiveForTraining == true,
            isLockedWhite: state?.showsLockedWhiteRing == true,
            diameter: 44,
            lineWidth: 5
        )
        .containerBackground(.black, for: .widget)
    }

    /// Rectangular complication: all 3 Overload rings side-by-side + active draining window capsule bar.
    private func rectangularView(snapshot: WidgetSnapshot) -> some View {
        let urgent = snapshot.mostUrgentOpenWindow(at: entry.date)

        return VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 10) {
                ForEach(Stat.allCases) { stat in
                    let s = snapshot.statSnapshot(for: stat)
                    let state = s.effectiveState(at: entry.date)
                    VStack(spacing: 1) {
                        OverloadRingView(
                            stat: stat,
                            earnedProgress: s.earnedProgress(at: entry.date),
                            targetBandStart: s.lockedStartProgress,
                            targetBandEnd: s.targetTickProgress,
                            showsTargetBand: state?.isActiveForTraining == true,
                            isLockedWhite: state?.showsLockedWhiteRing == true,
                            diameter: 28,
                            lineWidth: 3.5
                        )
                        Text("L\(s.level)")
                            .font(.system(size: 8, weight: .bold, design: .rounded))
                            .foregroundStyle(OverloadTheme.textSecondary)
                            .monospacedDigit()
                    }
                }
                Spacer(minLength: 0)
            }

            if entry.isPlaceholder {
                HStack(spacing: 4) {
                    Image(systemName: "applewatch")
                        .font(.system(size: 9))
                        .foregroundStyle(OverloadTheme.textSecondary)
                    Text("Preview · Open app")
                        .font(.system(size: 9))
                        .foregroundStyle(OverloadTheme.textSecondary)
                }
            } else if let urgent {
                let accent = OverloadTheme.color(for: urgent.stat)
                let fraction = urgent.openTimeFraction(at: entry.date)
                HStack(spacing: 4) {
                    Image(systemName: "hourglass")
                        .font(.system(size: 9))
                        .foregroundStyle(accent)
                    GeometryReader { proxy in
                        ZStack(alignment: .leading) {
                            Capsule().fill(accent.opacity(0.25))
                            Capsule().fill(accent).frame(width: max(3, proxy.size.width * fraction))
                        }
                    }
                    .frame(height: 4)
                }
            } else {
                HStack(spacing: 4) {
                    Image(systemName: "clock")
                        .font(.system(size: 9))
                        .foregroundStyle(OverloadTheme.textSecondary)
                    Text("Rest and recover.")
                        .font(.system(size: 10))
                        .foregroundStyle(OverloadTheme.textSecondary)
                }
            }
        }
        .containerBackground(.black, for: .widget)
    }

    private func cornerView(snapshot: WidgetSnapshot) -> some View {
        let urgent = snapshot.mostUrgentOpenWindow(at: entry.date) ?? snapshot.statSnapshot(for: .strength)
        let accent = OverloadTheme.color(for: urgent.stat)
        let fraction = urgent.openTimeFraction(at: entry.date)

        return Text("L\(urgent.level)")
            .font(.system(.headline, design: .rounded, weight: .bold))
            .foregroundStyle(accent)
            .widgetCurvesContent()
            .widgetLabel {
                Gauge(value: fraction) {
                    Text(urgent.stat.shortName)
                }
                .tint(accent)
            }
            .containerBackground(.black, for: .widget)
    }

    private func inlineView(snapshot: WidgetSnapshot) -> some View {
        let str = snapshot.statSnapshot(for: .strength)
        let crd = snapshot.statSnapshot(for: .cardio)
        let strOpen = str.effectiveState(at: entry.date)?.isActiveForTraining == true
        let crdOpen = crd.effectiveState(at: entry.date)?.isActiveForTraining == true
        return Text("STR L\(str.level) \(strOpen ? "Open" : "Rest") · CRD L\(crd.level) \(crdOpen ? "Open" : "Rest")")
            .containerBackground(.black, for: .widget)
    }
}

struct OverloadStatusWidget: Widget {
    let kind: String = AppIdentifiers.widgetKind

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: OverloadWidgetProvider()) { entry in
            OverloadComplicationView(entry: entry)
        }
        .configurationDisplayName("Overload Rings")
        .description("Strength, Cardio, and Focus rings with live workout window status.")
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
