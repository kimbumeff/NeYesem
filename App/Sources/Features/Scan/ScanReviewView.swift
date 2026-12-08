import NeYesemCore
import SwiftUI

/// AI_SPEC §8: every scan result is shown, editable, before anything enters the pantry.
/// Only the items the user leaves selected are written, and only after "… dolabıma ekle".
struct ScanReviewView: View {
    @Environment(KitchenStore.self) private var store
    let source: ScanMode
    let onDone: () -> Void

    @State private var drafts: [ScanDraft]
    @FocusState private var focusedField: ScanDraft.Field?

    init(items: [ScannedItem], source: ScanMode = .photo, onDone: @escaping () -> Void) {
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
        selectedDrafts.isEmpty ? String(localized: "Eklemek için ürün seç") : String(localized: "\(selectedDrafts.count) ürünü dolabıma ekle")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                ForEach($drafts) { $draft in
                    ScanReviewRow(draft: $draft, focus: $focusedField)
                }
            }
            .padding(20)
        }
        .scrollDismissesKeyboard(.interactively)
        .readableContentWidth()
        .background(PaperBackdrop().ignoresSafeArea())
        .safeAreaInset(edge: .bottom) { confirmBar.readableContentWidth() }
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
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: isPartial ? "questionmark.circle.fill" : "checkmark.seal.fill")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(isPartial ? Color.saffron : Color.olive)
                .symbolEffect(.bounce, value: drafts.count)
                .accessibilityHidden(true)
            Text(headline)
                .font(.display(24))
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text("Eklemek istemediklerini kapat, yanlış olanları düzelt. Onaylamadan hiçbir şey dolabına eklenmez.")
                .font(.subheadline)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            Text(source == .receipt
                 ? String(localized: "Miktarları fişteki satırlardan okuduk; tartılı ürünlerde kiloyu aynen aldık.")
                 : String(localized: "Miktarı yalnızca pakette okunabildiyse doldurduk."))
                .font(.footnote)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.bottom, 4)
    }

    private var headline: String {
        if isPartial { return String(localized: "Bazı ürünleri bulduk. Eklemek istediklerini kontrol et.") }
        return source == .receipt ? String(localized: "Fişte \(drafts.count) gıda ürünü bulduk") : String(localized: "\(drafts.count) ürün bulduk")
    }

    private var confirmBar: some View {
        Button(confirmTitle, action: confirm)
            .buttonStyle(PrimaryButtonStyle(color: canConfirm ? .olive : .inkSoft))
            .disabled(!canConfirm)
            .accessibilityIdentifier("scan_confirm")
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 8)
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
        quantityText = item.quantity.flatMap { QuantityFormatter.format($0, nil) } ?? ""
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

private struct ScanReviewRow: View {
    @Binding var draft: ScanDraft
    var focus: FocusState<ScanDraft.Field?>.Binding

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                TextField("Ürün adı", text: $draft.name)
                    .font(.display(19))
                    .foregroundStyle(Color.ink)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .focused(focus, equals: .name(draft.id))
                Toggle(isOn: $draft.isSelected) {
                    Text(draft.name)
                }
                .labelsHidden()
                .tint(Color.olive)
                .accessibilityHint("Dolabına eklenip eklenmeyeceğini seçer")
            }

            HStack(spacing: 10) {
                TextField("Miktar", text: $draft.quantityText)
                    .keyboardType(.decimalPad)
                    .focused(focus, equals: .quantity(draft.id))
                    .padding(.horizontal, 12)
                    .frame(width: 104, height: 40)
                    .background(Color.paper, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(Color.rule, lineWidth: 1)
                    )
                    .accessibilityLabel("\(draft.name) miktarı")

                Picker("Birim", selection: $draft.unit) {
                    ForEach(draft.unitOptions, id: \.self) { Text($0.displayName.localizedKey).tag($0) }
                }
                .pickerStyle(.menu)
                .tint(Color.ink)
                .disabled(draft.parsedQuantity == nil)

                Spacer(minLength: 0)
            }

            if draft.quantityIsInvalid {
                Text("Miktarı sayı olarak yaz, ör. 1,5")
                    .font(.footnote)
                    .foregroundStyle(Color.tomato)
            } else if draft.parsedQuantity == nil {
                Text("Miktar bilinmiyor, boş bırakabilirsin.")
                    .font(.footnote)
                    .foregroundStyle(Color.inkSoft)
            }

            HStack(spacing: 8) {
                Text("Kategori")
                    .font(.footnote)
                    .foregroundStyle(Color.inkSoft)
                Picker("Kategori", selection: $draft.category) {
                    ForEach(FoodCategory.allCases, id: \.self) { Text($0.displayName.localizedKey).tag($0) }
                }
                .pickerStyle(.menu)
                .tint(Color.ink)
                Spacer(minLength: 0)
            }
        }
        .padding(16)
        .cardSurface()
        .overlay(alignment: .leading) {
            Capsule()
                .fill(draft.isSelected ? Color.olive : Color.rule)
                .frame(width: 4)
                .padding(.vertical, 18)
                .accessibilityHidden(true)
        }
        .opacity(draft.isSelected ? 1 : 0.6)
        .animation(.easeOut(duration: 0.15), value: draft.isSelected)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("scan_item")
    }
}
