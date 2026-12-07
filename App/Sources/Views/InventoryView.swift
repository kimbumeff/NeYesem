import NeYesemCore
import SwiftUI

struct InventoryView: View {
    @Environment(KitchenStore.self) private var store
    let onAddTapped: () -> Void
    @State private var editingItem: InventoryItem?
    @State private var searchText = ""
    /// Item whose "−" would reach zero; removal is confirmed first.
    @State private var pendingRemoval: InventoryItem?
    @State private var plusTick = 0
    @State private var minusTick = 0

    private struct CategoryGroup: Identifiable {
        let category: FoodCategory
        let items: [InventoryItem]
        var id: FoodCategory { category }
    }

    private var grouped: [CategoryGroup] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let visible = query.isEmpty
            ? store.inventory
            : store.inventory.filter {
                TextSearch.matches($0.displayName, query: query) || TextSearch.matches($0.normalizedName, query: query)
            }
        let byCategory = Dictionary(grouping: visible, by: \.category)
        return FoodCategory.allCases.compactMap { category in
            guard let items = byCategory[category], !items.isEmpty else { return nil }
            return CategoryGroup(category: category, items: items.sorted { TurkishCollation.areInIncreasingOrder($0.displayName, $1.displayName) })
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if store.inventory.isEmpty {
                    EmptyStateView(
                        symbol: "refrigerator",
                        title: "Dolabın boş",
                        message: "Evdeki malzemeleri ekle, sana uygun tarifleri bulalım.",
                        actionTitle: "Malzeme ekle",
                        action: onAddTapped
                    )
                } else {
                    list
                }
            }
            .background(Color.paper.ignoresSafeArea())
            .navigationTitle("Dolabım")
            .toolbar {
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

    private var list: some View {
        List {
            ForEach(grouped) { group in
                Section {
                    ForEach(group.items) { item in
                        HStack(spacing: 6) {
                            Button {
                                editingItem = item
                            } label: {
                                InventoryRow(item: item)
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
                    .onDelete { offsets in
                        store.removeInventory(ids: Set(offsets.map { group.items[$0].id }))
                    }
                } header: {
                    SectionHeading(title: group.category.displayName, trailing: "\(group.items.count)")
                        .textCase(nil)
                }
            }
        }
        .paperBackground()
        .searchable(text: $searchText, prompt: "Dolabında ara")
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
            button("minus", label: "\(item.displayName) azalt", id: "inventory_minus_\(slug)", action: onMinus)
                .opacity(item.quantity == nil ? 0 : 1)
                .disabled(item.quantity == nil)
                .accessibilityHidden(item.quantity == nil)
            button("plus", label: "\(item.displayName) artır", id: "inventory_plus_\(slug)", action: onPlus)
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

    var body: some View {
        HStack(spacing: 12) {
            IngredientThumbnail(normalizedName: item.normalizedName, category: item.category)
            Text(item.displayName)
                .foregroundStyle(Color.ink)
            Spacer()
            Text(item.quantityText ?? "Miktar yok")
                .font(.subheadline)
                .monospacedDigit()
                .contentTransition(.numericText())
                .foregroundStyle(item.quantityText == nil ? Color.inkSoft : Color.inkSoft)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Düzenlemek için dokun; miktarı yanındaki − / + ile değiştir")
    }
}
