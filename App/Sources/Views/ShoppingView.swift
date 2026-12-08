import NeYesemCore
import SwiftUI

struct ShoppingView: View {
    @Environment(KitchenStore.self) private var store
    @State private var newItemText = ""
    @State private var justPurchased: ShoppingItem?
    @State private var showsListDone = false
    @FocusState private var isInputFocused: Bool
    /// Pending items grouped by supermarket aisle (default) or in the order they were added.
    @AppStorage("shopping.groupByAisle") private var groupByAisle = true

    private var pending: [ShoppingItem] { store.shopping.filter { !$0.isChecked } }
    private var aisleSections: [AisleSection<ShoppingItem>] { ShoppingShareText.sections(pending) }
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
                        title: String(localized: "Listen boş"),
                        message: String(localized: "Ürünleri buradan ekleyebilir ya da bir tarifin eksiklerini tek dokunuşla listeye atabilirsin."),
                        tint: .olive
                    )
                    .listRowBackground(Color.clear)
                }
                if !pending.isEmpty {
                    if groupByAisle {
                        ForEach(aisleSections) { section in
                            Section {
                                ForEach(section.items) { row($0) }
                                    .onDelete { delete($0, from: section.items) }
                            } header: {
                                AisleHeading(aisle: section.aisle, count: section.items.count)
                                    .textCase(nil)
                            }
                        }
                    } else {
                        Section {
                            ForEach(pending) { row($0) }
                                .onDelete { delete($0, from: pending) }
                        } header: {
                            SectionHeading(title: String(localized: "Alınacaklar"), trailing: "\(pending.count)",
                                           symbol: "cart.fill", tint: .tomato)
                                .textCase(nil)
                        }
                    }
                }
                if !purchased.isEmpty {
                    Section {
                        ForEach(purchased) { row($0) }
                            .onDelete { delete($0, from: purchased) }
                        moveButton
                    } header: {
                        SectionHeading(title: String(localized: "Alındı"), trailing: "\(purchased.count)",
                                       symbol: "checkmark.seal.fill", tint: .olive)
                            .textCase(nil)
                    }
                }
            }
            .readableContentWidth()
            .paperBackground()
            .animation(.spring(response: 0.4, dampingFraction: 0.85), value: store.shopping)
            .sensoryFeedback(.selection, trigger: purchased.count)
            .navigationTitle("Alışveriş")
            .onChange(of: purchased.count) { old, new in
                if new > old, new > 0, new == store.shopping.count { showsListDone = true }
            }
            .celebration(isPresented: $showsListDone, message: String(localized: "Liste tamam! Hepsini aldın 🛒"))
            .reviewPromptOpportunity(trigger: showsListDone, when: { !$0 })
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if !pending.isEmpty {
                        ShareLink(item: ShoppingShareText.text(for: pending)) {
                            Image(systemName: "square.and.arrow.up")
                        }
                        .accessibilityLabel("Listeyi paylaş")
                        .accessibilityIdentifier("shopping_share")
                    }
                    orderMenu
                }
            }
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

    /// "Reyona göre" / "Eklenme sırası" switch for the pending items.
    private var orderMenu: some View {
        Menu {
            Picker("Sıralama", selection: $groupByAisle) {
                Label("Reyona göre", systemImage: "square.grid.2x2").tag(true)
                Label("Eklenme sırası", systemImage: "clock").tag(false)
            }
        } label: {
            Image(systemName: groupByAisle ? "square.grid.2x2" : "clock")
        }
        .accessibilityLabel("Sıralama")
        .accessibilityValue(groupByAisle ? String(localized: "Reyona göre") : String(localized: "Eklenme sırası"))
        .accessibilityIdentifier("shopping_order")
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
        .accessibilityValue(item.isChecked ? String(localized: "Alındı") : String(localized: "Alınacak"))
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

/// Aisle section title: emoji, name and how many items wait there.
private struct AisleHeading: View {
    let aisle: StoreAisle
    let count: Int

    var body: some View {
        HStack(spacing: 8) {
            Text(aisle.emoji)
                .font(.system(size: 18))
                .frame(width: 30, height: 30)
                .background(Circle().fill(aisle.tint.opacity(0.16)))
                .accessibilityHidden(true)
            Text(aisle.title.localizedKey)
                .font(.display(19))
                .foregroundStyle(Color.ink)
            Spacer()
            Text("\(count)")
                .font(.system(.subheadline, design: .rounded, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(aisle.tint)
                .padding(.horizontal, 9)
                .padding(.vertical, 2)
                .background(aisle.tint.opacity(0.12), in: Capsule())
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(aisle.title.localizedKey)
        .accessibilityValue("\(count) ürün")
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("aisle_\(aisle.key)")
    }
}

extension StoreAisle {
    /// Stable ASCII key for accessibility identifiers ("aisle_manav").
    var key: String {
        switch self {
        case .manav: return "manav"
        case .kasapSarkuteri: return "kasap"
        case .sutKahvaltilik: return "sut"
        case .firin: return "firin"
        case .kuruGidaBakliyat: return "kurugida"
        case .baharatSos: return "baharat"
        case .dondurulmus: return "dondurulmus"
        case .icecek: return "icecek"
        case .temizlikDiger: return "diger"
        }
    }

    var emoji: String {
        switch self {
        case .manav: return "🥬"
        case .kasapSarkuteri: return "🥩"
        case .sutKahvaltilik: return "🧀"
        case .firin: return "🥖"
        case .kuruGidaBakliyat: return "🌾"
        case .baharatSos: return "🧂"
        case .dondurulmus: return "🧊"
        case .icecek: return "🥤"
        case .temizlikDiger: return "🧽"
        }
    }

    var tint: Color {
        switch self {
        case .manav: return .olive
        case .kasapSarkuteri: return .tomato
        case .sutKahvaltilik: return .saffron
        case .firin: return .amber
        case .kuruGidaBakliyat: return .amber
        case .baharatSos: return .tomato
        case .dondurulmus: return .plum
        case .icecek: return .plum
        case .temizlikDiger: return .inkSoft
        }
    }
}

/// Plain-text export of the pending list, grouped by aisle, for the share sheet.
enum ShoppingShareText {
    static func sections(_ items: [ShoppingItem]) -> [AisleSection<ShoppingItem>] {
        AisleOrder.grouped(items: items, name: { $0.displayName })
    }

    /// "🛒 Alışveriş listesi\n\nManav\n• 3 adet domates\n…"
    static func text(for items: [ShoppingItem]) -> String {
        let blocks = sections(items).map { section in
            ([section.title.localizedKey] + section.items.map(line)).joined(separator: "\n")
        }
        return ([String(localized: "🛒 Alışveriş listesi")] + blocks).joined(separator: "\n\n")
    }

    private static func line(_ item: ShoppingItem) -> String {
        let name = item.displayName.lowercased(with: Locale(identifier: "tr_TR"))
        guard let amount = item.quantityText else { return "• \(name)" }
        return "• \(amount) \(name)"
    }
}
