import NeYesemCore
import SwiftUI

struct InventoryView: View {
    @Environment(KitchenStore.self) private var store
    let onAddTapped: () -> Void
    @State private var editingItem: InventoryItem?
    @State private var showsInputHub = false
    @State private var searchText = ""
    /// Item whose "−" would reach zero; removal is confirmed first.
    @State private var pendingRemoval: InventoryItem?
    @State private var plusTick = 0
    @State private var minusTick = 0
    /// false: sections by category; true: one list ordered by expiry date.
    @AppStorage("inventory.sortByExpiry") private var sortByExpiry = false

    private struct ItemGroup: Identifiable {
        let id: String
        let title: String
        let items: [InventoryItem]
        var symbol: String?
        var tint: Color = .tomato
    }

    private var query: String { searchText.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func matchesSearch(_ item: InventoryItem) -> Bool {
        query.isEmpty
            || TextSearch.matches(item.displayName, query: query)
            || TextSearch.matches(item.normalizedName, query: query)
    }

    /// "Yakında bozulacaklar" first; each item is listed once, so it leaves its usual section.
    private var groups: [ItemGroup] {
        let soon = store.expiringSoon.filter(matchesSearch)
        let soonIds = Set(soon.map(\.id))
        let rest = store.inventory.filter { !soonIds.contains($0.id) && matchesSearch($0) }
        let soonGroup = soon.isEmpty ? [] : [ItemGroup(
            id: "soon", title: String(localized: "Yakında bozulacaklar"), items: soon, symbol: "clock.badge.exclamationmark", tint: .amber
        )]
        return soonGroup + (sortByExpiry ? byExpiry(rest) : byCategory(rest))
    }

    private func byCategory(_ items: [InventoryItem]) -> [ItemGroup] {
        let byCategory = Dictionary(grouping: items, by: \.category)
        return FoodCategory.allCases.compactMap { category in
            guard let items = byCategory[category], !items.isEmpty else { return nil }
            return ItemGroup(
                id: category.rawValue,
                title: category.displayName.localizedKey,
                items: items.sorted { TurkishCollation.areInIncreasingOrder($0.displayName, $1.displayName) }
            )
        }
    }

    /// Soonest expiry first; items with an unknown shelf life go last, alphabetically.
    private func byExpiry(_ items: [InventoryItem]) -> [ItemGroup] {
        guard !items.isEmpty else { return [] }
        let sorted = items
            .map { (item: $0, expiry: store.expiry(of: $0)) }
            .sorted { lhs, rhs in
                switch (lhs.expiry, rhs.expiry) {
                case let (left?, right?) where left != right: return left < right
                case (.some, nil): return true
                case (nil, .some): return false
                default: return TurkishCollation.areInIncreasingOrder(lhs.item.displayName, rhs.item.displayName)
                }
            }
            .map { $0.item }
        return [ItemGroup(id: "byExpiry", title: String(localized: "Son kullanma tarihine göre"), items: sorted, symbol: "calendar")]
    }

    var body: some View {
        NavigationStack {
            Group {
                if store.inventory.isEmpty {
                    EmptyStateView(
                        symbol: "refrigerator",
                        title: String(localized: "Dolabın boş"),
                        message: String(localized: "Evdeki malzemeleri ekle, sana uygun tarifleri bulalım."),
                        actionTitle: String(localized: "Malzeme ekle"),
                        action: onAddTapped
                    )
                } else {
                    list
                }
            }
            .background(Color.paper.ignoresSafeArea())
            .navigationTitle("Dolabım")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink {
                        CookHistoryView()
                    } label: {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(Color.ink)
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Pişirdiklerim")
                    .accessibilityIdentifier("inventory_cook_history")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showsInputHub = true } label: {
                        Image(systemName: "barcode.viewfinder")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(Color.ink)
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Hızlı ekle: barkod, fiş, ses")
                    .accessibilityIdentifier("inventory_hub")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    sortMenu
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: onAddTapped) {
                        Image(systemName: "plus")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(Color.ink)
                            .frame(width: 44, height: 44)
                    }
                        .accessibilityLabel("Malzeme ekle")
                        .accessibilityIdentifier("inventory_add")
                }
            }
            .confirmationDialog(
                "Bitti mi?",
                isPresented: Binding(get: { pendingRemoval != nil }, set: { if !$0 { pendingRemoval = nil } }),
                titleVisibility: .visible,
                presenting: pendingRemoval
            ) { item in
                Button("Dolabımdan çıkar", role: .destructive) {
                    withAnimation { store.removeInventory(ids: [item.id]) }
                    minusTick += 1
                }
                Button("Vazgeç", role: .cancel) {}
            } message: { item in
                Text("\(item.displayName) dolabından çıkarılsın mı?")
            }
            .sensoryFeedback(.increase, trigger: plusTick)
            .sensoryFeedback(.decrease, trigger: minusTick)
            .sheet(isPresented: $showsInputHub) { PantryInputHub() }
            .sheet(item: $editingItem) { item in
                NavigationStack {
                    ItemEditorView(mode: .edit(item)) {}
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("Vazgeç") { editingItem = nil }
                            }
                        }
                }
            }
        }
    }

    private var sortMenu: some View {
        Menu {
            Picker("Sıralama", selection: $sortByExpiry) {
                Label("Kategoriye göre", systemImage: "square.grid.2x2").tag(false)
                Label("Son kullanma tarihine göre", systemImage: "calendar").tag(true)
            }
        } label: {
            Image(systemName: "arrow.up.arrow.down")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Color.ink)
                .frame(width: 44, height: 44)
        }
        .accessibilityLabel("Sıralama")
        .accessibilityIdentifier("inventory_sort")
    }

    private var list: some View {
        List {
            ForEach(groups) { group in
                Section {
                    ForEach(group.items) { item in
                        row(item)
                    }
                    .onDelete { offsets in
                        store.removeInventory(ids: Set(offsets.map { group.items[$0].id }))
                    }
                } header: {
                    SectionHeading(title: group.title, trailing: "\(group.items.count)", symbol: group.symbol, tint: group.tint)
                        .textCase(nil)
                        .accessibilityIdentifier("inventory_section_\(group.id)")
                }
            }
        }
        .readableContentWidth()
        .paperBackground()
        .searchable(text: $searchText, prompt: "Dolabında ara")
    }

    private func row(_ item: InventoryItem) -> some View {
        HStack(spacing: 6) {
            Button {
                editingItem = item
            } label: {
                InventoryRow(item: item, daysLeft: store.daysLeft(item))
            }
            .buttonStyle(.plain)
            InventoryAmountStepper(
                item: item,
                step: step(for: item),
                onMinus: { decrease(item) },
                onPlus: { increase(item) }
            )
        }
        .listRowBackground(Color.card)
        .listRowSeparatorTint(Color.rule)
    }

    // MARK: Inline amounts

    /// "+" step in the unit the item already uses; unknown amounts start from the default portion.
    private func step(for item: InventoryItem) -> DefaultPortion {
        guard item.quantity != nil else {
            return DefaultPortions.portion(for: item.normalizedName, category: item.category)
        }
        guard let unit = item.unit else { return DefaultPortion(unit: .adet, step: 1) }
        return DefaultPortions.step(for: item.normalizedName, category: item.category, unit: unit)
    }

    private func increase(_ item: InventoryItem) {
        let portion = step(for: item)
        let next = DefaultPortions.applying(portion.step, to: item.quantity ?? 0)
        withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
            store.setInventoryAmount(item, quantity: next, unit: portion.unit)
        }
        plusTick += 1
    }

    private func decrease(_ item: InventoryItem) {
        guard let quantity = item.quantity else { return }
        let portion = step(for: item)
        let next = DefaultPortions.applying(-portion.step, to: quantity)
        guard next > 0 else {
            pendingRemoval = item
            return
        }
        withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
            store.setInventoryAmount(item, quantity: next, unit: portion.unit)
        }
        minusTick += 1
    }
}

/// Compact − / + next to a pantry row. "−" is hidden while the amount is unknown.
struct InventoryAmountStepper: View {
    let item: InventoryItem
    let step: DefaultPortion
    let onMinus: () -> Void
    let onPlus: () -> Void

    private var slug: String { Illustration.slug(item.displayName) }

    var body: some View {
        HStack(spacing: 2) {
            button("minus", label: String(localized: "\(item.displayName) azalt"), id: "inventory_minus_\(slug)", action: onMinus)
                .opacity(item.quantity == nil ? 0 : 1)
                .disabled(item.quantity == nil)
                .accessibilityHidden(item.quantity == nil)
            button("plus", label: String(localized: "\(item.displayName) artır"), id: "inventory_plus_\(slug)", action: onPlus)
        }
    }

    private func button(_ symbol: String, label: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.footnote.weight(.bold))
                .foregroundStyle(Color.tomato)
                .frame(width: 30, height: 30)
                .background(Color.tomato.opacity(0.1), in: Circle())
                .frame(width: 38, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(label)
        .accessibilityHint("\(step.stepText)")
        .accessibilityIdentifier(id)
    }
}

struct InventoryRow: View {
    let item: InventoryItem
    /// Calendar days until expiry; nil hides the freshness badge (unknown shelf life).
    var daysLeft: Int?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(spacing: 12) {
            IngredientThumbnail(normalizedName: item.normalizedName, category: item.category)
            VStack(alignment: .leading, spacing: 3) {
                Text(item.displayName)
                    .foregroundStyle(Color.ink)
                if let daysLeft {
                    FreshnessBadge(daysLeft: daysLeft)
                }
                // Accessibility text sizes: the amount moves under the name instead of squeezing it.
                if dynamicTypeSize.isAccessibilitySize {
                    amount
                }
            }
            Spacer()
            if !dynamicTypeSize.isAccessibilitySize {
                amount
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Düzenlemek için dokun; miktarı yanındaki − / + ile değiştir")
    }

    private var amount: some View {
        Text(item.quantityText ?? "Miktar yok")
            .font(.subheadline)
            .monospacedDigit()
            .contentTransition(.numericText())
            .foregroundStyle(item.quantityText == nil ? Color.inkSoft : Color.inkSoft)
    }
}
