import NeYesemCore
import SwiftUI

struct ShoppingView: View {
    @Environment(KitchenStore.self) private var store
    @State private var newItemText = ""
    @State private var justPurchased: ShoppingItem?
    @FocusState private var isInputFocused: Bool

    private var pending: [ShoppingItem] { store.shopping.filter { !$0.isChecked } }
    private var purchased: [ShoppingItem] { store.purchasedItems }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        TextField("Ürün ekle (ör. 2L süt)", text: $newItemText)
                            .focused($isInputFocused)
                            .autocorrectionDisabled()
                            .submitLabel(.done)
                            .onSubmit(addItem)
                            .accessibilityIdentifier("shopping_input")
                        Button(action: addItem) {
                            Image(systemName: "plus.circle.fill").font(.title2)
                        }
                        .disabled(newItemText.trimmingCharacters(in: .whitespaces).isEmpty)
                        .accessibilityLabel("Listeye ekle")
                    }
                }
                if store.shopping.isEmpty {
                    EmptyStateView(
                        symbol: "cart",
                        title: "Listen boş",
                        message: "Ürünleri buradan ekleyebilir ya da bir tarifin eksiklerini tek dokunuşla listeye atabilirsin."
                    )
                    .listRowBackground(Color.clear)
                }
                if !pending.isEmpty {
                    Section("Alınacaklar") {
                        ForEach(pending) { row($0) }
                            .onDelete { delete($0, from: pending) }
                    }
                }
                if !purchased.isEmpty {
                    Section {
                        ForEach(purchased) { row($0) }
                            .onDelete { delete($0, from: purchased) }
                        Button("Alınanları dolabıma ekle") { store.moveToInventory(purchased) }
                            .accessibilityIdentifier("move_purchased")
                    } header: {
                        Text("Alındı")
                    }
                }
            }
            .navigationTitle("Alışveriş")
            .confirmationDialog(
                "Dolabına ekleyelim mi?",
                isPresented: Binding(get: { justPurchased != nil }, set: { if !$0 { justPurchased = nil } }),
                titleVisibility: .visible,
                presenting: justPurchased
            ) { item in
                Button("\(item.displayName) dolabıma ekle") { store.moveToInventory([item]) }
                Button("Şimdi değil", role: .cancel) {}
            }
        }
    }

    private func row(_ item: ShoppingItem) -> some View {
        Button {
            isInputFocused = false
            let wasPending = !item.isChecked
            store.toggleShopping(item)
            if wasPending { justPurchased = item.toggled(at: Date()) }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: item.isChecked ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(item.isChecked ? Color.green : Color.secondary)
                    .font(.title3)
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.displayName)
                        .strikethrough(item.isChecked)
                    if let title = item.recipeTitle {
                        Text(title).font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if let amount = item.quantityText {
                    Text(amount).foregroundStyle(.secondary)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(item.isChecked ? "Alındı" : "Alınacak")
        .accessibilityIdentifier("shopping_row")
    }

    private func addItem() {
        let text = newItemText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        store.addShopping(text: text)
        newItemText = ""
        isInputFocused = true
    }

    private func delete(_ offsets: IndexSet, from items: [ShoppingItem]) {
        store.removeShopping(ids: Set(offsets.map { items[$0].id }))
    }
}
