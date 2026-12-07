import NeYesemCore
import SwiftUI

struct ShoppingView: View {
    @Environment(KitchenStore.self) private var store
    @State private var newItemText = ""
    @State private var justPurchased: ShoppingItem?
    @FocusState private var isInputFocused: Bool

    private var pending: [ShoppingItem] { store.shopping.filter { !$0.isChecked } }
    private var purchased: [ShoppingItem] { store.purchasedItems }
    private var canAdd: Bool { !newItemText.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    inputRow
                        .listRowBackground(Color.card)
                    if !store.shopping.isEmpty {
                        ShoppingProgressCard(done: purchased.count, total: store.shopping.count)
                            .listRowBackground(Color.clear)
                            .listRowInsets(EdgeInsets(top: 12, leading: 0, bottom: 0, trailing: 0))
                    }
                }
                if store.shopping.isEmpty {
                    EmptyStateView(
                        symbol: "cart",
                        title: "Listen boş",
                        message: "Ürünleri buradan ekleyebilir ya da bir tarifin eksiklerini tek dokunuşla listeye atabilirsin.",
                        tint: .olive
                    )
                    .listRowBackground(Color.clear)
                }
                if !pending.isEmpty {
                    Section {
                        ForEach(pending) { row($0) }
                            .onDelete { delete($0, from: pending) }
                    } header: {
                        SectionHeading(title: "Alınacaklar", trailing: "\(pending.count)",
                                       symbol: "cart.fill", tint: .tomato)
                            .textCase(nil)
                    }
                }
                if !purchased.isEmpty {
                    Section {
                        ForEach(purchased) { row($0) }
                            .onDelete { delete($0, from: purchased) }
                        moveButton
                    } header: {
                        SectionHeading(title: "Alındı", trailing: "\(purchased.count)",
                                       symbol: "checkmark.seal.fill", tint: .olive)
                            .textCase(nil)
                    }
                }
            }
            .paperBackground()
            .animation(.spring(response: 0.4, dampingFraction: 0.85), value: store.shopping)
            .sensoryFeedback(.selection, trigger: purchased.count)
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

    private var inputRow: some View {
        HStack {
            Image(systemName: "basket.fill")
                .foregroundStyle(Color.saffron)
                .accessibilityHidden(true)
            TextField("Ürün ekle (ör. 2L süt)", text: $newItemText)
                .focused($isInputFocused)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .onSubmit(addItem)
                .accessibilityIdentifier("shopping_input")
            Button(action: addItem) {
                Image(systemName: "plus")
                    .font(.system(size: 16, weight: .heavy))
                    .foregroundStyle(Color.white)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(canAdd ? Theme.tomatoGradient : LinearGradient(
                        colors: [Color.inkSoft.opacity(0.5)], startPoint: .top, endPoint: .bottom
                    )))
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(PressableCardStyle())
            .disabled(!canAdd)
            .accessibilityLabel("Listeye ekle")
        }
    }

    private var moveButton: some View {
        Button {
            store.moveToInventory(purchased)
        } label: {
            Label("Alınanları dolabıma ekle", systemImage: "refrigerator.fill")
                .font(.system(.body, design: .rounded, weight: .bold))
                .foregroundStyle(Color.olive)
        }
        .listRowBackground(Color.olive.opacity(0.1))
        .accessibilityIdentifier("move_purchased")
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
                    .foregroundStyle(item.isChecked ? Color.olive : Color.inkSoft.opacity(0.6))
                    .font(.system(size: 24))
                    .contentTransition(.symbolEffect(.replace))
                IngredientThumbnail(
                    normalizedName: item.normalizedName,
                    category: CategoryGuesser.guess(item.normalizedName),
                    size: 40
                )
                .opacity(item.isChecked ? 0.5 : 1)
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.displayName)
                        .font(.body.weight(.medium))
                        .foregroundStyle(item.isChecked ? Color.inkSoft : Color.ink)
                        .strikethrough(item.isChecked, color: Color.inkSoft)
                    if let title = item.recipeTitle {
                        Label(title, systemImage: "fork.knife")
                            .font(.caption)
                            .foregroundStyle(Color.tomato.opacity(item.isChecked ? 0.5 : 0.9))
                    }
                }
                Spacer()
                if let amount = item.quantityText {
                    Text(amount)
                        .font(.system(.subheadline, design: .rounded, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(Color.inkSoft)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.well, in: Capsule())
                }
            }
            .padding(.vertical, 3)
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

/// "3 / 5 alındı" with a filling olive bar and an encouraging line.
private struct ShoppingProgressCard: View {
    let done: Int
    let total: Int

    private var fraction: CGFloat { total == 0 ? 0 : CGFloat(done) / CGFloat(total) }

    var body: some View {
        HStack(spacing: 14) {
            Text(done == total ? "🎉" : "🛒")
                .font(.system(size: 28))
                .frame(width: 52, height: 52)
                .background(Circle().fill(Color.saffron.opacity(0.18)))
            VStack(alignment: .leading, spacing: 6) {
                Text(done == total ? "Hepsi alındı!" : "\(done) / \(total) alındı")
                    .font(.system(.headline, design: .rounded, weight: .bold))
                    .foregroundStyle(Color.ink)
                    .monospacedDigit()
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.well)
                        Capsule()
                            .fill(LinearGradient(colors: [Color.saffron, Color.olive],
                                                 startPoint: .leading, endPoint: .trailing))
                            .frame(width: max(8, proxy.size.width * fraction))
                    }
                }
                .frame(height: 8)
                .animation(.spring(response: 0.5, dampingFraction: 0.8), value: done)
            }
        }
        .padding(14)
        .cardSurface()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(total) üründen \(done) tanesi alındı")
    }
}
