import SwiftUI

struct ShoppingView: View {
    @StateObject private var viewModel = ShoppingViewModel()
    @State private var showingAddItem = false

    var body: some View {
        NavigationView {
            List {
                if viewModel.items.isEmpty {
                    emptyStateView
                } else {
                    ForEach($viewModel.items) { $item in
                        ShoppingItemRow(item: $item)
                    }
                    .onDelete(perform: viewModel.deleteItem)
                }
            }
            .navigationTitle("Alışveriş")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    EditButton()
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: { showingAddItem = true }) {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingAddItem) {
                AddShoppingItemView { item in
                    viewModel.addItem(item)
                }
            }
        }
    }

    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Image(systemName: "cart")
                .font(.system(size: 50))
                .foregroundColor(.gray)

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

struct ShoppingItemRow: View {
    @Binding var item: ShoppingItem

    var body: some View {
        HStack {
            Button(action: {
                item.isPurchased.toggle()
            }) {
                Image(systemName: item.isPurchased ? "checkmark.circle.fill" : "circle")
                    .foregroundColor(item.isPurchased ? .green : .gray)
                    .font(.system(size: 24))
            }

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
                        .background(Color.gray.opacity(0.1))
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
                .foregroundColor(.gray)
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .onTapGesture {
            item.isPurchased.toggle()
        }
    }
}

final class ShoppingViewModel: ObservableObject {
    @Published private(set) var items: [ShoppingItem] = []

    init() {
        loadSampleData()
    }

    func addItem(_ item: ShoppingItem) {
        items.append(item)
        items.sort { $0.name < $1.name }
    }

    func deleteItem(at offsets: IndexSet) {
        items.remove(atOffsets: offsets)
    }

    private func loadSampleData() {
        // Sample data for demonstration
        items = [
            ShoppingItem(
                id: UUID(),
                name: "Domates",
                quantity: 5,
                unit: "adet",
                note: "Ördek boyu",
                source: .manual,
                isPurchased: false
            ),
            ShoppingItem(
                id: UUID(),
                name: "Peynir",
                quantity: 250,
                unit: "gram",
                note: "Taze kaşar",
                source: .recipe,
                isPurchased: true
            ),
            ShoppingItem(
                id: UUID(),
                name: "Zeytinyağı",
                quantity: 1,
                unit: "litre",
                note: "",
                source: .aiRecipe,
                isPurchased: false
            )
        ]
    }
}

struct ShoppingItem: Identifiable, Equatable {
    let id: UUID
    var name: String
    var quantity: Double?
    var unit: String?
    var note: String?
    var source: ItemSource
    var isPurchased: Bool
}

enum ItemSource: String, CaseIterable {
    case manual = "Elle Eklendi"
    case recipe = "Tarifтен"
    case aiRecipe = "AI Üretti"
    case inventory = "Stoktan"
}

struct AddShoppingItemView: View {
    @Environment(\.dismiss) var dismiss
    let onSave: (ShoppingItem) -> Void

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

                Button("Ekle") {
                    saveItem()
                }
                .frame(maxWidth: .infinity)
                .disabled(!isFormValid)
            }
            .navigationTitle("Ürün Ekle")
            .navigationBarItems(
                leading: Button("İptal") { dismiss() },
                trailing: Button("Ekle") { saveItem() }
                    .disabled(!isFormValid)
            )
        }
    }

    private var isFormValid: Bool {
        !name.isEmpty && !quantity.isEmpty && !unit.isEmpty
    }

    private func saveItem() {
        let item = ShoppingItem(
            id: UUID(),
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