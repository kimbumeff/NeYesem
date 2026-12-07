import SwiftUI
import WidgetKit

/// "Bozulmak üzere": the three pantry items closest to spoiling.
struct ExpiringWidget: Widget {
    static let kind = "NeYesemExpiringWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: ExpiringProvider()) { entry in
            ExpiringWidgetView(entry: entry)
                .containerBackground(for: .widget) { Color.wPaper }
        }
        .configurationDisplayName("Bozulmak üzere")
        .description("Son kullanma tarihi en yakın üç ürün.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct ExpiringProvider: TimelineProvider {
    func placeholder(in context: Context) -> SnapshotEntry {
        SnapshotEntry(date: Date(), snapshot: WidgetSnapshotSource.sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (SnapshotEntry) -> Void) {
        let stored = WidgetSnapshotSource.current()
        let snapshot = context.isPreview && stored.expiring.isEmpty ? WidgetSnapshotSource.sample : stored
        completion(SnapshotEntry(date: Date(), snapshot: snapshot))
    }

    /// One entry now and one at each of the next midnights, so the day counts stay right.
    func getTimeline(in context: Context, completion: @escaping (Timeline<SnapshotEntry>) -> Void) {
        let snapshot = WidgetSnapshotSource.current()
        let now = Date()
        let dates = [now] + WidgetDays.upcomingMidnights(after: now, count: 3)
        let entries = dates.map { SnapshotEntry(date: $0, snapshot: snapshot) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

struct ExpiringWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: SnapshotEntry

    private static let maxItems = 3

    private var items: [WidgetPantryItem] {
        Array(entry.snapshot.expiring.prefix(Self.maxItems))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: family == .systemMedium ? 8 : 6) {
            WidgetEyebrow(text: "Bozulmak üzere", symbol: "hourglass", tint: .wAmber)
            if items.isEmpty {
                WidgetEmptyMessage(
                    symbol: "leaf",
                    title: "Her şey taze",
                    message: "Yakında bozulacak bir ürünün yok."
                )
            } else {
                ForEach(items) { item in
                    row(item)
                }
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetURL(NeYesemDeepLink.pantry.url)
    }

    private func row(_ item: WidgetPantryItem) -> some View {
        let days = WidgetDays.left(until: item.expiresAt, now: entry.date)
        let tint = WidgetDays.tint(days)
        let isMedium = family == .systemMedium
        return HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(Color.wWell)
                .frame(width: isMedium ? 28 : 22, height: isMedium ? 28 : 22)
                .overlay {
                    Image(systemName: item.symbolName)
                        .font(.system(size: isMedium ? 13 : 11, weight: .medium))
                        .foregroundStyle(Color.wInkSoft)
                }
            Text(item.name)
                .font(isMedium ? Font.subheadline.weight(.semibold) : Font.caption.weight(.semibold))
                .foregroundStyle(Color.wInk)
                .lineLimit(1)
            Spacer(minLength: 4)
            Text(WidgetDays.badge(days))
                .font(.system(.caption2, design: .rounded, weight: .bold))
                .foregroundStyle(tint)
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, isMedium ? 8 : 5)
                .padding(.vertical, 2)
                .background(Capsule().fill(tint.opacity(0.14)))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(item.name), \(Self.spokenDays(days))")
    }

    private static func spokenDays(_ days: Int) -> String {
        switch days {
        case ..<0: return "tarihi geçti"
        case 0: return "bugün bozuluyor"
        case 1: return "yarın bozuluyor"
        default: return "\(days) gün kaldı"
        }
    }
}
