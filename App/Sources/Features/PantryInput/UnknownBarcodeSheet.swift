import NeYesemCore
import SwiftUI

/// "Bu barkodu tanımadık": the user types the product once; we remember it for next time.
struct UnknownBarcodeSheet: View {
    let barcode: UnknownBarcode
    let onSave: (_ name: String, _ quantity: Double?, _ unit: MeasureUnit) -> Void
    let onSkip: () -> Void

    @State private var name = ""
    @State private var quantityText = ""
    @State private var unit: MeasureUnit = .adet
    @FocusState private var nameFocused: Bool

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var parsedQuantity: Double? {
        let cleaned = quantityText.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)
        guard let value = Double(cleaned), value > 0, value.isFinite else { return nil }
        return value
    }

    private var quantityIsInvalid: Bool {
        !quantityText.trimmingCharacters(in: .whitespaces).isEmpty && parsedQuantity == nil
    }

    private var canSave: Bool { !trimmedName.isEmpty && !quantityIsInvalid }

    private var preview: String? {
        guard !trimmedName.isEmpty else { return nil }
        let parsed = PackageQuantityParser.split(trimmedName)
        guard let canonical = BarcodeProductMapper.canonicalName(parsed.name, brands: nil) else { return nil }
        return TextNormalizer.capitalizedTurkish(canonical)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Image(systemName: barcode.wasOffline ? "wifi.slash" : "barcode")
                            .font(.system(size: 24, weight: .semibold))
                            .foregroundStyle(Color.saffron)
                            .accessibilityHidden(true)
                        Text(barcode.wasOffline ? "Şu an internete ulaşamadık" : "Bu barkodu tanımadık")
                            .font(.display(20))
                            .foregroundStyle(Color.ink)
                        Text("Adını bir kez yaz, bu paketi bir dahaki sefere anında tanıyalım.")
                            .font(.subheadline)
                            .foregroundStyle(Color.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(barcode.code)
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(Color.inkSoft)
                            .accessibilityLabel("Barkod \(barcode.code)")
                    }
                    .padding(.vertical, 4)
                }
                Section {
                    TextField("Ör. Nar ekşisi, 500 g bulgur", text: $name)
                        .focused($nameFocused)
                        .autocorrectionDisabled()
                        .submitLabel(.done)
                        .onSubmit(save)
                        .accessibilityIdentifier("barcode_unknown_name")
                    if let preview {
                        Label("Dolabına “\(preview)” olarak eklenecek", systemImage: "sparkles")
                            .font(.footnote)
                            .foregroundStyle(Color.olive)
                    }
                } header: {
                    Text("Ürün")
                }
                Section {
                    TextField("Bilmiyorsan boş bırak", text: $quantityText)
                        .keyboardType(.decimalPad)
                        .accessibilityIdentifier("barcode_unknown_quantity")
                    Picker("Birim", selection: $unit) {
                        ForEach(MeasureUnit.pantryUnits, id: \.self) { Text($0.displayName.localizedKey).tag($0) }
                    }
                    .disabled(parsedQuantity == nil)
                } header: {
                    Text("Paket miktarı (isteğe bağlı)")
                } footer: {
                    if quantityIsInvalid {
                        Text("Miktarı sayı olarak yaz, ör. 1,5").foregroundStyle(Color.tomato)
                    }
                }
            }
            .readableContentWidth()
            .paperBackground()
            .navigationTitle("Yeni ürün")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Atla", action: onSkip)
                        .accessibilityIdentifier("barcode_unknown_skip")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kaydet ve ekle", action: save)
                        .disabled(!canSave)
                        .accessibilityIdentifier("barcode_unknown_save")
                }
            }
            .onAppear { nameFocused = true }
        }
        .presentationDetents([.medium, .large])
    }

    private func save() {
        guard canSave else { return }
        onSave(trimmedName, parsedQuantity, unit)
    }
}
