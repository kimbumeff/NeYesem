import NeYesemCore
import SwiftUI

/// "Alışveriş" (docs/design/screens/shopping.md): a paper note. Big "2/7 alındı" counter with an
/// ink progress hairline, the add field, aisle index headings with full-width check rows, the
/// struck-through "Alındı" group and "Alınanları dolabıma ekle". No coral fill on this screen.
struct ShoppingView: View {
    @Environment(KitchenStore.self) private var store
    @Environment(AppAnalytics.self) private var analytics
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var newItemText = ""
    /// Items checked off since the strip appeared ("3 ürün alındı. Dolabına ekleyelim mi?").
    @State private var recentPurchaseIDs: [UUID] = []
    /// Restarts the strip's timer on every new check.
    @State private var stripToken: UUID?
    /// "3 ürün dolabına eklendi": confirms a move to the pantry (TestFlight: items vanished
    /// from the list without any sign of where they went).
    @State private var movedMessage: String?
    @State private var movedToken: UUID?
    @FocusState private var isInputFocused: Bool
    /// Pending items grouped by supermarket aisle (default) or in the order they were added.
    @AppStorage("shopping.groupByAisle") private var groupByAisle = true
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var chipTypeSize
    @State private var screenWidth: CGFloat = 0

    /// Wide iPad windows flow the aisles in two columns (shopping.md "iPad": ≥ 1000pt).
    private var isSpread: Bool {
        !chipTypeSize.isAccessibilitySize && SpreadLayout.isSpread(
            sizeClass: horizontalSizeClass,
            width: screenWidth,
            minimum: Theme.wideSpreadMinWidth
        )
    }

    private var pending: [ShoppingItem] { store.shopping.filter { !$0.isChecked } }
    private var aisleSections: [AisleSection<ShoppingItem>] { ShoppingShareText.sections(pending) }
    private var purchased: [ShoppingItem] { store.purchasedItems }
    private var canAdd: Bool { !newItemText.trimmingCharacters(in: .whitespaces).isEmpty }
    private var isAllDone: Bool { !store.shopping.isEmpty && pending.isEmpty }

    /// Recently checked items that are still checked (and not yet moved to the pantry).
    private var recentPurchases: [ShoppingItem] {
        store.shopping.filter { $0.isChecked && recentPurchaseIDs.contains($0.id) }
    }

    var body: some View {
        NavigationStack {
            List {
                if !store.shopping.isEmpty {
                    ShoppingCounter(done: purchased.count, total: store.shopping.count)
                        .shoppingListRow()
                        .listRowSeparator(.hidden)
                }
                inputRow
                    .shoppingListRow()
                    .listRowSeparator(.hidden)
                if !store.runningLow.isEmpty {
                    runningLowRow
                        .shoppingListRow()
                        .listRowSeparator(.hidden)
                }
                if !store.frequentPurchases.isEmpty {
                    frequentRow
                        .shoppingListRow()
                        .listRowSeparator(.hidden)
                }
                if store.shopping.isEmpty {
                    emptyBlock
                        .shoppingListRow()
                        .listRowSeparator(.hidden)
                }
                pendingSections
                if !purchased.isEmpty {
                    Section {
                        ForEach(purchased) { row($0) }
                        moveButton
                    } header: {
                        ShelfIndexHeader(title: String(appLocalized: "Alındı"), count: purchased.count)
                            .shoppingListRow()
                    }
                }
            }
            .listStyle(.plain)
            .contentMargins(.bottom, Space.s6, for: .scrollContent)
            .readableContentWidth(SpreadLayout.contentWidth(isSpread: isSpread))
            .readsWidth($screenWidth)
            .paperBackground()
            .motion(.settle, value: store.shopping)
            .sensoryFeedback(.selection, trigger: purchased.count)
            .navigationTitle("Alışveriş")
            .reviewPromptOpportunity(trigger: isAllDone, when: { $0 })
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    orderMenu
                    ShareLink(item: ShoppingShareText.text(for: pending)) {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .buttonStyle(IconButtonStyle())
                    .disabled(pending.isEmpty)
                    .accessibilityLabel("Listeyi paylaş")
                    .accessibilityIdentifier("shopping_share")
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                purchaseStrip
                movedConfirmation
            }
            .motion(.appear, value: stripToken)
            .motion(.appear, value: movedToken)
            .task(id: stripToken) { await expireStrip() }
            .task(id: movedToken) { await expireMovedConfirmation() }
            .sensoryFeedback(.success, trigger: movedToken) { _, new in new != nil }
        }
    }

    @ViewBuilder
    private var pendingSections: some View {
        if !pending.isEmpty {
            if groupByAisle, isSpread {
                aisleSpreadRow
            } else if groupByAisle {
                ForEach(aisleSections) { section in
                    Section {
                        ForEach(section.items) { row($0) }
                    } header: {
                        ShelfIndexHeader(title: section.aisle.title.localizedKey, count: section.items.count)
                            .accessibilityIdentifier("aisle_\(section.aisle.key)")
                            .shoppingListRow()
                    }
                }
            } else {
                Section {
                    ForEach(pending) { row($0) }
                } header: {
                    ShelfIndexHeader(title: String(appLocalized: "Alınacaklar"), count: pending.count)
                        .shoppingListRow()
                }
            }
        }
    }

    /// iPad: aisles flow down two columns in one list row (left: Manav, Fırın…; right: Süt…).
    /// Rows keep their identifiers; delete moves from swipe to each row's context menu.
    private var aisleSpreadRow: some View {
        let columns = ShoppingAisleSplit.columns(aisleSections)
        return SpreadColumns {
            aisleColumn(columns.leading)
        } trailing: {
            aisleColumn(columns.trailing)
        }
        .shoppingListRow()
        .listRowSeparator(.hidden)
    }

    private func aisleColumn(_ sections: [AisleSection<ShoppingItem>]) -> some View {
        VStack(alignment: .leading, spacing: Space.s4) {
            ForEach(sections) { section in
                VStack(alignment: .leading, spacing: 0) {
                    ShelfIndexHeader(title: section.aisle.title.localizedKey, count: section.items.count)
                        .accessibilityIdentifier("aisle_\(section.aisle.key)")
                    ForEach(section.items) { item in
                        row(item)
                        Rule(.hair)
                    }
                }
            }
        }
    }

    private func deleteButton(_ item: ShoppingItem) -> some View {
        Button("Sil", role: .destructive) {
            withAnimation(Motion.settle.animation(reduceMotion: reduceMotion)) {
                store.removeShopping(ids: [item.id])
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
            Image(systemName: "arrow.up.arrow.down")
                .fontWeight(.medium)
                .foregroundStyle(Color.ink)
                .frame(width: Theme.minHit, height: Theme.minHit)
        }
        .accessibilityLabel("Sıralama")
        .accessibilityValue(groupByAisle ? String(appLocalized: "Reyona göre") : String(appLocalized: "Eklenme sırası"))
        .accessibilityIdentifier("shopping_order")
    }

    /// ② the one container on this screen: a `raised` field; return adds and keeps focus.
    private var inputRow: some View {
        HStack(spacing: Space.s2) {
            TextField("Ürün ekle (ör. 2L süt)", text: $newItemText)
                .typeStyle(.body)
                .foregroundStyle(Color.ink)
                .focused($isInputFocused)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .onSubmit(addItem)
                .accessibilityIdentifier("shopping_input")
            Button(action: addItem) {
                Image(systemName: "plus")
            }
            .buttonStyle(IconButtonStyle())
            .disabled(!canAdd)
            .accessibilityLabel("Listeye ekle")
        }
        .shelfFieldSurface()
        .padding(.vertical, Space.s3)
    }

    /// "Sık aldıkların": products bought often that are not on the list or in the pantry; a tap
    /// adds one to the list (roadmap #59).
    /// "Bitiyor": staples under their usual minimum in the pantry, one tap to put on the list.
    private var runningLowRow: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            Kicker(String(appLocalized: "Bitiyor"))
            chipRail {
                    ForEach(store.runningLow) { item in
                        let name: String = IngredientNames.displayStored(item.displayName)
                        // "+ Süt · 200 ml": how much is left is the reason it is suggested.
                        let left: String = item.quantityText.map { " · " + $0 } ?? ""
                        SelectableChip(title: "+ " + name + left, isSelected: false) {
                            withAnimation(Motion.settle.animation(reduceMotion: reduceMotion)) {
                                store.addShopping(text: name)
                            }
                        }
                        .fixedSize(horizontal: !chipTypeSize.isAccessibilitySize, vertical: true)
                        .accessibilityLabel(Text("\(name) azalıyor, listeye ekle"))
                        .accessibilityValue(Text(verbatim: item.quantityText ?? ""))
                    }
            }
        }
        .padding(.bottom, Space.s2)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("shopping_running_low")
    }

    /// One-tap suggestion chips: a sideways rail, or stacked at AX sizes where a single chip
    /// ("+ Tereyağı · 80 g") is wider than the screen and would be cut off.
    @ViewBuilder
    private func chipRail<Chips: View>(@ViewBuilder _ chips: () -> Chips) -> some View {
        if chipTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: Space.s2) { chips() }
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Space.s2) { chips() }
            }
            .scrollClipDisabled()
        }
    }

    private var frequentRow: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            Kicker(String(appLocalized: "Sık aldıkların"))
            chipRail {
                    ForEach(store.frequentPurchases, id: \.displayName) { purchase in
                        SelectableChip(title: "+ " + purchase.displayName, isSelected: false) {
                            withAnimation(Motion.settle.animation(reduceMotion: reduceMotion)) {
                                store.addShopping(text: purchase.displayName)
                            }
                        }
                        .fixedSize(horizontal: !chipTypeSize.isAccessibilitySize, vertical: true)
                        .accessibilityLabel(Text("\(purchase.displayName) listeye ekle"))
                    }
            }
        }
        .padding(.bottom, Space.s2)
        .accessibilityIdentifier("shopping_frequent")
    }

    /// "Listen boş": a still life of groceries, serif title, reading text; the field above stays usable.
    private var emptyBlock: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            EmptyStill(EmptyStill.shopping)
            Text("Listen boş")
                .typeStyle(.title1)
                .foregroundStyle(Color.ink)
                .accessibilityAddTraits(.isHeader)
            Text("Ürünleri buradan ekleyebilir ya da bir tarifin eksiklerini tek dokunuşla listeye atabilirsin.")
                .typeStyle(.reading)
                .foregroundStyle(Color.inkSoft)
                .frame(maxWidth: Theme.readingWidth, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, Space.s8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// ⑥ ink secondary action under the "Alındı" group.
    private var moveButton: some View {
        Button {
            moveToPantry(purchased)
            clearStrip()
        } label: {
            HStack(spacing: Space.s2) {
                Text("Alınanları dolabıma ekle")
                Spacer(minLength: Space.s2)
                Text(verbatim: "\(purchased.count)")
                    .typeStyle(.numeralS)
                    .padding(.horizontal, Space.s3)
                    .frame(minHeight: Space.s10)
                    .background(Color.olive, in: RoundedRectangle(cornerRadius: Radius.control, style: .continuous))
                    .accessibilityHidden(true)
            }
            .typeStyle(.button)
            .foregroundStyle(Color.onInk)
            .padding(.leading, Space.s5)
            .padding(.trailing, Space.s2)
            .frame(maxWidth: .infinity, minHeight: Space.s12 + Space.s2)
            .background(Color.ink, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
            .padding(.vertical, Space.s3)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableRowStyle())
        .accessibilityIdentifier("move_purchased")
        .shoppingListRow()
        .listRowSeparator(.hidden)
    }

    private func row(_ item: ShoppingItem) -> some View {
        Button {
            toggle(item)
        } label: {
            ShoppingRowLabel(item: item)
        }
        .buttonStyle(PressableRowStyle())
        .accessibilityLabel(Text(verbatim: spokenLabel(item)))
        .accessibilityValue(item.isChecked ? String(appLocalized: "Alındı") : String(appLocalized: "Alınacak"))
        .accessibilityHint(Text("İşaretlemek için iki kez dokun"))
        .accessibilityIdentifier("shopping_row")
        // Swipe left to delete (full swipe works too); long press offers the same.
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive) {
                withAnimation(Motion.settle.animation(reduceMotion: reduceMotion)) {
                    store.removeShopping(ids: [item.id])
                }
            } label: {
                Label("Sil", systemImage: "trash")
            }
            .accessibilityIdentifier("shopping_row_delete")
        }
        .contextMenu { deleteButton(item) }
        .accessibilityAction(named: Text("Sil")) { store.removeShopping(ids: [item.id]) }
        .shoppingListRow()
    }

    /// "Domates, 1 kg, Menemen için".
    private func spokenLabel(_ item: ShoppingItem) -> String {
        var parts = [IngredientNames.displayStored(item.displayName)]
        if let amount = item.quantityText { parts.append(amount) }
        if let title = item.recipeTitle { parts.append(String(appLocalized: "\(title) için")) }
        return parts.joined(separator: ", ")
    }

    // MARK: Purchase strip

    @ViewBuilder
    private var purchaseStrip: some View {
        let items = recentPurchases
        if stripToken != nil, !items.isEmpty {
            ShelfToast(
                message: stripMessage(items),
                primary: ShelfToast.Action(
                    title: String(appLocalized: "Dolabıma ekle"),
                    spokenLabel: stripActionLabel(items)
                ) {
                    moveToPantry(items)
                    clearStrip()
                },
                secondary: ShelfToast.Action(title: String(appLocalized: "Şimdi değil")) {
                    clearStrip()
                }
            )
            .padding(.horizontal, Theme.screenMargin)
            .padding(.bottom, Space.s3)
            .readableContentWidth()
            .shelfToastTransition(reduceMotion: reduceMotion)
        }
    }

    private func stripMessage(_ items: [ShoppingItem]) -> String {
        if items.count == 1, let item = items.first {
            return String(appLocalized: "\(IngredientNames.displayStored(item.displayName)) alındı. Dolabına ekleyelim mi?")
        }
        return String(appLocalized: "\(items.count) ürün alındı. Dolabına ekleyelim mi?")
    }

    /// "Mercimek dolabıma ekle" / "3 ürünü dolabıma ekle" (UI tests look the button up by this).
    private func stripActionLabel(_ items: [ShoppingItem]) -> String {
        if items.count == 1, let item = items.first {
            return String(appLocalized: "\(IngredientNames.displayStored(item.displayName)) dolabıma ekle")
        }
        return String(appLocalized: "\(items.count) ürünü dolabıma ekle")
    }

    @ViewBuilder
    private var movedConfirmation: some View {
        if let movedMessage, stripToken == nil {
            ShelfToast(message: movedMessage)
                .padding(.horizontal, Theme.screenMargin)
                .padding(.bottom, Space.s3)
                .readableContentWidth()
                .shelfToastTransition(reduceMotion: reduceMotion)
                .accessibilityIdentifier("moved_to_pantry")
        }
    }

    /// Moves `items` to the pantry and says what happened. Items whose name is already in the
    /// pantry are merged into it (no new row), so the message tells that too.
    private func moveToPantry(_ items: [ShoppingItem]) {
        guard !items.isEmpty else { return }
        let rowsBefore = Self.rowCounts(store.inventory)
        withAnimation(Motion.settle.animation(reduceMotion: reduceMotion)) {
            store.moveToInventory(items)
        }
        // Merged = joined a row that was already in the pantry (items merging only with each
        // other do not count).
        let rowsAfter = Self.rowCounts(store.inventory)
        let merged = items.filter { item in
            let before = rowsBefore[item.normalizedName] ?? 0
            return before > 0 && rowsAfter[item.normalizedName] == before
        }.count
        analytics.log(.shoppingMovedToPantry(count: items.count))
        let message = Self.movedMessage(items: items, merged: merged)
        movedMessage = message
        movedToken = UUID()
        AccessibilityNotification.Announcement(message).post()
    }

    static func rowCounts(_ inventory: [InventoryItem]) -> [String: Int] {
        Dictionary(grouping: inventory, by: \.normalizedName).mapValues(\.count)
    }

    static func movedMessage(items: [ShoppingItem], merged: Int) -> String {
        if items.count == 1, let item = items.first {
            return merged > 0
                ? String(appLocalized: "\(IngredientNames.displayStored(item.displayName)) dolabındakiyle birleştirildi.")
                : String(appLocalized: "\(IngredientNames.displayStored(item.displayName)) dolabına eklendi.")
        }
        if merged > 0 {
            return String(appLocalized: "\(items.count) ürün dolabına eklendi, \(merged) tanesi dolabındakiyle birleşti.")
        }
        return String(appLocalized: "\(items.count) ürün dolabına eklendi.")
    }

    private func expireMovedConfirmation() async {
        guard movedToken != nil else { return }
        try? await Task.sleep(for: .seconds(ShelfToastTiming.seconds(ShelfToastTiming.shopping)))
        guard !Task.isCancelled else { return }
        movedMessage = nil
        movedToken = nil
    }

    private func expireStrip() async {
        guard stripToken != nil else { return }
        let seconds = ShelfToastTiming.seconds(ShelfToastTiming.shopping)
        try? await Task.sleep(for: .seconds(seconds))
        guard !Task.isCancelled else { return }
        clearStrip()
    }

    private func clearStrip() {
        stripToken = nil
        recentPurchaseIDs = []
    }

    // MARK: Actions

    private func toggle(_ item: ShoppingItem) {
        isInputFocused = false
        let wasPending = !item.isChecked
        withAnimation(Motion.strike.animation(reduceMotion: reduceMotion)) {
            store.toggleShopping(item)
        }
        if wasPending {
            recentPurchaseIDs.append(item.id)
            stripToken = UUID()
            let message = stripMessage(recentPurchases)
            AccessibilityNotification.Announcement(message).post()
        } else {
            recentPurchaseIDs.removeAll { $0 == item.id }
            if recentPurchaseIDs.isEmpty { stripToken = nil }
        }
    }

    private func addItem() {
        let text = newItemText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        withAnimation(Motion.settle.animation(reduceMotion: reduceMotion)) {
            store.addShopping(text: text)
        }
        newItemText = ""
        isInputFocused = true
    }

}

// MARK: - Aisle columns

/// Splits aisle sections into two columns of about the same height, keeping aisle order
/// (a header counts as one row).
enum ShoppingAisleSplit {
    static func columns<Item>(
        _ sections: [AisleSection<Item>]
    ) -> (leading: [AisleSection<Item>], trailing: [AisleSection<Item>]) {
        let total = sections.reduce(0) { $0 + $1.items.count + 1 }
        var splitIndex = sections.count
        var running = 0
        for (index, section) in sections.enumerated() {
            if running * 2 >= total {
                splitIndex = index
                break
            }
            running += section.items.count + 1
        }
        return (Array(sections[..<splitIndex]), Array(sections[splitIndex...]))
    }
}

// MARK: - Counter

/// One VoiceOver element for the count and progress bar.
private struct ShoppingCounter: View {
    let done: Int
    let total: Int

    private var fraction: CGFloat { total == 0 ? 0 : CGFloat(done) / CGFloat(total) }
    static let barHeight: CGFloat = 6

    @Environment(\.dynamicTypeSize) private var counterSize

    var body: some View {
        let complete = total > 0 && done == total
        let shape = RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
        VStack(alignment: .leading, spacing: Space.s1) {
            HStack(spacing: Space.s3) {
                if !counterSize.isAccessibilitySize {
                    Image(systemName: complete ? "checkmark.circle.fill" : "basket.fill")
                        .font(.title3)
                        .foregroundStyle(Color.olive)
                        .padding(Space.s2)
                        .background(Color.olive.opacity(0.10), in: Circle())
                }
                Text("\(total) üründen \(done) tanesi alındı")
                    .font(.system(.title3, design: .serif, weight: .semibold))
                    .foregroundStyle(Color.ink)
                    .countTransition(value: done)
                    .fixedSize(horizontal: false, vertical: true)
            }
            progressLine
                .padding(.top, Space.s2)
            if complete {
                Text("Liste tamam, hepsini aldın.")
                    .typeStyle(.reading)
                    .foregroundStyle(Color.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, Space.s2)
            }
        }
        .padding(Space.s3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.raised, in: shape)
        .overlay { shape.strokeBorder(complete ? Color.olive.opacity(0.32) : Color.rule, lineWidth: 1) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(total) üründen \(done) tanesi alındı")
    }

    private var progressLine: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.rule)
                Capsule()
                    .fill(Color.olive)
                    .frame(width: proxy.size.width * fraction)
            }
        }
        .frame(height: ShoppingCounter.barHeight)
        .motion(.count, value: done)
        .accessibilityHidden(true)
    }
}

// MARK: - Row

/// ShoppingRow: check circle, name (`body`, struck through and `inkSoft` once bought), the
/// recipe it came for, amount on the right. The whole row is the hit target.
private struct ShoppingRowLabel: View {
    let item: ShoppingItem

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var isAX: Bool { dynamicTypeSize.isAccessibilitySize }

    var body: some View {
        HStack(alignment: .center, spacing: Space.s3) {
            CheckCircle(isChecked: item.isChecked)
                .frame(width: Theme.minHit, height: Theme.minHit, alignment: .leading)
            if !isAX {
                PlateImage(ingredient: item.normalizedName, size: .xs)
                    .opacity(item.isChecked ? 0.5 : 1)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(IngredientNames.displayStored(item.displayName))
                    .typeStyle(.rowTitle)
                    .foregroundStyle(item.isChecked ? Color.inkSoft : Color.ink)
                    .strikethrough(item.isChecked, color: Color.inkSoft)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                if let title = item.recipeTitle {
                    Text("\(title) için")
                        .typeStyle(.footnote)
                        .foregroundStyle(Color.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if isAX, let amount = item.quantityText {
                    ShelfAmountText(text: amount, isDimmed: item.isChecked)
                }
            }
            if !isAX {
                Spacer(minLength: Space.s2)
                if let amount = item.quantityText {
                    ShelfAmountText(text: amount, isDimmed: item.isChecked)
                }
            }
        }
        .padding(.vertical, Space.s2)
        .frame(maxWidth: .infinity, minHeight: Theme.minRowHeight, alignment: .leading)
        .contentShape(Rectangle())
    }
}

private extension View {
    /// Plain list row on paper with the screen margin and a `rule` separator.
    func shoppingListRow() -> some View {
        self
            .listRowInsets(EdgeInsets(top: 0, leading: Theme.screenMargin, bottom: 0, trailing: Theme.screenMargin))
            .listRowBackground(Color.paper)
            .listRowSeparatorTint(Color.rule)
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
}

/// Plain-text export of the pending list, grouped by aisle, for the share sheet.
enum ShoppingShareText {
    static func sections(_ items: [ShoppingItem]) -> [AisleSection<ShoppingItem>] {
        AisleOrder.grouped(items: items, name: { $0.displayName })
    }

    /// "Alışveriş listesi\n\nManav\n• 3 adet domates\n…"
    static func text(for items: [ShoppingItem]) -> String {
        let blocks = sections(items).map { section in
            ([section.title.localizedKey] + section.items.map(line)).joined(separator: "\n")
        }
        return ([String(appLocalized: "Alışveriş listesi")] + blocks).joined(separator: "\n\n")
    }

    private static func line(_ item: ShoppingItem) -> String {
        let name = IngredientNames.displayStored(item.displayName)
        guard let amount = item.quantityText else { return "• \(name)" }
        return "• \(amount) \(name)"
    }
}
