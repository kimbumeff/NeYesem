// Importers/Callers: Features/Inventory/InventoryView.swift (presents this view via sheet)
// Affected API: SwiftUI
// Data Schemas: InventoryItem
// User's verbatim instruction: Planı uygulamaya başla. CLAUDE.md dosyasını oku. NEXT_SESSION.md dosyasını oku. Kaldığın yerden devam et. Önce PROJECT_STATUS.md ve TODO.md ile mevcut kodu karşılaştır. Eksik veya yarım kalan işleri tespit et. Planı güncelle. Sonra hiçbir soru sormadan çalışmaya devam et.

import SwiftUI

struct AddItemView: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var authManager: AuthManager
    let onSave: (InventoryItem) -> Void

    @State private var name = ""
    @State private var normalizedName = ""
    @State private var quantity = ""
    @State private var unit = ""
    @State private var category = ""
    @State private var brand = ""
    @State private var source: ItemSource = .manual
    @State private var ownerType: OwnerType = .user
    @State private var ownerId = ""
    @State private var createdBy = ""

    var body: some View {
        NavigationView {
            Form {
                Section("Ürün Bilgisi") {
                    TextField("Ürün adı", text: $name)
                        .font(AppFont.body)
                        .onChange(of: name) { newValue in
                            normalizedName = normalizeText(newValue)
                        }
                        .accessibilityLabel("Ürün adı metin alanı")
                        .accessibilityPlaceholder("Ürün adı giriniz")
                        .accessibilityIdentifier("textfield_item_name")

                    TextField("Miktar", text: $quantity)
                        .font(AppFont.body)
                        .keyboardType(.decimalPad)
                        .accessibilityLabel("Miktar metin alanı")
                        .accessibilityKeyboardType(.decimalPad)
                        .accessibilityIdentifier("textfield_quantity")

                    TextField("Birim (adet, kg, lt, vb.)", text: $unit)
                        .font(AppFont.body)
                        .accessibilityLabel("Birim metin alanı")
                        .accessibilityPlaceholder("Birim giriniz (örn: adet, kg, lt)")
                        .accessibilityIdentifier("textfield_unit")

                    TextField("Kategori", text: $category)
                        .font(AppFont.body)
                        .accessibilityLabel("Kategori metin alanı")
                        .accessibilityPlaceholder("Kategori giriniz")
                        .accessibilityIdentifier("textfield_category")

                    TextField("Marka", text: $brand)
                        .font(AppFont.body)
                        .accessibilityLabel("Marka metin alanı")
                        .accessibilityPlaceholder("Marka giriniz")
                        .accessibilityIdentifier("textfield_brand")
                }

                Section("Kaynak") {
                    Picker("Kaynak", selection: $source) {
                        Text("Elle Eklendi").tag(ItemSource.manual)
                            .accessibilityLabel("Elle eklendi")
                        Text("Fotoğraf Tarama").tag(ItemSource.photoScan)
                            .accessibilityLabel("Fotoğraf tarama")
                        Text("Alışveriş Listesi").tag(ItemSource.shoppingList)
                            .accessibilityLabel("Alışveriş listesi")
                        Text("Tariften").tag(ItemSource.recipe)
                            .accessibilityLabel("Tariften")
                        Text("AI Üretti").tag(ItemSource.aiRecipe)
                            .accessibilityLabel("AI Üretti")
                        Text("Stoktan").tag(ItemSource.inventory)
                            .accessibilityLabel("Stoktan")
                    }
                    .pickerStyle(.segmented)
                    .accessibilityLabel("Ürün kaynağı seçimi")
                    .accessibilityIdentifier("picker_item_source")
                }

                Section("Sahip Bilgisi") {
                    Picker("Sahip Tipi", selection: $ownerType) {
                        Text("Kişisel").tag(OwnerType.user)
                            .accessibilityLabel("Kişisel sahip")
                        Text("Aile").tag(OwnerType.household)
                            .accessibilityLabel("Aile sahip")
                    }
                    .pickerStyle(.segmented)
                    .accessibilityLabel("Sahip tipi seçimi")
                    .accessibilityIdentifier("picker_owner_type")

                    TextField("Sahip ID", text: $ownerId)
                        .font(AppFont.body)
                        .disabled(ownerType == .user) // For user type, we'll get from auth
                        .accessibilityLabel("Sahip ID metin alanı")
                        .accessibilityHint("Kullanıcı tipi seçiliyse otomatik doldurulur")
                        .accessibilityIdentifier("textfield_owner_id")

                    TextField("Oluşturan", text: $createdBy)
                        .font(AppFont.body)
                        .disabled(!createdBy.isEmpty) // Pre-fill from auth
                        .accessibilityLabel("Oluşturan metin alanı")
                        .accessibilityHint("Otomatik doldurulur, düzenlenebilir")
                        .accessibilityIdentifier("textfield_created_by")
                }
            }
            .navigationTitle("Ürün Ekle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("İptal") {
                        dismiss()
                    }
                    .font(AppFont.body)
                    .accessibilityLabel("İptal")
                    .accessibilityIdentifier("button_cancel_add_item")
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Ekle") {
                        saveItem()
                    }
                    .font(AppFont.body)
                    .disabled(!isFormValid)
                    .accessibilityLabel("Ürün ekle")
                    .accessibilityHint("Form geçerli olduğunda aktif olur")
                    .accessibilityIdentifier("button_save_add_item")
                }
            }
            .onAppear {
                // Pre-fill user info if available
                if let user = authManager.currentUser {
                    if ownerId.isEmpty {
                        ownerId = user.uid
                    }
                    if createdBy.isEmpty {
                        createdBy = user.displayName ?? user.uid
                    }
                }
            }
            .background(AppColor.background)
        }
        .accentColor(AppColor.primary)
        .accessibilityIdentifier("screen_add_item")
    }

    private var isFormValid: Bool {
        !name.isEmpty && !quantity.isEmpty && !unit.isEmpty
    }

    private func saveItem() {
        let item = InventoryItem(
            id: UUID(),
            displayName: name,
            normalizedName: normalizedName,
            quantity: Double(quantity) ?? 0,
            unit: unit.isEmpty ? nil : unit,
            category: category.isEmpty ? nil : category,
            brand: brand.isEmpty ? nil : brand,
            source: source,
            ownerType: ownerType,
            ownerId: ownerId,
            createdBy: createdBy,
            createdAt: Date(),
            updatedAt: Date(),
            documentID: nil,
            barcode: nil,
            storageLocation: nil,
            nutritionalScore: nil,
            expiryDate: nil
        )

        onSave(item)
        dismiss()
    }

    private func normalizeText(_ text: String) -> String {
        return text.lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: .diacriticInsensitive, locale: .current, options: .literal, range: nil)
    }
}