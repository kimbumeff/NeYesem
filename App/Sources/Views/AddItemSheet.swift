import NeYesemCore
import SwiftUI

/// Entry point of the + tab. The main content is quick add (tap products, − / +, add all at
/// once); typing, shopping-list and photo scan stay one tap away at the top.
struct AddItemSheet: View {
    @Environment(KitchenStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            QuickAddView(onFinish: { dismiss() }) {
                otherWays
            }
        }
    }

    private var otherWays: some View {
        VStack(spacing: 10) {
        HStack(alignment: .top, spacing: 10) {
            NavigationLink {
                ItemEditorView(mode: .add) { dismiss() }
            } label: {
                option(String(localized: "Elle Ekle"), String(localized: "Yazarak ekle"), "square.and.pencil")
            }
            .buttonStyle(PressableCardStyle())
            .accessibilityIdentifier("add_manual")

            NavigationLink {
                PurchasedItemsView { dismiss() }
            } label: {
                option(
                    String(localized: "Alışverişten"),
                    store.purchasedItems.isEmpty
                        ? String(localized: "Bekleyen yok")
                        : String(localized: "\(store.purchasedItems.count) ürün bekliyor"),
                    "cart"
                )
            }
            .buttonStyle(PressableCardStyle())
            .disabled(store.purchasedItems.isEmpty)
            .opacity(store.purchasedItems.isEmpty ? 0.55 : 1)
            .accessibilityIdentifier("add_purchased")

            NavigationLink {
                ScanFlowView { dismiss() }
            } label: {
                option(String(localized: "Fotoğrafla Tara"), String(localized: "Dolap ya da fiş"), "camera")
            }
            .buttonStyle(PressableCardStyle())
            .accessibilityIdentifier("add_scan")
        }
        NavigationLink {
            PantryInputHub(embedded: true) { dismiss() }
        } label: {
            Label("Barkod, fiş ya da sesle ekle", systemImage: "barcode.viewfinder")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.ink)
                .frame(maxWidth: .infinity, minHeight: 52)
                .cardSurface(radius: Theme.cornerRadius)
        }
        .buttonStyle(PressableCardStyle())
        .accessibilityIdentifier("add_hub")
        }
        .padding(.top, 8)
    }

    private func option(_ title: String, _ subtitle: String, _ symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(Color.tomato)
                .frame(height: 22)
                .accessibilityHidden(true)
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(Color.inkSoft)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: 88, alignment: .topLeading)
        .padding(12)
        .cardSurface(radius: Theme.cornerRadius)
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
    @State private var hasExpiry = false
    @State private var expiryDate = Date()
    /// Once the user changes the date (or switches it off), estimates stop overwriting it.
    @State private var expiryTouched = false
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
                HStack(spacing: 12) {
                    if !trimmedName.isEmpty {
                        IngredientThumbnail(
                            normalizedName: TextNormalizer.normalizeIngredient(trimmedName),
                            category: category,
                            size: 36
                        )
                    }
                    TextField("Ör. Süt, 2L süt, 6 yumurta", text: $name)
                        .focused($nameFocused)
                        .autocorrectionDisabled()
                        .submitLabel(.done)
                        .accessibilityIdentifier("item_name")
                        .onChange(of: name) { applyNameHints() }
                }
            } header: {
                Text("Ürün")
            }
            Section {
                TextField("Bilmiyorsan boş bırak", text: $quantityText)
                    .keyboardType(.decimalPad)
                    .accessibilityIdentifier("item_quantity")
                Picker("Birim", selection: $unit) {
                    ForEach(MeasureUnit.pantryUnits, id: \.self) { Text($0.displayName.localizedKey).tag($0) }
                }
                .disabled(parsedQuantity == nil)
            } header: {
                Text("Miktar (isteğe bağlı)")
            } footer: {
                if quantityIsInvalid {
                    Text("Miktarı sayı olarak yaz, ör. 1,5").foregroundStyle(.red)
                }
            }
            Section("Kategori") {
                Picker("Kategori", selection: Binding(
                    get: { category },
                    set: { category = $0; categoryTouched = true; refreshFreshnessEstimate() }
                )) {
                    ForEach(FoodCategory.allCases, id: \.self) { Text($0.displayName.localizedKey).tag($0) }
                }
            }
            freshnessSection
        }
        .readableContentWidth()
        .paperBackground()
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
            Toggle("Son kullanma tarihi", isOn: Binding(
                get: { hasExpiry },
                set: { hasExpiry = $0; expiryTouched = true }
            ))
            .tint(Color.olive)
            .accessibilityIdentifier("item_expiry_toggle")
            if hasExpiry {
                DatePicker("Tarih", selection: Binding(
                    get: { expiryDate },
                    set: { expiryDate = $0; expiryTouched = true }
                ), displayedComponents: .date)
                .accessibilityIdentifier("item_expiry_date")
            }
        } header: {
            Text("Tazelik")
        } footer: {
            if hasExpiry, !expiryTouched, !isEditing {
                Text("Tarih ürüne ve saklama yerine göre tahmin edildi; istersen değiştir.")
            }
        }
    }

    /// Product name without a typed amount ("2L süt" → "süt").
    private var productName: String {
        QuantityParser.parse(trimmedName)?.name ?? trimmedName
    }

    /// Follows name, category and storage with ShelfLife estimates until the user takes over.
    private func refreshFreshnessEstimate() {
        if !storageTouched, !isEditing {
            storage = ShelfLife.defaultStorage(for: productName, category: category)
        }
        guard !expiryTouched else { return }
        let estimate: Date?
        if case let .edit(item) = mode {
            estimate = store.estimatedExpiry(name: item.normalizedName, storage: storage, category: category, addedAt: item.createdAt)
        } else {
            estimate = productName.isEmpty ? nil : store.estimatedExpiry(name: productName, storage: storage, category: category)
        }
        hasExpiry = estimate != nil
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
            if let expiry = store.expiry(of: item) {
                hasExpiry = true
                expiryDate = expiry
            }
            // The stored date is shown as is; changing storage or category re-estimates it
            // (from when the item was stocked) until the user edits the date directly.
            expiryTouched = false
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
        let chosenExpiry: Date? = hasExpiry ? expiryDate : nil
        switch mode {
        case .add:
            // Untouched dates are left to the store, which also handles restocking an existing item.
            store.addInventory(
                name: finalName,
                quantity: finalQuantity,
                unit: finalUnit,
                category: category,
                expiresAt: expiryTouched ? chosenExpiry : nil,
                storage: storage
            )
        case let .edit(item):
            store.updateInventory(
                item,
                name: finalName,
                quantity: finalQuantity,
                unit: finalUnit,
                category: category,
                expiresAt: chosenExpiry,
                storage: storage
            )
        }
        dismiss()
        onDone()
    }
}

/// Lists items checked off in the shopping list so they can be moved into the pantry.
struct PurchasedItemsView: View {
    @Environment(KitchenStore.self) private var store
    let onDone: () -> Void

    var body: some View {
        List {
            Section {
                ForEach(store.purchasedItems) { item in
                    HStack {
                        Text(item.displayName)
                        Spacer()
                        if let amount = item.quantityText {
                            Text(amount).foregroundStyle(.secondary)
                        }
                    }
                }
            } footer: {
                Text("Bu ürünler Dolabım'a eklenecek ve alışveriş listesinden kaldırılacak.")
            }
        }
        .readableContentWidth()
        .paperBackground()
        .navigationTitle("Alışverişten Ekle")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Hepsini ekle") {
                    store.moveToInventory(store.purchasedItems)
                    onDone()
                }
                .disabled(store.purchasedItems.isEmpty)
            }
        }
    }
}
