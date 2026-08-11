// Importers/Callers: Features/Home/HomeView.swift (uses ShoppingView in QuickActionButton for Shopping tab? Actually, we don't see a shopping tab in the main tab view. But it might be used elsewhere.
// Affected API: SwiftUI, FirebaseFirestore
// Data Schemas: ShoppingItem
// User's verbatim instruction: selamlar güzelimm 20 görev yapıyorduk en son nerede kaldık

import SwiftUI
import FirebaseFirestore

// Importers/Callers: Features/Home/HomeView.swift (uses ShoppingView in QuickActionButton for Shopping tab? Actually, we don't see a shopping tab in the main tab view. But it might be used elsewhere.
// Affected API: SwiftUI, FirebaseFirestore, AuthManager
// Data Schemas: ShoppingItem
// User's verbatim instruction: Planı uygulamaya başla. CLAUDE.md dosyasındaki tüm kurallara eksiksiz uy. Hiçbir aşamada benden onay bekleme. Hiçbir aşamada soru sorma. Karar veremediğin durumlarda en mantıklı çözümü kendin seç ve devam et. WORK_PLAN.md dosyasındaki öncelik sırasını takip et. Bir görev bittiğinde otomatik olarak sonraki göreve geç. Çalışmayı hiçbir sebeple durdurma.

@MainActor
struct ShoppingView: View {
    @StateObject private var viewModel: ShoppingViewModel
    @State private var showingAddItem = false
    @State private var showingEditItem = false
    @State private var itemToEdit: ShoppingItem?
    @State private var showingShareSheet = false
    @State private var showingSortOptions = false
    @State private var sortOption: SortOption = .byName

    init(authManager: AuthManager) {
        _viewModel = StateObject(wrappedValue: ShoppingViewModel(authManager: authManager))
    }

    enum SortOption {
        case byName
        case byPurchaseStatus
        case byCategory
    }

    var body: some View {
        NavigationView {
            List {
                if viewModel.items.isEmpty {
                    emptyStateView
                } else {
                    ForEach(viewModel.items) { item in
                        ShoppingItemRow(
                            item: item,
                            onToggle: { item in
                                viewModel.togglePurchaseStatus(for: item)
                            },
                            onEdit: { item in
                                itemToEdit = item
                                showingEditItem = true
                            },
                            onDelete: { item in
                                if let index = viewModel.items.firstIndex(where: { $0.id == item.id }) {
                                    viewModel.deleteItems(at: IndexSet(integer: index))
                                }
                            }
                        )
                        .accessibilityIdentifier("row_shopping_item_\(item.id.uuidString.prefix(8))")
                    }
                    .onDelete { indexSet in
                        viewModel.deleteItems(at: indexSet)
                    }
                }
            }
            .navigationTitle("Alışveriş Listesi")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Menu {
                        Button("Sırala: A-Z") {
                            sortOption = .byName
                            viewModel.sort(sortOption: .byName)
                        }
                        Button("Sırala: Alınanlar Sonra") {
                            sortOption = .byPurchaseStatus
                            viewModel.sort(sortOption: .byPurchaseStatus)
                        }
                        Button("Sırala: Kategoriye Göre") {
                            sortOption = .byCategory
                            viewModel.sort(sortOption: .byCategory)
                        }
                    } label: {
                        Image(systemName: "arrow.up.arrow.down")
                    }
                    .accessibilityLabel("Sıralama seçenekleri")
                    .accessibilityIdentifier("menu_sort")
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    HStack {
                        Button(action: {
                            showingShareSheet = true
                        }) {
                            Image(systemName: "square.and.arrow.up")
                        }
                        .help("Listeyi Paylaş")
                        .accessibilityLabel("Alışveriş listesini paylaş")
                        .accessibilityIdentifier("button_share_list")

                        Button(action: {
                            showingAddItem = true
                        }) {
                            Image(systemName: "plus")
                        }
                        .help("Yeni Ürün Ekle")
                        .accessibilityLabel("Yeni ürün ekle")
                        .accessibilityIdentifier("button_add_shopping_item")
                    }
                }
            }
            .sheet(isPresented: $showingAddItem) {
                AddShoppingItemView { item in
                    viewModel.addItem(item)
                }
            }
            .sheet(isPresented: $showingEditItem) {
                if let item = itemToEdit {
                    AddShoppingItemView(item: item) { updatedItem in
                        viewModel.updateItem(updatedItem)
                        itemToEdit = nil
                    }
                }
            }
            .actionSheet(isPresented: $showingShareSheet) {
                ActionSheet(title: Text("Listeyi Paylaş"), message: Text("Alışveriş listenizi nasıl paylaşmak istersiniz?"), buttons: [
                    .default(Text("Mesaj ile Gönder")) {
                        // Implement your code here
                    }
                    .default(Text("E-posta ile Gönder")) {
                        // Implement your code here
                    }
                    .default(Text("Kopyala")) {
                        // Implement your code here
                    }
                    .cancel()
                ])
            }
        }
        .accessibilityIdentifier("screen_shopping_list")
    }

    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Image(systemName: "cart")
                .font(.system(size: 50))
                .foregroundColor(.secondary)

            Text("Alışveriş listeniz boş")
                .font(.headline)

            Text("+ butonu ile ürün ekleyebilirsiniz")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 50)
        }
    }
}

// MARK: - Shopping Item Row
struct ShoppingItemRow: View {
    let item: ShoppingItem
    let onToggle: (ShoppingItem) -> Void
    let onEdit: (ShoppingItem) -> Void
    let onDelete: (ShoppingItem) -> Void

    var body: some View {
        HStack {
            Button(action: {
                onToggle(item)
            }) {
                Image(systemName: item.isPurchased ? "checkmark.circle.fill" : "circle")
                    .foregroundColor(item.isPurchased ? Color("ButtonGreen") : .secondary)
                    .font(.system(size: 24))
            }
            .buttonStyle(PlainButtonStyle())

            VStack(alignment: .leading, spacing: 4) {
                Text(item.name)
                    .strikethrough(item.isPurchased)
                    .foregroundColor(item.isPurchased ? .secondary : .primary)

                if let note = item.note, !note.isEmpty {
                    Text(note)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .strikethrough(item.isPurchased)
                }

                HStack {
                    Text(item.source.rawValue)
                        .font(.caption2)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.secondary.opacity(0.1))
                        .cornerRadius(4)

                    Spacer()

                    if let quantity = item.quantity, let unit = item.unit {
                        Text("\(quantity, specifier: "%.0f") \(unit)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }

            Spacer()

            Image(systemName: "chevron.right")
                .foregroundColor(.secondary)
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .contextMenu {
            Button(action: {
                onToggle(item)
            }) {
                Label(item.isPurchased ? "Alınmadı olarak işaretle" : "Alındı olarak işaretle", systemImage: item.isPurchased ? "circle" : "checkmark.circle")
            }

            Button(action: {
                onEdit(item)
            }) {
                Label("Düzenle", systemImage: "pencil")
            }

            Button(role: .destructive, action: {
                onDelete(item)
            }) {
                Label("Sil", systemImage: "trash")
            }
        }
    }
}

// MARK: - Add Shopping Item View (unchanged)
struct AddShoppingItemView: View {
    @Environment(\.dismiss) var dismiss
    let onSave: (ShoppingItem) -> Void
    var item: ShoppingItem? // If editing, provide the item to edit

    @State private var name = ""
    @State private var quantity = ""
    @State private var unit = ""
    @State private var note = ""
    @State private var selectedSource: ItemSource = .manual

    var body: some View {
        NavigationView {
            Form {
                Section("Ürün Bilgisi") {
                    TextField("Ürün adı", text: $name)

                    TextField("Miktar", text: $quantity)
                        .keyboardType(.decimalPad)

                    TextField("Birim (adet, kg, lt, vb.)", text: $unit)

                    TextField("Not (opsiyonel)", text: $note)
                }

                Section("Kaynak") {
                    Picker("Kaynak", selection: $selectedSource) {
                        ForEach(ItemSource.allCases, id: \.self) { source in
                            Text(source.rawValue).tag(source)
                        }
                    }
                    .pickerStyle(.segmented)
                }
            }
            .navigationTitle(item == nil ? "Yeni Ürün Ekle" : "Ürünü Düzenle")
            .navigationBarItems(
                leading: Button("İptal") { dismiss() },
                trailing: Button("Kaydet") {
                    saveItem()
                }
                .disabled(!isFormValid)
            )
            .onAppear {
                if let item = item {
                    name = item.name
                    quantity = String(format: "%.0f", item.quantity ?? 0)
                    unit = item.unit ?? ""
                    note = item.note ?? ""
                    selectedSource = item.source
                }
            }
        }
    }

    private var isFormValid: Bool {
        !name.isEmpty && !quantity.isEmpty && !unit.isEmpty
    }

    private func saveItem() {
        let item = ShoppingItem(
            id: UUID(), // Note: The view model will override this if needed, but we keep it for now.
            name: name,
            quantity: Double(quantity),
            unit: unit.isEmpty ? nil : unit,
            note: note.isEmpty ? nil : note,
            source: selectedSource,
            isPurchased: false
        )

        onSave(item)
        dismiss()
    }
}