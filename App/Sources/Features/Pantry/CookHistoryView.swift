import NeYesemCore
import SwiftUI

/// "Pişirdiklerim": dishes the user marked as cooked, grouped by day, newest first.
/// Push it inside a NavigationStack: `NavigationLink { CookHistoryView() } label: { … }`.
struct CookHistoryView: View {
    @Environment(KitchenStore.self) private var store

    private struct DayGroup: Identifiable {
        let day: Date
        let entries: [CookLogEntry]
        var id: Date { day }
    }

    private var days: [DayGroup] {
        let calendar = Calendar.current
        let byDay = Dictionary(grouping: store.cookLog) { calendar.startOfDay(for: $0.cookedAt) }
        return byDay.keys.sorted(by: >).map { day in
            DayGroup(day: day, entries: (byDay[day] ?? []).sorted { $0.cookedAt > $1.cookedAt })
        }
    }

    var body: some View {
        Group {
            if store.cookLog.isEmpty {
                EmptyStateView(
                    symbol: "frying.pan",
                    title: String(localized: "Henüz bir şey pişirmedin"),
                    message: String(localized: "Pişirme modunu bitirip \"Pişirdim\" dediğinde yemeklerin burada birikir.")
                )
            } else {
                list
            }
        }
        .background(Color.paper.ignoresSafeArea())
        .navigationTitle("Pişirdiklerim")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var list: some View {
        List {
            summarySection
            ForEach(days) { group in
                Section {
                    ForEach(group.entries) { entry in
                        row(entry)
                            .listRowBackground(Color.card)
                            .listRowSeparatorTint(Color.rule)
                    }
                    .onDelete { offsets in
                        store.removeCookLogEntries(ids: Set(offsets.map { group.entries[$0].id }))
                    }
                } header: {
                    SectionHeading(title: Self.dayTitle(group.day), trailing: "\(group.entries.count)")
                        .textCase(nil)
                }
            }
        }
        .readableContentWidth()
        .paperBackground()
        .accessibilityIdentifier("cook_history_list")
    }

    private var summarySection: some View {
        Section {
            HStack(spacing: 12) {
                Image(systemName: "flame.fill")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Color.tomato)
                    .frame(width: 40, height: 40)
                    .background(Color.tomato.opacity(0.12), in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(store.cookLog.count) yemek pişirdin")
                        .font(.headline)
                        .foregroundStyle(Color.ink)
                    Text("Son 7 günde \(lastWeekCount) kez")
                        .font(.subheadline)
                        .foregroundStyle(Color.inkSoft)
                }
            }
            .padding(.vertical, 4)
            .accessibilityElement(children: .combine)
        }
        .listRowBackground(Color.card)
    }

    private var lastWeekCount: Int {
        let start = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date()
        return store.cookLog.filter { $0.cookedAt >= start }.count
    }

    private func row(_ entry: CookLogEntry) -> some View {
        let recipe = store.allRecipes.first { $0.id == entry.recipeId }
        return HStack(spacing: 12) {
            if let recipe {
                RecipeThumbnail(recipe: recipe, size: 44)
            } else {
                Image(systemName: "fork.knife")
                    .foregroundStyle(Color.inkSoft)
                    .frame(width: 44, height: 44)
                    .background(Color.well, in: RoundedRectangle(cornerRadius: Theme.tileRadius, style: .continuous))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.title)
                    .foregroundStyle(Color.ink)
                Text("\(entry.servings) kişilik · \(entry.cookedAt.formatted(date: .omitted, time: .shortened))")
                    .font(.footnote)
                    .monospacedDigit()
                    .foregroundStyle(Color.inkSoft)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }

    /// "Bugün", "Dün", or "8 Aralık Salı".
    private static func dayTitle(_ day: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(day) { return String(localized: "Bugün") }
        if calendar.isDateInYesterday(day) { return String(localized: "Dün") }
        let language = Bundle.main.preferredLocalizations.first ?? "tr"
        let locale = Locale(identifier: language == "tr" ? "tr_TR" : language)
        return day.formatted(.dateTime.day().month(.wide).weekday(.wide).locale(locale))
    }
}

#Preview {
    NavigationStack {
        CookHistoryView()
    }
    .environment(KitchenStore.uiTesting())
}
