import NeYesemCore
import SwiftUI

/// AI_SPEC §8: every scan result is shown, editable, before anything enters the pantry.
/// Only the items the user leaves selected are written, and only after "… dolabıma ekle".
struct ScanReviewView: View {
    @Environment(KitchenStore.self) private var store
    let deviceOnly: Bool
    let source: ScanMode
    let onDone: () -> Void

    @State private var drafts: [ScanDraft]
    @FocusState private var focusedField: ScanDraft.Field?

    init(items: [ScannedItem], source: ScanMode = .photo, deviceOnly: Bool = false, onDone: @escaping () -> Void) {
        self.deviceOnly = deviceOnly
        self.source = source
        self.onDone = onDone
        _drafts = State(initialValue: items.map(ScanDraft.init))
    }

    private var selectedDrafts: [ScanDraft] { drafts.filter(\.isSelected) }
    private var isPartial: Bool { drafts.contains { $0.source.confidence < ScanDraft.preselectThreshold } }

    private var canConfirm: Bool {
        !selectedDrafts.isEmpty && selectedDrafts.allSatisfy(\.isValid)
    }

    private var confirmTitle: String {
        selectedDrafts.isEmpty ? String(appLocalized: "Eklemek için ürün seç") : String(appLocalized: "\(selectedDrafts.count) ürünü dolabıma ekle")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.s5) {
                header
                VStack(alignment: .leading, spacing: Space.s3) {
                    ForEach($drafts) { $draft in
                        ScanReviewRow(draft: $draft, focus: $focusedField)
                    }
                }
            }
            .screenMargin()
            .padding(.vertical, Space.s5)
        }
        .scrollDismissesKeyboard(.interactively)
        .readableContentWidth()
        .background(Color.paper.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) { confirmBar.readableContentWidth() }
        // The scan already used an AI credit: swiping the sheet down must not throw its results away.
        .interactiveDismissDisabled(!drafts.isEmpty)
        .navigationTitle("Kontrol et")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Bitti") { focusedField = nil }
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            Text(headline)
                .typeStyle(.title1)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text("Eklemek istemediklerini kapat, yanlış olanları düzelt. Onaylamadan hiçbir şey dolabına eklenmez.")
                .typeStyle(.reading)
                .foregroundStyle(Color.inkSoft)
                .frame(maxWidth: Theme.readingWidth, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
            Text(deviceOnly ? String(appLocalized: "Cihazda okundu. Eksik ürün olabilir. Doğru adları seç ve miktarları kendin gir.") : source == .receipt
                 ? String(appLocalized: "Miktarları fişteki satırlardan okuduk; tartılı ürünlerde kiloyu aynen aldık.")
                 : String(appLocalized: "Miktarı yalnızca pakette okunabildiyse doldurduk."))
                .typeStyle(.footnote)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var headline: String {
        if isPartial { return String(appLocalized: "Bazı ürünleri bulduk. Eklemek istediklerini kontrol et.") }
        return source == .receipt ? String(appLocalized: "Fişte \(drafts.count) gıda ürünü bulduk") : String(appLocalized: "\(drafts.count) ürün bulduk")
    }

    /// Bottom action bar with the screen's single coral button.
    private var confirmBar: some View {
        VStack(spacing: 0) {
            Rule(.hair)
            Button(confirmTitle, action: confirm)
                .buttonStyle(PrimaryButtonStyle())
                .disabled(!canConfirm)
                .accessibilityIdentifier("scan_confirm")
                .padding(.horizontal, Theme.screenMargin)
                .padding(.vertical, Space.s4)
        }
        .background(Color.paper.ignoresSafeArea())
    }

    private func confirm() {
        guard canConfirm else { return }
        let items = selectedDrafts.map { $0.makeItem() }
        store.addScannedItems(items)
        onDone()
    }
}

// MARK: - Draft

/// The user's editable copy of one scanned item.
private struct ScanDraft: Identifiable {
    enum Field: Hashable {
        case name(UUID)
        case quantity(UUID)
    }

    /// Doubtful items start unselected so a wrong guess never slips in by default.
    static let preselectThreshold = 0.6

    let source: ScannedItem
    var isSelected: Bool
    var name: String
    var quantityText: String
    var unit: MeasureUnit
    var category: FoodCategory

    var id: UUID { source.id }

    init(_ item: ScannedItem) {
        source = item
        isSelected = item.confidence >= Self.preselectThreshold
        name = item.displayName
        quantityText = item.quantity.flatMap { LocalizedQuantity.format($0, nil) } ?? ""
        unit = item.unit ?? .adet
        category = item.category
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var parsedQuantity: Double? {
        let cleaned = quantityText.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)
        guard let value = Double(cleaned), value > 0, value.isFinite else { return nil }
        return value
    }

    var quantityIsInvalid: Bool {
        !quantityText.trimmingCharacters(in: .whitespaces).isEmpty && parsedQuantity == nil
    }

    var isValid: Bool { !trimmedName.isEmpty && !quantityIsInvalid }

    /// Units offered in the picker; keeps a non-pantry unit the model read (e.g. "demet") selectable.
    var unitOptions: [MeasureUnit] {
        MeasureUnit.pantryUnits.contains(unit) ? MeasureUnit.pantryUnits : MeasureUnit.pantryUnits + [unit]
    }

    func makeItem() -> ScannedItem {
        let nameChanged = trimmedName != source.displayName
        let quantity = parsedQuantity
        return ScannedItem(
            id: source.id,
            normalizedName: nameChanged ? TextNormalizer.normalizeIngredient(trimmedName) : source.normalizedName,
            displayName: trimmedName,
            quantity: quantity,
            unit: quantity == nil ? nil : unit,
            brand: nameChanged ? nil : source.brand,
            category: category,
            confidence: source.confidence
        )
    }
}

// MARK: - Row

/// Card: ingredient cut-out, name field + olive toggle (label = name), then inline quantity, unit and category.
/// Doubtful items (low confidence) carry the word "EMİN DEĞİLİZ" in `mustard` and start off;
/// unselected rows turn `inkSoft` (word + tone, not colour alone).
private struct ScanReviewRow: View {
    @Binding var draft: ScanDraft
    var focus: FocusState<ScanDraft.Field?>.Binding

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private static let quantityFieldWidth: CGFloat = 104
    /// Rows left out stay readable but step back (the word "kapalı" is the toggle's state).
    private static let offOpacity: Double = 0.6

    private var isDoubtful: Bool { draft.source.confidence < ScanDraft.preselectThreshold }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            titleLine
            amountLine
            if draft.quantityIsInvalid {
                Label("Miktarı sayı olarak yaz, ör. 1,5", systemImage: "exclamationmark.circle")
                    .typeStyle(.footnote)
                    .foregroundStyle(Color.accent)
            } else if draft.parsedQuantity == nil {
                Text("Miktar bilinmiyor, boş bırakabilirsin.")
                    .typeStyle(.footnote)
                    .foregroundStyle(Color.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            categoryLine
        }
        .padding(Space.s4)
        .cardSurface()
        .opacity(draft.isSelected ? 1 : Self.offOpacity)
        .motion(.state, value: draft.isSelected)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("scan_item")
    }

    private var titleLine: some View {
        HStack(alignment: .center, spacing: Space.s3) {
            PlateImage(ingredient: TextNormalizer.normalizeIngredient(draft.name), size: .xs)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Space.s1) {
                if isDoubtful {
                    Kicker(String(appLocalized: "Emin değiliz"), color: .mustard)
                }
                TextField("Ürün adı", text: $draft.name)
                    .typeStyle(.rowTitle)
                    .foregroundStyle(draft.isSelected ? Color.ink : Color.inkSoft)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .focused(focus, equals: .name(draft.id))
            }
            Toggle(isOn: $draft.isSelected) {
                Text(draft.name)
            }
            .labelsHidden()
            .tint(Color.olive)
            .accessibilityHint("Dolabına eklenip eklenmeyeceğini seçer")
        }
    }

    @ViewBuilder
    private var amountLine: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: Space.s2) {
                quantityField
                unitPicker
            }
        } else {
            HStack(spacing: Space.s3) {
                quantityField
                    .frame(width: Self.quantityFieldWidth)
                unitPicker
                Spacer(minLength: 0)
            }
        }
    }

    private var quantityField: some View {
        TextField("Miktar", text: $draft.quantityText)
            .typeStyle(.body)
            .keyboardType(.decimalPad)
            .focused(focus, equals: .quantity(draft.id))
            .shelfFieldSurface()
            .accessibilityLabel("\(draft.name) miktarı")
    }

    private var unitPicker: some View {
        Picker("Birim", selection: $draft.unit) {
            ForEach(draft.unitOptions, id: \.self) { Text($0.displayName.localizedKey).tag($0) }
        }
        .pickerStyle(.menu)
        .tint(Color.cobalt)
        .disabled(draft.parsedQuantity == nil)
    }

    private var categoryLine: some View {
        HStack(spacing: Space.s2) {
            Text("Kategori")
                .typeStyle(.footnote)
                .foregroundStyle(Color.inkSoft)
            Picker("Kategori", selection: $draft.category) {
                ForEach(FoodCategory.allCases, id: \.self) { Text($0.displayName.localizedKey).tag($0) }
            }
            .pickerStyle(.menu)
            .tint(Color.cobalt)
            Spacer(minLength: 0)
        }
    }
}
