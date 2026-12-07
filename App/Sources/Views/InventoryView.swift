import NeYesemCore
import SwiftUI

struct InventoryView: View {
    @Environment(KitchenStore.self) private var store
    let onAddTapped: () -> Void
    @State private var editingItem: InventoryItem?
    @State private var searchText = ""

    private struct CategoryGroup: Identifiable {
        let category: FoodCategory
        let items: [InventoryItem]
        var id: FoodCategory { category }
    }

    private var grouped: [CategoryGroup] {
        let query = TextNormalizer.normalize(searchText)
        let visible = query.isEmpty
            ? store.inventory
            : store.inventory.filter { $0.normalizedName.contains(query) }
        let byCategory = Dictionary(grouping: visible, by: \.category)
        return FoodCategory.allCases.compactMap { category in
            guard let items = byCategory[category], !items.isEmpty else { return nil }
            return CategoryGroup(category: category, items: items.sorted { $0.displayName < $1.displayName })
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
            .navigationTitle("Dolabım")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: onAddTapped) { Image(systemName: "plus") }
                        .accessibilityLabel("Malzeme ekle")
                        .accessibilityIdentifier("inventory_add")
                }
            }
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
                        Button {
                            editingItem = item
                        } label: {
                            InventoryRow(item: item)
                        }
                        .buttonStyle(.plain)
                    }
                    .onDelete { offsets in
                        store.removeInventory(ids: Set(offsets.map { group.items[$0].id }))
                    }
                } header: {
                    Label(group.category.displayName, systemImage: group.category.symbolName)
                }
            }
        }
        .searchable(text: $searchText, prompt: "Dolabında ara")
    }
}

struct InventoryRow: View {
    let item: InventoryItem

    var body: some View {
        HStack {
            Text(item.displayName)
            Spacer()
            Text(item.quantityText ?? "Miktar belirtilmedi")
                .font(.subheadline)
                .foregroundStyle(item.quantityText == nil ? .tertiary : .secondary)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Düzenlemek için dokun")
    }
}
