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
                            Image(systemName: "plus")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(Color.paper)
                                .frame(width: 32, height: 32)
                                .background(Color.ink, in: Circle())
                                .frame(width: 44, height: 44)
                        }
                        .buttonStyle(.plain)
                        .disabled(newItemText.trimmingCharacters(in: .whitespaces).isEmpty)
                        .accessibilityLabel("Listeye ekle")
                    }
                    .listRowBackground(Color.card)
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
                    Section {
                        ForEach(pending) { row($0) }
                            .onDelete { delete($0, from: pending) }
                    } header: {
                        SectionHeading(title: "Alınacaklar", trailing: "\(pending.count)").textCase(nil)
                    }
                }
                if !purchased.isEmpty {
                    Section {
                        ForEach(purchased) { row($0) }
                            .onDelete { delete($0, from: purchased) }
                        Button {
                            store.moveToInventory(purchased)
                        } label: {
                            Label("Alınanları dolabıma ekle", systemImage: "arrow.down.to.line")
                                .font(.body.weight(.semibold))
                                .foregroundStyle(Color.tomato)
                        }
                        .listRowBackground(Color.card)
                        .accessibilityIdentifier("move_purchased")
                    } header: {
                        SectionHeading(title: "Alındı", trailing: "\(purchased.count)").textCase(nil)
                    }
                }
            }
            .paperBackground()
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
                    .foregroundStyle(item.isChecked ? Color.olive : Color.inkSoft)
                    .font(.system(size: 22))
                    .contentTransition(.symbolEffect(.replace))
                IngredientThumbnail(
                    normalizedName: item.normalizedName,
                    category: CategoryGuesser.guess(item.normalizedName),
                    size: 32
                )
                .opacity(item.isChecked ? 0.5 : 1)
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.displayName)
                        .foregroundStyle(item.isChecked ? Color.inkSoft : Color.ink)
                        .strikethrough(item.isChecked, color: Color.inkSoft)
                    if let title = item.recipeTitle {
                        Text(title).font(.caption).foregroundStyle(Color.inkSoft)
                    }
                }
                Spacer()
                if let amount = item.quantityText {
                    Text(amount).monospacedDigit().foregroundStyle(Color.inkSoft)
                }
            }
            .padding(.vertical, 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(item.isChecked ? "Alındı" : "Alınacak")
        .listRowBackground(Color.card)
        .listRowSeparatorTint(Color.rule)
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
