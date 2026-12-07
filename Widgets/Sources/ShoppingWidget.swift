import AppIntents
import SwiftUI
import WidgetKit

/// "Alışveriş listesi": how many items are left and the first few, each with a tick button.
struct ShoppingWidget: Widget {
    static let kind = "NeYesemShoppingWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: ShoppingProvider()) { entry in
            ShoppingWidgetView(entry: entry)
                .containerBackground(for: .widget) { Color.wPaper }
        }
        .configurationDisplayName("Alışveriş listesi")
        .description("Alınacaklar ve tek dokunuşla işaretleme.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

struct ShoppingProvider: TimelineProvider {
    func placeholder(in context: Context) -> SnapshotEntry {
        SnapshotEntry(date: Date(), snapshot: WidgetSnapshotSource.sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (SnapshotEntry) -> Void) {
        let stored = WidgetSnapshotSource.current()
        let snapshot = context.isPreview && stored.shopping.isEmpty ? WidgetSnapshotSource.sample : stored
        completion(SnapshotEntry(date: Date(), snapshot: snapshot))
    }

    /// The list only changes through the app (which reloads timelines) or this widget's button.
    func getTimeline(in context: Context, completion: @escaping (Timeline<SnapshotEntry>) -> Void) {
        let entry = SnapshotEntry(date: Date(), snapshot: WidgetSnapshotSource.current())
        completion(Timeline(entries: [entry], policy: .never))
    }
}

struct ShoppingWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: SnapshotEntry

    private var visibleCount: Int { family == .systemLarge ? 8 : 3 }

    private var items: [WidgetShoppingItem] {
        Array(entry.snapshot.shopping.prefix(visibleCount))
    }

    private var pendingCount: Int { entry.snapshot.shoppingPendingCount }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            if items.isEmpty {
                WidgetEmptyMessage(
                    symbol: "checkmark.seal",
                    title: "Listen tertemiz",
                    message: "Eksik bir şey olunca buraya ekle, markette yanında olsun."
                )
            } else {
                VStack(alignment: .leading, spacing: family == .systemLarge ? 6 : 4) {
                    ForEach(items) { item in
                        row(item)
                        if item.id != items.last?.id {
                            Divider().overlay(Color.wRule)
                        }
                    }
                }
                Spacer(minLength: 0)
                if pendingCount > items.count {
                    Text("+\(pendingCount - items.count) ürün daha")
                        .font(.system(.caption2, design: .rounded, weight: .semibold))
                        .foregroundStyle(Color.wInkSoft)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetURL(NeYesemDeepLink.shopping.url)
    }

    private var header: some View {
        HStack {
            WidgetEyebrow(text: "Alışveriş listesi", symbol: "cart.fill")
            Spacer(minLength: 4)
            if pendingCount > 0 {
                Text("\(pendingCount)")
                    .font(.system(.caption, design: .rounded, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color.wTomato))
                    .accessibilityLabel("\(pendingCount) ürün alınacak")
            }
        }
    }

    private func row(_ item: WidgetShoppingItem) -> some View {
        HStack(spacing: 10) {
            Button(intent: CheckShoppingItemIntent(itemID: item.id)) {
                Image(systemName: "circle")
                    .font(.system(size: 18, weight: .regular))
                    .foregroundStyle(Color.wTomato)
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(item.name) alındı olarak işaretle")

            Text(item.name)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.wInk)
                .lineLimit(1)
            Spacer(minLength: 4)
            if let detail = item.detail {
                Text(detail)
                    .font(.system(.caption, design: .rounded, weight: .medium))
                    .foregroundStyle(Color.wInkSoft)
                    .lineLimit(1)
            }
        }
    }
}
