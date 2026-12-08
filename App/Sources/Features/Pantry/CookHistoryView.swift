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
                ScrollView {
                    RecipeEmptyBlock(
                        title: String(localized: "Henüz bir şey pişirmedin"),
                        message: String(localized: "Pişirme modunu bitirip \"Pişirdim\" dediğinde yemeklerin burada birikir.")
                    )
                    .screenMargin()
                }
                .readableContentWidth()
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
                            .listRowInsets(EdgeInsets(top: 0, leading: Theme.screenMargin, bottom: 0, trailing: Theme.screenMargin))
                            .listRowBackground(Color.paper)
                            .listRowSeparatorTint(Color.rule)
                    }
                    .onDelete { offsets in
                        store.removeCookLogEntries(ids: Set(offsets.map { group.entries[$0].id }))
                    }
                } header: {
                    SectionHeader(Self.dayTitle(group.day), count: group.entries.count)
                        .padding(.top, Space.s4)
                        .padding(.bottom, Space.s1)
                        .padding(.horizontal, Theme.screenMargin)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.paper)
                        .listRowInsets(EdgeInsets())
                        .textCase(nil)
                }
            }
        }
        .listStyle(.plain)
        .readableContentWidth()
        .paperBackground()
        .accessibilityIdentifier("cook_history_list")
    }

    /// "12 yemek pişirdin" in Archivo, "Son 7 günde 3 kez" under it. No icon disc.
    private var summarySection: some View {
        Section {
            VStack(alignment: .leading, spacing: Space.s1) {
                Text("\(store.cookLog.count) yemek pişirdin")
                    .typeStyle(.title1)
                    .foregroundStyle(Color.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Son 7 günde \(lastWeekCount) kez")
                    .typeStyle(.meta)
                    .foregroundStyle(Color.inkSoft)
            }
            .padding(.vertical, Space.s4)
            .accessibilityElement(children: .combine)
            .listRowInsets(EdgeInsets(top: 0, leading: Theme.screenMargin, bottom: 0, trailing: Theme.screenMargin))
            .listRowBackground(Color.paper)
            .listRowSeparator(.hidden)
        }
    }

    private var lastWeekCount: Int {
        let start = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date()
        return store.cookLog.filter { $0.cookedAt >= start }.count
    }

    private func row(_ entry: CookLogEntry) -> some View {
        let recipe = store.allRecipes.first { $0.id == entry.recipeId }
        return HStack(spacing: Space.s3) {
            if let recipe {
                PlateImage(recipe: recipe, size: .s)
            } else {
                PlateImage(assetName: nil, title: entry.title, size: .s)
            }
            VStack(alignment: .leading, spacing: Space.s1) {
                Text(verbatim: entry.title)
                    .typeStyle(.rowTitle)
                    .foregroundStyle(Color.ink)
                Text("\(entry.servings) kişilik · \(entry.cookedAt.formatted(date: .omitted, time: .shortened))")
                    .typeStyle(.meta)
                    .foregroundStyle(Color.inkSoft)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, Theme.rowPadding)
        .frame(minHeight: Theme.minRowHeight)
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
