import NeYesemCore
import SwiftUI

/// "Dolabım" (docs/design/screens/pantry.md): a one-line summary, the "price card" list of items
/// that are about to go off, then the calm category index with inline − / + per row. The sort
/// menu also switches to the "Raf" layout (`PantryShelfView`, shelves by storage place).
struct InventoryView: View {
    @Environment(KitchenStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var summarySize
    let onAddTapped: () -> Void
    @State private var editingItem: InventoryItem?
    @State private var showsInputHub = false
    @State private var showsChef = false
    @State private var searchText = ""
    @State private var toast: PantryToastNote?
    @State private var plusTick = 0
    @State private var minusTick = 0
    /// false: sections by category; true: one list ordered by expiry date.
    @AppStorage("inventory.sortByExpiry") private var sortByExpiry = false
    /// true: the "Raf" layout (shelves by storage place); false: the list (default).
    @AppStorage("inventory.shelfLayout") private var showsShelves = false
    /// Bulk edit (roadmap #64): "Seç" turns the list into a multi-select.
    @State private var editMode: EditMode = .inactive
    @State private var selection = Set<UUID>()

    /// Days within which an item counts as "bu hafta bitmeli" in the summary line.
    private static let weekDays = 6

    private struct ItemGroup: Identifiable {
        let id: String
        let title: String
        let items: [InventoryItem]
        let style: PantryRowStyle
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
        let soonIds = Set(store.expiringSoon.map(\.id))
        let rest = store.inventory.filter { !soonIds.contains($0.id) && matchesSearch($0) }
        let soonGroup = soon.isEmpty ? [] : [ItemGroup(
            id: "soon", title: String(appLocalized: "Yakında bozulacaklar"), items: soon, style: .priceCard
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
                items: items.sorted { TurkishCollation.areInIncreasingOrder($0.displayName, $1.displayName) },
                style: .ruled
            )
        }
    }

    /// Dated items soonest first in the price-card pattern; items without a date go last
    /// ("Tarih yok"), alphabetically, in the calm ruled pattern.
    private func byExpiry(_ items: [InventoryItem]) -> [ItemGroup] {
        let dated = items
            .compactMap { item -> (item: InventoryItem, expiry: Date)? in
                guard let expiry = store.expiry(of: item) else { return nil }
                return (item, expiry)
            }
            .sorted { lhs, rhs in
                if lhs.expiry != rhs.expiry { return lhs.expiry < rhs.expiry }
                return TurkishCollation.areInIncreasingOrder(lhs.item.displayName, rhs.item.displayName)
            }
            .map { $0.item }
        let undated = items
            .filter { store.expiry(of: $0) == nil }
            .sorted { TurkishCollation.areInIncreasingOrder($0.displayName, $1.displayName) }
        var result: [ItemGroup] = []
        if !dated.isEmpty {
            result.append(ItemGroup(id: "byExpiry", title: String(appLocalized: "Son kullanma tarihine göre"), items: dated, style: .priceCard))
        }
        if !undated.isEmpty {
            result.append(ItemGroup(id: "noDate", title: String(appLocalized: "Tarih yok"), items: undated, style: .ruled))
        }
        return result
    }

    /// "Bu ay 12 ürünü bitirdin · 2 tanesi bozuldu" (roadmap #62); nil before anything happened.
    private var monthText: String? {
        let outcome = store.monthOutcome
        let used: Int = outcome.usedUp
        let wasted: Int = outcome.wasted
        guard used + wasted > 0 else { return nil }
        if wasted == 0 {
            return String(appLocalized: "Bu ay \(used) ürünü bitirdin, hiçbiri bozulmadı.")
        }
        return String(appLocalized: "Bu ay \(used) ürünü bitirdin · \(wasted) tanesi bozuldu")
    }

    /// The pantry as plain text for sharing (roadmap #65): "Dolabım · 12 ürün", then by category.
    private var shareText: String {
        var lines = [String(appLocalized: "Dolabım · \(store.inventory.count) ürün")]
        let byCategory = Dictionary(grouping: store.inventory, by: \.category)
        for category in FoodCategory.allCases {
            guard let items = byCategory[category], !items.isEmpty else { continue }
            lines.append("")
            lines.append(category.displayName.localizedKey)
            for item in items.sorted(by: { TurkishCollation.areInIncreasingOrder($0.displayName, $1.displayName) }) {
                lines.append("• " + [IngredientNames.displayStored(item.displayName), item.quantityText].compactMap { $0 }.joined(separator: ", "))
            }
        }
        return lines.joined(separator: "\n")
    }

    /// "38 ürün · 3 tanesi bu hafta bitmeli" / "38 ürün · acil bir şey yok".
    private func summaryText(thisWeek: Int) -> String {
        let total = store.inventory.count
        guard thisWeek > 0 else { return String(appLocalized: "\(total) ürün · acil bir şey yok") }
        return String(appLocalized: "\(total) ürün · \(thisWeek) tanesi bu hafta bitmeli")
    }

    var body: some View {
        NavigationStack {
            Group {
                if store.inventory.isEmpty {
                    PantryEmptyBlock(onAdd: onAddTapped, onHub: { showsInputHub = true })
                } else if showsShelves {
                    shelfLayout
                } else {
                    list
                }
            }
            .background(Color.paper.ignoresSafeArea())
            .navigationTitle("Dolabım")
            .toolbar { toolbarContent }
            .sensoryFeedback(.increase, trigger: plusTick)
            .sensoryFeedback(.decrease, trigger: minusTick)
            // The shelf layout has no selection; do not come back to the list still selecting.
            .onChange(of: showsShelves) { _, _ in finishBulk() }
            .sheet(isPresented: $showsInputHub) { PantryInputHub() }
            .sheet(isPresented: $showsChef) { ChefView(startsWithUseSoon: true) }
            .sheet(item: $editingItem) { item in
                NavigationStack {
                    ItemEditorView(mode: .edit(item)) {}
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("Vazgeç") { editingItem = nil }
                            }
                        }
                }
                .presentationDragIndicator(.visible)
            }
        }
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: horizontalSizeClass == .regular ? .topBarTrailing : .topBarLeading) {
            NavigationLink {
                CookHistoryView()
            } label: {
                Image(systemName: "clock.arrow.circlepath")
            }
            .buttonStyle(IconButtonStyle())
            .accessibilityLabel("Pişirdiklerim")
            .accessibilityIdentifier("inventory_cook_history")
        }
        if !store.inventory.isEmpty, !showsShelves {
            ToolbarItem(placement: .topBarTrailing) {
                Button(editMode.isEditing ? String(appLocalized: "Bitti") : String(appLocalized: "Seç")) {
                    withAnimation(Motion.state.animation(reduceMotion: reduceMotion)) {
                        editMode = editMode.isEditing ? .inactive : .active
                        selection = []
                    }
                }
                .accessibilityIdentifier("inventory_select")
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            sortMenu
        }
        // Give Add its own side on iPad, away from the tab strip overflow.
        ToolbarItem(placement: horizontalSizeClass == .regular ? .topBarLeading : .topBarTrailing) {
            Button(action: onAddTapped) {
                Image(systemName: "plus")
            }
            .buttonStyle(IconButtonStyle())
            .accessibilityLabel("Malzeme ekle")
            .accessibilityIdentifier("inventory_add")
        }
    }

    private var sortMenu: some View {
        Menu {
            Picker("Görünüm", selection: $showsShelves) {
                Label("Liste", systemImage: "list.bullet").tag(false)
                Label("Raf", systemImage: "refrigerator").tag(true)
            }
            .accessibilityIdentifier("inventory_layout")
            if !showsShelves {
                Picker("Sıralama", selection: $sortByExpiry) {
                    Label("Kategoriye göre", systemImage: "square.grid.2x2").tag(false)
                    Label("Son kullanma tarihine göre", systemImage: "calendar").tag(true)
                }
            }
            if !store.inventory.isEmpty {
                ShareLink(item: shareText) {
                    Label("Dolabı paylaş", systemImage: "square.and.arrow.up")
                }
            }
        } label: {
            Image(systemName: "arrow.up.arrow.down")
                .fontWeight(.medium)
                .foregroundStyle(Color.ink)
                .frame(width: Theme.minHit, height: Theme.minHit)
        }
        .accessibilityLabel("Sıralama")
        .accessibilityIdentifier("inventory_sort")
    }

    // MARK: List

    private var list: some View {
        let currentGroups = groups
        return List(selection: $selection) {
            // While selecting, only item rows (the ones with a selection id) are shown.
            if query.isEmpty, !editMode.isEditing {
                summaryRow
            }
            ForEach(currentGroups) { group in
                Section {
                    ForEach(group.items) { item in
                        row(item, style: group.style)
                    }
                    if group.id == "soon", query.isEmpty, !editMode.isEditing {
                        cookSuggestionRow
                    }
                } header: {
                    header(for: group)
                }
            }
            if !query.isEmpty, currentGroups.isEmpty {
                noResultsRow
            }
        }
        .listStyle(.plain)
        .contentMargins(.bottom, Space.s6, for: .scrollContent)
        .environment(\.editMode, $editMode)
        .safeAreaInset(edge: .bottom) {
            if editMode.isEditing, !visibleSelection(in: currentGroups).isEmpty {
                bulkBar(chosen: visibleSelection(in: currentGroups))
            }
        }
        .readableContentWidth()
        .paperBackground()
        // Always a visible field under the title: iOS 27's automatic placement hides it behind
        // a toolbar magnifier, which made pantry search hard to find.
        .searchable(
            text: $searchText,
            placement: .navigationBarDrawer(displayMode: .always),
            prompt: "Dolabında ara"
        )
        .safeAreaInset(edge: .bottom, spacing: 0) { toastStrip }
        .motion(.appear, value: toast?.id)
        .task(id: toast?.id) { await expireToast() }
    }

    /// Bulk actions for the selected rows: freeze or remove them all.
    /// Selected rows the user can still see: search hides rows and sync can remove items, so
    /// the bar never acts on something that is not on screen.
    private func visibleSelection(in groups: [ItemGroup]) -> Set<UUID> {
        let visible = Set(groups.flatMap { $0.items.map(\.id) })
        return selection.intersection(visible)
    }

    private func bulkBar(chosen: Set<UUID>) -> some View {
        HStack(spacing: Space.s3) {
            Button {
                let items = store.inventory.filter { chosen.contains($0.id) && $0.storage != .dondurucu }
                withAnimation(Motion.settle.animation(reduceMotion: reduceMotion)) {
                    store.freeze(items)
                }
                finishBulk()
            } label: {
                Label("Dondur", systemImage: "snowflake")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(SecondaryButtonStyle())
            .accessibilityIdentifier("inventory_bulk_freeze")
            Button(role: .destructive) {
                withAnimation(Motion.settle.animation(reduceMotion: reduceMotion)) {
                    store.removeInventory(ids: chosen)
                }
                minusTick += 1
                finishBulk()
            } label: {
                Text("\(chosen.count) ürünü çıkar")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(PrimaryButtonStyle())
            .accessibilityIdentifier("inventory_bulk_remove")
        }
        .padding(.horizontal, Theme.screenMargin)
        .padding(.vertical, Space.s3)
        .background(Color.paper.opacity(0.96).ignoresSafeArea())
    }

    private func finishBulk() {
        selection = []
        editMode = .inactive
    }

    /// "Raf": the summary card over the shelves; tap a tile to edit it.
    private var shelfLayout: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.s4) {
                summaryCard
                PantryShelfView(
                    items: store.inventory,
                    daysLeft: { store.daysLeft($0) },
                    onEdit: { editingItem = $0 }
                )
            }
            .screenMargin()
            .padding(.vertical, Space.s3)
        }
        .contentMargins(.bottom, Space.s6, for: .scrollContent)
        .readableContentWidth()
        .paperBackground()
    }

    private var summaryRow: some View {
        summaryCard
            .padding(.vertical, Space.s3)
            .pantryListRow()
            .listRowSeparator(.hidden)
    }

    /// v3: a warm card; tomato-tinted while something must be used this week.
    private var summaryCard: some View {
        let thisWeek = store.inventory.filter { (store.daysLeft($0) ?? Int.max) <= Self.weekDays }.count
        let hasUrgent = thisWeek > 0
        let tint = hasUrgent ? Color.accentPressed : Color.olive
        let shape = RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
        return HStack(spacing: Space.s3) {
            if !summarySize.isAccessibilitySize {
                Image(systemName: hasUrgent ? "clock.fill" : "leaf.fill")
                    .font(.title3)
                    .foregroundStyle(tint)
                    .padding(Space.s2)
                    .background(tint.opacity(0.10), in: Circle())
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: Space.s1) {
                Text(summaryText(thisWeek: thisWeek))
                    .typeStyle(.body)
                    .fontWeight(.semibold)
                    .foregroundStyle(hasUrgent ? Color.accentPressed : Color.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let monthText {
                    Text(monthText)
                        .typeStyle(.footnote)
                        .foregroundStyle(Color.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("inventory_month_outcome")
                }
            }
        }
        .padding(Space.s3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.raised, in: shape)
        .overlay { shape.strokeBorder(hasUrgent ? tint.opacity(0.32) : Color.rule, lineWidth: 1) }
    }

    @ViewBuilder
    private func header(for group: ItemGroup) -> some View {
        switch group.style {
        case .priceCard:
            SectionHeader(group.title)
                .textCase(nil)
                .padding(.top, Space.s2)
                .padding(.bottom, Space.s1)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("inventory_section_\(group.id)")
                .pantryListRow()
        case .ruled:
            ShelfIndexHeader(title: group.title, count: group.items.count)
                .padding(.top, Space.s2)
                .accessibilityIdentifier("inventory_section_\(group.id)")
                .pantryListRow()
        }
    }

    private func row(_ item: InventoryItem, style: PantryRowStyle) -> some View {
        PantryRow(
            item: item,
            daysLeft: store.daysLeft(item),
            style: style,
            isSelecting: editMode.isEditing,
            onEdit: { editingItem = item },
            onMinus: { decrease(item) },
            onPlus: { increase(item) }
        )
        .pantryListRow()
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive) {
                remove(item)
            } label: {
                Text("Çıkar")
            }
            .tint(Color.accent)
        }
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            Button {
                addToShopping(item)
            } label: {
                Text("Listeye ekle")
            }
            .tint(Color.cobalt)
            if item.storage != .dondurucu {
                Button {
                    freeze(item)
                } label: {
                    Label("Dondur", systemImage: "snowflake")
                }
                .tint(Color.inkSoft)
            }
            if item.storage != .dondurucu, !item.noExpiry {
                Button {
                    markOpened(item)
                } label: {
                    Label("Açtım", systemImage: "seal")
                }
                .tint(Color.mustard)
            }
        }
        .contextMenu {
            Button("Listeye ekle") { addToShopping(item) }
            if item.storage != .dondurucu {
                Button("Dondur") { freeze(item) }
            }
            if item.storage != .dondurucu, !item.noExpiry {
                Button("Açtım") { markOpened(item) }
            }
            Button("Düzenle") { editingItem = item }
            Button("Çıkar", role: .destructive) { remove(item) }
        }
    }

    /// "Bunlarla ne pişer? →" under the expiring items: opens the AI Chef with "Bozulacakları
    /// kullan" already on.
    private var cookSuggestionRow: some View {
        Button {
            showsChef = true
        } label: {
            HStack(spacing: Space.s1) {
                Text("Bunlarla ne pişer?")
                Image(systemName: "arrow.right")
                    .imageScale(.small)
                    .accessibilityHidden(true)
            }
        }
        .buttonStyle(TextButtonStyle())
        .pantryListRow()
        .listRowSeparator(.hidden)
    }

    /// "‘tahin’ dolabında yok." + add it to the list or the pantry.
    private var noResultsRow: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            Text(String(appLocalized: "‘\(query)’ dolabında yok."))
                .typeStyle(.reading)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: Space.s5) {
                Button("Listeye ekle") { addQueryToShopping() }
                    .buttonStyle(TextButtonStyle())
                Button("Dolaba ekle", action: onAddTapped)
                    .buttonStyle(TextButtonStyle())
            }
        }
        .padding(.vertical, Space.s4)
        .pantryListRow()
        .listRowSeparator(.hidden)
    }

    @ViewBuilder
    private var toastStrip: some View {
        if let toast {
            ShelfToast(message: toast.message, primary: toastPrimary(toast), secondary: toastSecondary(toast))
                .padding(.horizontal, Theme.screenMargin)
                .padding(.bottom, Space.s3)
                .readableContentWidth()
                .shelfToastTransition(reduceMotion: reduceMotion)
        }
    }

    private func toastPrimary(_ note: PantryToastNote) -> ShelfToast.Action? {
        switch note.kind {
        case .ranOut:
            return ShelfToast.Action(title: String(appLocalized: "Listeye ekle")) {
                store.addShopping(text: note.item.displayName)
                toast = nil
            }
        case .removed:
            return ShelfToast.Action(title: String(appLocalized: "Geri al")) {
                restore(note.item)
                toast = nil
            }
        case .listed, .frozen, .opened, .openedNoChange:
            return nil
        }
    }

    private func toastSecondary(_ note: PantryToastNote) -> ShelfToast.Action? {
        guard note.kind == .ranOut else { return nil }
        return ShelfToast.Action(title: String(appLocalized: "Geri al")) {
            restore(note.item)
            toast = nil
        }
    }

    private func show(_ note: PantryToastNote) {
        toast = note
        AccessibilityNotification.Announcement(note.message).post()
    }

    private func expireToast() async {
        guard toast != nil else { return }
        let seconds = ShelfToastTiming.seconds(ShelfToastTiming.base)
        try? await Task.sleep(for: .seconds(seconds))
        guard !Task.isCancelled else { return }
        toast = nil
    }

    // MARK: Actions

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
        withAnimation(Motion.settle.animation(reduceMotion: reduceMotion)) {
            store.setInventoryAmount(item, quantity: next, unit: portion.unit)
        }
        plusTick += 1
    }

    /// Reaching zero takes the item out and offers "Listeye ekle" / "Geri al" in a strip.
    private func decrease(_ item: InventoryItem) {
        guard let quantity = item.quantity else { return }
        let portion = step(for: item)
        let next = DefaultPortions.applying(-portion.step, to: quantity)
        withAnimation(Motion.settle.animation(reduceMotion: reduceMotion)) {
            store.setInventoryAmount(item, quantity: max(next, 0), unit: portion.unit)
        }
        minusTick += 1
        if next <= 0 {
            show(PantryToastNote(kind: .ranOut, item: item))
        }
    }

    private func freeze(_ item: InventoryItem) {
        withAnimation(Motion.settle.animation(reduceMotion: reduceMotion)) {
            store.freeze(item)
        }
        show(PantryToastNote(kind: .frozen, item: item))
    }

    private func markOpened(_ item: InventoryItem) {
        let changed = withAnimation(Motion.settle.animation(reduceMotion: reduceMotion)) {
            store.markOpened(item)
        }
        show(PantryToastNote(kind: changed ? .opened : .openedNoChange, item: item))
    }

    private func remove(_ item: InventoryItem) {
        withAnimation(Motion.settle.animation(reduceMotion: reduceMotion)) {
            store.removeInventory(ids: [item.id])
        }
        minusTick += 1
        show(PantryToastNote(kind: .removed, item: item))
    }

    /// Puts a removed item back with its amount, category, date and storage place.
    private func restore(_ item: InventoryItem) {
        withAnimation(Motion.settle.animation(reduceMotion: reduceMotion)) {
            store.restoreRemoved(item)
        }
    }

    private func addToShopping(_ item: InventoryItem) {
        store.addShopping(text: item.displayName)
        show(PantryToastNote(kind: .listed, item: item))
    }

    private func addQueryToShopping() {
        guard !query.isEmpty else { return }
        store.addShopping(text: query)
        searchText = ""
    }
}

// MARK: - Toast note

/// What the pantry strip says: an item ran out, was removed, or went onto the shopping list.
private struct PantryToastNote: Identifiable, Equatable {
    enum Kind: Equatable {
        case ranOut
        case removed
        case listed
        case frozen
        case opened
        case openedNoChange
    }

    let id = UUID()
    let kind: Kind
    let item: InventoryItem

    var message: String {
        let name = item.displayName
        switch kind {
        case .ranOut: return String(appLocalized: "\(name) bitti")
        case .removed: return String(appLocalized: "\(name) çıkarıldı")
        case .listed: return String(appLocalized: "\(name) listene eklendi")
        case .frozen: return String(appLocalized: "\(name) dondurucuya kondu, tarihi uzadı")
        case .opened: return String(appLocalized: "\(name) açıldı, tarihi güncellendi")
        case .openedNoChange: return String(appLocalized: "\(name) açılınca tarihi değişmiyor")
        }
    }
}

// MARK: - Row

private enum PantryRowStyle {
    /// ② big condensed days column ("yarın", "2 gün") + name, amount, stepper.
    case priceCard
    /// ⑤ dense row: 40pt cut-out plate + name (+ small freshness word under 5 days), amount, stepper.
    case ruled
}

/// One pantry row: the tappable name/amount (opens the editor) and the inline − / + stepper.
/// VoiceOver: the row is one button "Yoğurt, 1 kase, Yarın"; − / + are separate buttons.
private struct PantryRow: View {
    let item: InventoryItem
    let daysLeft: Int?
    let style: PantryRowStyle
    /// Multi-select: the List handles taps (select/deselect), so the row's own buttons step aside.
    let isSelecting: Bool
    let onEdit: () -> Void
    let onMinus: () -> Void
    let onPlus: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Ruled rows show the freshness word only when fewer days than this are left.
    private static let freshnessNoteDays = 5

    private var isAX: Bool { dynamicTypeSize.isAccessibilitySize }
    private var slug: String { Illustration.slug(item.displayName) }

    var body: some View {
        Group {
            if isAX {
                VStack(alignment: .leading, spacing: Space.s2) {
                    editButton
                    controls
                }
            } else {
                HStack(alignment: .center, spacing: Space.s3) {
                    editButton
                    controls
                }
            }
        }
        .padding(.vertical, Space.s2)
        .frame(minHeight: Theme.minRowHeight)
        .allowsHitTesting(!isSelecting)
    }

    private var editButton: some View {
        Button(action: onEdit) {
            rowLabel
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(PressableRowStyle())
        .accessibilityLabel(Text(verbatim: spokenLabel))
        .accessibilityHint(Text("Düzenlemek için dokun; miktarı yanındaki − / + ile değiştir"))
    }

    @ViewBuilder
    private var rowLabel: some View {
        switch style {
        case .priceCard:
            priceCardLabel
        case .ruled:
            ruledLabel
        }
    }

    /// v3: every row is the ingredient in its freshness ring, name, then amount and the freshness
    /// word ("yarın" in tomato, "2 gün" in mustard); the two v2 row styles now look the same.
    private var priceCardLabel: some View { ringLabel }

    private var ruledLabel: some View { ringLabel }

    private var ringLabel: some View {
        HStack(alignment: .center, spacing: Space.s3) {
            FreshnessRing(ingredient: item.normalizedName, daysLeft: daysLeft, diameter: Self.ringDiameter)
            VStack(alignment: .leading, spacing: Space.s1) {
                nameText
                AdaptiveStack(verticalAlignment: .firstTextBaseline, spacing: Space.s2) {
                    amount
                    if let daysLeft, daysLeft < Self.freshnessNoteDays,
                       let word = FreshnessRing.word(daysLeft: daysLeft) {
                        Text(verbatim: word)
                            .typeStyle(.footnote)
                            .fontWeight(.semibold)
                            .foregroundStyle(FreshnessRing.tint(daysLeft: daysLeft))
                    } else if LowStock.isRunningLow(item) {
                        // Pairs with the "Bitiyor" row on the shopping list.
                        Text("azalıyor")
                            .typeStyle(.footnote)
                            .fontWeight(.semibold)
                            .foregroundStyle(Color.mustard)
                    } else if item.noExpiry {
                        Text("tarih yok")
                            .typeStyle(.footnote)
                            .foregroundStyle(Color.inkSoft)
                    }
                }
            }
            Spacer(minLength: 0)
        }
    }

    private static let ringDiameter: CGFloat = 52

    private var nameText: some View {
        Text(IngredientNames.displayStored(item.displayName))
            .typeStyle(.rowTitle)
            .foregroundStyle(Color.ink)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private var amount: some View {
        if let text = item.quantityText {
            ShelfAmountText(text: text)
                .countTransition(value: text)
        }
    }

    @ViewBuilder
    private var controls: some View {
        if item.quantity == nil {
            Button("Miktar ekle", action: onPlus)
                .buttonStyle(TextButtonStyle())
                .accessibilityIdentifier("inventory_plus_\(slug)")
        } else {
            ShelfStepper(
                name: item.displayName,
                minusID: "inventory_minus_\(slug)",
                plusID: "inventory_plus_\(slug)",
                onMinus: onMinus,
                onPlus: onPlus
            )
        }
    }

    /// "Yoğurt, 1 kase, Yarın": name, amount and freshness word (UI tests match on these).
    private var spokenLabel: String {
        var parts = [IngredientNames.displayStored(item.displayName)]
        if let quantity = item.quantityText { parts.append(quantity) }
        if let daysLeft {
            parts.append(ShelfLife.localizedBadgeText(daysLeft: daysLeft))
        } else if item.noExpiry {
            parts.append(String(appLocalized: "Tarih yok"))
        }
        if LowStock.isRunningLow(item) { parts.append(String(appLocalized: "azalıyor")) }
        return parts.joined(separator: ", ")
    }
}

// MARK: - Empty state

/// "Dolabın henüz boş": placeholder plate, Archivo title, reading text, one primary action and a
/// text link straight to the input hub. Left-aligned in the top third.
private struct PantryEmptyBlock: View {
    let onAdd: () -> Void
    let onHub: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.s4) {
                EmptyStill(EmptyStill.pantry)
                Text("Dolabın henüz boş")
                    .typeStyle(.title1)
                    .foregroundStyle(Color.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text("Evdeki malzemeleri ekle, sana uygun tarifleri bulalım.")
                    .typeStyle(.reading)
                    .foregroundStyle(Color.inkSoft)
                    .frame(maxWidth: Theme.readingWidth, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                VStack(alignment: .leading, spacing: Space.s2) {
                    Button("Malzeme ekle", action: onAdd)
                        .buttonStyle(PrimaryButtonStyle())
                        .accessibilityIdentifier("inventory_empty_add")
                    Button("Barkod, fiş ya da sesle ekle", action: onHub)
                        .buttonStyle(TextButtonStyle())
                        .accessibilityIdentifier("inventory_hub")
                }
                .padding(.top, Space.s2)
            }
            .padding(.top, Space.s10)
            .screenMargin()
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .readableContentWidth()
        .paperBackground()
    }
}

private extension View {
    /// Plain list row on paper with the screen margin and a `rule` separator.
    func pantryListRow() -> some View {
        self
            .listRowInsets(EdgeInsets(top: 0, leading: Theme.screenMargin, bottom: 0, trailing: Theme.screenMargin))
            .listRowBackground(Color.paper)
            .listRowSeparatorTint(Color.rule)
    }
}
