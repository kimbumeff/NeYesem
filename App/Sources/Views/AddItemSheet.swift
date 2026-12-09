import NeYesemCore
import SwiftUI

/// Entry point of the + tab, "Dolaba ekle" (docs/design/screens/pantry-input.md A): what waits
/// from the shopping list, a three-way path row (photo, barcode/receipt/voice hub, typing), then
/// quick add with its single coral bar.
struct AddItemSheet: View {
    @Environment(KitchenStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    /// The quick-add basket, kept here so finishing another path (photo, barcode, typing) cannot
    /// close the sheet and drop it silently.
    @State private var quickCart = QuickAddCart()
    @State private var confirmingBasket = false

    var body: some View {
        NavigationStack {
            QuickAddView(cart: $quickCart, onFinish: { dismiss() }) {
                AddSheetPaths(onDone: finishPath)
            }
        }
        .presentationDragIndicator(.visible)
        // An alert (not a confirmation dialog) so both choices show on iPad too and it cannot be
        // dismissed without one: the other path has already saved, so the sheet closes either way.
        .alert("Seçtiklerin henüz dolabında değil", isPresented: $confirmingBasket) {
            Button("\(quickCart.count) ürünü ekle ve kapat", action: commitBasketAndClose)
            Button("Eklemeden kapat", role: .destructive) { dismiss() }
        }
    }

    /// Another path saved its items: close, but ask first while the quick-add basket holds items.
    private func finishPath() {
        if quickCart.isEmpty {
            dismiss()
        } else {
            confirmingBasket = true
        }
    }

    private func commitBasketAndClose() {
        store.addInventoryBatch(quickCart.additions)
        quickCart = QuickAddCart()
        dismiss()
    }
}

/// ① "ALIŞVERİŞTEN · 6 →" (only while checked-off items wait) and ② the path row: three equal
/// columns with a monochrome symbol, a word and a short note, hairlines between. At accessibility
/// sizes the columns become a ruled vertical list.
private struct AddSheetPaths: View {
    @Environment(KitchenStore.self) private var store
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let onDone: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !store.purchasedItems.isEmpty {
                purchasedLink
            }
            pathRow
                .padding(.vertical, Space.s2)
        }
    }

    private var purchasedLink: some View {
        NavigationLink {
            PurchasedItemsView { onDone() }
        } label: {
            VStack(alignment: .leading, spacing: Space.s1) {
                HStack(alignment: .firstTextBaseline, spacing: Space.s2) {
                    Kicker(String(localized: "Alışverişten"), color: .ink)
                    Spacer(minLength: Space.s2)
                    Text(verbatim: "\(store.purchasedItems.count)")
                        .typeStyle(.numeralS)
                        .foregroundStyle(Color.ink)
                    Image(systemName: "arrow.right")
                        .imageScale(.small)
                        .foregroundStyle(Color.ink)
                        .accessibilityHidden(true)
                }
                Text(String(localized: "Listede aldım dediğin \(store.purchasedItems.count) ürün bekliyor."))
                    .typeStyle(.body)
                    .foregroundStyle(Color.inkSoft)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, Space.s3)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(PressableRowStyle())
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("add_purchased")
    }

    @ViewBuilder
    private var pathRow: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: Space.s2) {
                scanLink
                hubLink
                manualLink
            }
        } else {
            HStack(alignment: .top, spacing: Space.s2) {
                scanLink
                hubLink
                manualLink
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var scanLink: some View {
        NavigationLink {
            ScanFlowView { onDone() }
        } label: {
            AddSheetPathLabel(
                symbol: "camera",
                title: String(localized: "Fotoğraf"),
                note: String(localized: "dolap ya da tezgâh")
            )
        }
        .buttonStyle(PressableRowStyle())
        .accessibilityIdentifier("add_scan")
    }

    private var hubLink: some View {
        NavigationLink {
            PantryInputHub(embedded: true) { onDone() }
        } label: {
            AddSheetPathLabel(
                symbol: "barcode.viewfinder",
                title: String(localized: "Barkod · Fiş · Ses"),
                note: String(localized: "art arda okut")
            )
        }
        .buttonStyle(PressableRowStyle())
        .accessibilityIdentifier("add_hub")
    }

    private var manualLink: some View {
        NavigationLink {
            ItemEditorView(mode: .add) { onDone() }
        } label: {
            AddSheetPathLabel(
                symbol: "square.and.pencil",
                title: String(localized: "Yazarak"),
                note: String(localized: "tek tek")
            )
        }
        .buttonStyle(PressableRowStyle())
        .accessibilityIdentifier("add_manual")
    }
}

/// One path: SF Symbol in `ink`, the word (`rowTitle`) and a note (`footnote`, `inkSoft`).
private struct AddSheetPathLabel: View {
    let symbol: String
    let title: String
    let note: String

    private static let titleMinimumScale: CGFloat = 0.7
    private static let iconDisc: CGFloat = 48

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let isAX = dynamicTypeSize.isAccessibilitySize
        VStack(alignment: isAX ? .leading : .center, spacing: Space.s1) {
            Image(systemName: symbol)
                .imageScale(.large)
                .fontWeight(.semibold)
                .foregroundStyle(Color.accent)
                .frame(width: Self.iconDisc, height: Self.iconDisc)
                .background(Circle().fill(Color.accent.opacity(0.12)))
                .padding(.bottom, Space.s1)
                .accessibilityHidden(true)
            Text(title)
                .typeStyle(.rowTitle)
                .foregroundStyle(Color.ink)
                .multilineTextAlignment(isAX ? .leading : .center)
                // In the narrow three-column row "Barkod · Fiş · Ses" wrapped as "· Ses": keep the
                // title on one line and let it shrink a little instead (AX sizes use full-width rows).
                .lineLimit(isAX ? nil : 1)
                .minimumScaleFactor(isAX ? 1 : Self.titleMinimumScale)
                .fixedSize(horizontal: false, vertical: true)
            Text(note)
                .typeStyle(.footnote)
                .foregroundStyle(Color.inkSoft)
                .multilineTextAlignment(isAX ? .leading : .center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, Space.s4)
        .padding(.horizontal, Space.s2)
        .frame(maxWidth: .infinity, maxHeight: isAX ? nil : .infinity, alignment: isAX ? .leading : .top)
        .cardSurface()
        .accessibilityElement(children: .combine)
    }
}

/// Add or edit a pantry item. Quantity is optional — unknown stays unknown. Expiry and storage
/// are prefilled from `ShelfLife` and can be changed.
struct ItemEditorView: View {
    enum Mode: Equatable {
        case add
        case edit(InventoryItem)
    }

    @Environment(KitchenStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let mode: Mode
    let onDone: () -> Void

    @State private var name = ""
    @State private var quantityText = ""
    @State private var unit: MeasureUnit = .adet
    @State private var category: FoodCategory = .diger
    @State private var categoryTouched = false
    @State private var didLoad = false
    /// nil = "Bilinmiyor".
    @State private var storage: StorageLocation?
    @State private var storageTouched = false
    /// Tahmini (follows name/category/storage), Tarih seç (a date the user picked), Tarih yok.
    @State private var expiryChoice: ExpiryChoice = .estimated
    /// The estimate while `.estimated`, the picked date while `.custom`.
    @State private var expiryDate = Date()
    /// Whether `expiryDate` holds a real estimate (unknown products have none).
    @State private var hasEstimate = false
    @State private var confirmingRemoval = false
    @FocusState private var nameFocused: Bool

    private var parsedQuantity: Double? {
        let cleaned = quantityText.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)
        guard let value = Double(cleaned), value > 0, value.isFinite else { return nil }
        return value
    }

    private var quantityIsInvalid: Bool {
        !quantityText.trimmingCharacters(in: .whitespaces).isEmpty && parsedQuantity == nil
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !quantityIsInvalid
    }

    var body: some View {
        Form {
            Section {
                HStack(spacing: Space.s3) {
                    if !trimmedName.isEmpty {
                        PlateImage(ingredient: TextNormalizer.normalizeIngredient(trimmedName), size: .xs)
                    }
                    TextField("Ör. Süt, 2L süt, 6 yumurta", text: $name)
                        .focused($nameFocused)
                        .autocorrectionDisabled()
                        .submitLabel(.done)
                        .accessibilityIdentifier("item_name")
                        .onChange(of: name) { applyNameHints() }
                }
            } header: {
                Kicker(String(localized: "Ürün"))
            }
            .listRowBackground(Color.raised)
            Section {
                HStack(spacing: Space.s3) {
                    TextField("Bilmiyorsan boş bırak", text: $quantityText)
                        .keyboardType(.decimalPad)
                        .accessibilityIdentifier("item_quantity")
                    Picker("Birim", selection: $unit) {
                        ForEach(MeasureUnit.pantryUnits, id: \.self) { Text($0.displayName.localizedKey).tag($0) }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .fixedSize()
                    .disabled(parsedQuantity == nil)
                    .accessibilityLabel(Text("Birim"))
                    .accessibilityIdentifier("item_unit")
                }
            } header: {
                Kicker(String(localized: "Miktar (isteğe bağlı)"))
            } footer: {
                if quantityIsInvalid {
                    Label("Miktarı sayı olarak yaz, ör. 1,5", systemImage: "exclamationmark.circle")
                        .foregroundStyle(Color.accent)
                }
            }
            .listRowBackground(Color.raised)
            Section {
                Picker("Kategori", selection: Binding(
                    get: { category },
                    set: { category = $0; categoryTouched = true; refreshFreshnessEstimate() }
                )) {
                    ForEach(FoodCategory.allCases, id: \.self) { Text($0.displayName.localizedKey).tag($0) }
                }
            } header: {
                Kicker(String(localized: "Kategori"))
            }
            .listRowBackground(Color.raised)
            freshnessSection
            if case let .edit(item) = mode {
                removeSection(item)
            }
        }
        .readableContentWidth()
        .paperBackground()
        .tint(Color.cobalt)
        .navigationTitle(isEditing ? String(localized: "Düzenle") : String(localized: "Elle Ekle"))
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Kaydet", action: save)
                    .disabled(!canSave)
                    .accessibilityIdentifier("item_save")
            }
        }
        .onAppear(perform: loadIfNeeded)
    }

    // MARK: Freshness

    private var freshnessSection: some View {
        Section {
            Picker("Saklama yeri", selection: Binding(
                get: { storage },
                set: { storage = $0; storageTouched = true; refreshFreshnessEstimate() }
            )) {
                Text("Bilinmiyor").tag(StorageLocation?.none)
                ForEach(StorageLocation.allCases, id: \.self) { place in
                    Label(place.displayName.localizedKey, systemImage: place.storageSymbol).tag(StorageLocation?.some(place))
                }
            }
            .accessibilityIdentifier("item_storage")
            VStack(alignment: .leading, spacing: Space.s3) {
                Text("Son kullanma")
                    .typeStyle(.body)
                    .foregroundStyle(Color.ink)
                ChoiceSegments(
                    ExpiryChoice.allCases.map { ChoiceSegments<ExpiryChoice>.Option(value: $0, title: $0.title) },
                    selection: Binding(
                        get: { expiryChoice },
                        set: { choose($0) }
                    ),
                    identifier: "item_expiry_choice"
                )
                expiryDetail
            }
            .padding(.vertical, Space.s2)
        } header: {
            Kicker(String(localized: "Tazelik"))
        }
        .listRowBackground(Color.raised)
    }

    /// What the picked option means for this product.
    @ViewBuilder
    private var expiryDetail: some View {
        switch expiryChoice {
        case .estimated:
            if hasEstimate {
                Text("Tahmini son gün: \(expiryDate.formatted(.dateTime.day().month(.wide)))")
                    .typeStyle(.callout)
                    .foregroundStyle(Color.inkSoft)
                    .accessibilityIdentifier("item_expiry_estimate")
            } else {
                Text("Bu ürün için tahmin yok. Tarihi biliyorsan seç.")
                    .typeStyle(.callout)
                    .foregroundStyle(Color.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
        case .custom:
            DatePicker("Tarih", selection: $expiryDate, displayedComponents: .date)
                .typeStyle(.body)
                .accessibilityIdentifier("item_expiry_date")
        case .noDate:
            Text("Bu ürün için bozulma uyarısı gelmez.")
                .typeStyle(.callout)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Switching to "Tahmini" brings the estimate back; "Tarih seç" starts from what was shown.
    private func choose(_ choice: ExpiryChoice) {
        expiryChoice = choice
        switch choice {
        case .estimated:
            refreshFreshnessEstimate()
        case .custom:
            if !hasEstimate { expiryDate = defaultPickedDate }
        case .noDate:
            break
        }
    }

    /// A week from today: a neutral start for the date picker when nothing was estimated.
    private var defaultPickedDate: Date {
        Calendar.current.date(byAdding: .day, value: 7, to: Date()) ?? Date()
    }

    /// Edit mode: coral text action "Dolabımdan çıkar", confirmed first.
    private func removeSection(_ item: InventoryItem) -> some View {
        Section {
            Button("Dolabımdan çıkar", role: .destructive) {
                confirmingRemoval = true
            }
            .buttonStyle(TextButtonStyle(role: .destructive))
            .accessibilityIdentifier("item_remove")
            .confirmationDialog(
                "Bitti mi?",
                isPresented: $confirmingRemoval,
                titleVisibility: .visible
            ) {
                Button("Dolabımdan çıkar", role: .destructive) {
                    store.removeInventory(ids: [item.id])
                    dismiss()
                    onDone()
                }
                Button("Vazgeç", role: .cancel) {}
            } message: {
                Text("\(item.displayName) dolabından çıkarılsın mı?")
            }
        }
        .listRowBackground(Color.paper)
    }

    /// Product name without a typed amount ("2L süt" → "süt").
    private var productName: String {
        QuantityParser.parse(trimmedName)?.name ?? trimmedName
    }

    /// Follows name, category and storage with ShelfLife estimates while "Tahmini" is picked.
    private func refreshFreshnessEstimate() {
        if !storageTouched, !isEditing {
            storage = ShelfLife.defaultStorage(for: productName, category: category)
        }
        guard expiryChoice == .estimated else { return }
        let estimate: Date?
        if case let .edit(item) = mode {
            estimate = store.estimatedExpiry(name: item.normalizedName, storage: storage, category: category, addedAt: item.createdAt)
        } else {
            estimate = productName.isEmpty ? nil : store.estimatedExpiry(name: productName, storage: storage, category: category)
        }
        hasEstimate = estimate != nil
        if let estimate { expiryDate = estimate }
    }

    private var isEditing: Bool { mode != .add }

    private func loadIfNeeded() {
        guard !didLoad else { return }
        didLoad = true
        if case let .edit(item) = mode {
            name = item.displayName
            quantityText = item.quantity.map { QuantityFormatter.format($0, nil) ?? "" } ?? ""
            unit = item.unit ?? .adet
            category = item.category
            categoryTouched = true
            storage = item.storage ?? ShelfLife.defaultStorage(for: item.normalizedName, category: item.category)
            storageTouched = item.storage != nil
            if item.noExpiry {
                expiryChoice = .noDate
            } else if let expiry = store.expiry(of: item) {
                hasEstimate = true
                expiryDate = expiry
            }
            // The stored date is shown as "Tahmini"; changing storage or category re-estimates it
            // (from when the item was stocked) until the user picks a date or "Tarih yok".
        } else {
            nameFocused = true
        }
    }

    /// Typing "2L süt" fills quantity/unit; category follows the name until the user picks one.
    private func applyNameHints() {
        guard !isEditing else { return }
        if !categoryTouched {
            category = CategoryGuesser.guess(name)
        }
        refreshFreshnessEstimate()
    }

    private func save() {
        guard canSave else { return }
        var finalName = name
        var finalQuantity = parsedQuantity
        var finalUnit: MeasureUnit? = parsedQuantity == nil ? nil : unit
        if !isEditing, finalQuantity == nil, let parsed = QuantityParser.parse(name), parsed.quantity != nil {
            finalName = parsed.name
            finalQuantity = parsed.quantity
            finalUnit = parsed.unit
        }
        let noExpiry = expiryChoice == .noDate
        let chosenExpiry: Date?
        switch expiryChoice {
        case .estimated: chosenExpiry = hasEstimate ? expiryDate : nil
        case .custom: chosenExpiry = expiryDate
        case .noDate: chosenExpiry = nil
        }
        switch mode {
        case .add:
            // Untouched dates are left to the store, which also handles restocking an existing item.
            store.addInventory(
                name: finalName,
                quantity: finalQuantity,
                unit: finalUnit,
                category: category,
                expiresAt: expiryChoice == .custom ? chosenExpiry : nil,
                storage: storage,
                noExpiry: noExpiry
            )
        case let .edit(item):
            store.updateInventory(
                item,
                name: finalName,
                quantity: finalQuantity,
                unit: finalUnit,
                category: category,
                expiresAt: chosenExpiry,
                storage: storage,
                noExpiry: noExpiry
            )
        }
        dismiss()
        onDone()
    }
}

/// "Alışverişten Ekle": items checked off in the shopping list, moved into the pantry at once.
struct PurchasedItemsView: View {
    @Environment(KitchenStore.self) private var store
    let onDone: () -> Void

    var body: some View {
        List {
            Text("Bu ürünler Dolabım'a eklenecek ve alışveriş listesinden kaldırılacak.")
                .typeStyle(.reading)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, Space.s3)
                .purchasedListRow()
                .listRowSeparator(.hidden)
            ForEach(store.purchasedItems) { item in
                HStack(spacing: Space.s3) {
                    PlateImage(ingredient: item.normalizedName, size: .xs)
                    Text(item.displayName)
                        .typeStyle(.body)
                        .foregroundStyle(Color.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: Space.s2)
                    if let amount = item.quantityText {
                        ShelfAmountText(text: amount)
                    }
                }
                .padding(.vertical, Space.s2)
                .frame(minHeight: Theme.minRowHeight)
                .accessibilityElement(children: .combine)
                .purchasedListRow()
            }
        }
        .listStyle(.plain)
        .readableContentWidth()
        .paperBackground()
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 0) {
                Rule(.hair)
                Button("Hepsini ekle") {
                    store.moveToInventory(store.purchasedItems)
                    onDone()
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(store.purchasedItems.isEmpty)
                .accessibilityIdentifier("purchased_add_all")
                .padding(.vertical, Space.s4)
                .padding(.horizontal, Theme.screenMargin)
            }
            .background(Color.paper.ignoresSafeArea())
            .readableContentWidth()
        }
        .navigationTitle("Alışverişten Ekle")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private extension View {
    func purchasedListRow() -> some View {
        self
            .listRowInsets(EdgeInsets(top: 0, leading: Theme.screenMargin, bottom: 0, trailing: Theme.screenMargin))
            .listRowBackground(Color.paper)
            .listRowSeparatorTint(Color.rule)
    }
}

/// The three answers to "Son kullanma" in the item editor.
private enum ExpiryChoice: CaseIterable, Hashable {
    case estimated, custom, noDate

    var title: String {
        switch self {
        case .estimated: return String(localized: "Tahmini")
        case .custom: return String(localized: "Tarih seç")
        case .noDate: return String(localized: "Tarih yok")
        }
    }
}
