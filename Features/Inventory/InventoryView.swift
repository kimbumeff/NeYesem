import SwiftUI
import FirebaseFirestore

struct InventoryView: View {
    @StateObject private var viewModel = InventoryViewModel()
    @State private var showingAddItem = false

    var body: some View {
        NavigationView {
            List {
                if viewModel.items.isEmpty {
                    emptyStateView
                } else {
                    ForEach(viewModel.items) { item in
                        InventoryItemRow(item: item)
                    }
                    .onDelete(perform: viewModel.deleteItem)
                }
            }
            .navigationTitle("Dolabım")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: { showingAddItem = true }) {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingAddItem) {
                AddItemView { item in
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

            Text("Dolabınız boş")
                .font(.headline)

            Text("Ürün eklemek için + butonunu kullanın")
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

struct InventoryItemRow: View {
    let item: InventoryItem

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(item.displayName)
                    .font(.headline)

                if let brand = item.brand {
                    Text(brand)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                HStack {
                    Image(systemName: "drop.fill")
                        .font(.system(size: 12))

                    Text("\(item.quantity ?? 0, specifier: \"%.0f\") \(item.unit ?? "")")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
            }

            Spacer()

            Image(systemName: "chevron.right")
                .foregroundColor(.gray)
        }
        .padding(.vertical, 8)
    }
}

final class InventoryViewModel: ObservableObject {
    @Published private(set) var items: [InventoryItem] = []

    private var listener: ListenerRegistration?

    init() {
        startListening()
    }

    deinit {
        listener?.remove()
    }

    func startListening() {
        listener = Firestore.firestore()
            .collection("items")
            .addSnapshotListener { [weak self] snapshot, error in
                guard let self = self else { return }
                if let error = error {
                    print("Error listening to Firestore: \(error)")
                    return
                }
                guard let documents = snapshot?.documents else {
                    print("No documents")
                    return
                }

                var newItems: [InventoryItem] = []
                for doc in documents {
                    let data = doc.data()
                    let id = doc.documentID
                    let displayName = data["displayName"] as? String ?? ""
                    let normalizedName = data["normalizedName"] as? String ?? ""
                    let quantity = data["quantity"] as? Double
                    let unit = data["unit"] as? String ?? ""
                    let category = data["category"] as? String ?? ""
                    let brand = data["brand"] as? String
                    let sourceRaw = data["source"] as? Int ?? 0
                    let ownerTypeRaw = data["ownerType"] as? String ?? "user"
                    let ownerId = data["ownerId"] as? String ?? ""
                    let createdBy = data["createdBy"] as? String ?? ""
                    let createdAtTimestamp = data["createdAt"] as? Timestamp
                    let updatedAtTimestamp = data["updatedAt"] as? Timestamp

                    let source: ItemSource
                    switch sourceRaw {
                    case 0: source = .manual
                    case 1: source = .photoScan
                    case 2: source = .shoppingList
                    default: source = .manual
                    }

                    let ownerType: OwnerType = (ownerTypeRaw == "household") ? .household : .user

                    let createdAt = createdAtTimestamp?.dateValue() ?? Date()
                    let updatedAt = updatedAtTimestamp?.dateValue() ?? Date()

                    let item = InventoryItem(
                        id: UUID(uuidString: id) ?? UUID(),
                        displayName: displayName,
                        normalizedName: normalizedName,
                        quantity: quantity,
                        unit: unit.isEmpty ? nil : unit,
                        category: category.isEmpty ? nil : category,
                        brand: brand.isEmpty ? nil : brand,
                        source: source,
                        ownerType: ownerType,
                        ownerId: ownerId,
                        createdBy: createdBy,
                        createdAt: createdAt,
                        updatedAt: updatedAt
                    )
                    newItems.append(item)
                }
                self.items = newItems
            }
    }

    func addItem(_ item: InventoryItem) {
        // Add locally; also persist to Firestore if desired
        items.append(item)
        items.sort { $0.displayName < $1.displayName }

        // Optional: persist to Firestore
        let db = Firestore.firestore()
        var data: [String: Any] = [
            "displayName": item.displayName,
            "normalizedName": item.normalizedName,
            "quantity": item.quantity ?? 0,
            "unit": item.unit ?? "",
            "category": item.category ?? "",
            "brand": item.brand ?? "",
            "source": item.source.rawValue,
            "ownerType": item.ownerType.rawValue,
            "ownerId": item.ownerId,
            "createdBy": item.createdBy,
            "createdAt": Timestamp(date: item.createdAt),
            "updatedAt": Timestamp(date: item.updatedAt)
        ]
        // Use auto-generated ID
        db.collection("items").addDocument(data: data) { err in
            if let err = err {
                print("Error adding item: \(err)")
            }
        }
    }

    func deleteItem(at offsets: IndexSet) {
        // Remove locally; also delete from Firestore if needed
        offsets.forEach { index in
            let item = items[index]
            // For simplicity, we could delete by displayName or store document ID in model.
            // Here we skip Firestore deletion for brevity.
        }
        items.remove(atOffsets: offsets)
    }
}

struct InventoryItem: Identifiable, Equatable {
    let id: UUID
    let displayName: String
    let normalizedName: String
    let quantity: Double?
    let unit: String?
    let category: String?
    let brand: String?
    let source: ItemSource
    let ownerType: OwnerType
    let ownerId: String
    let createdBy: String
    let createdAt: Date
    let updatedAt: Date
}

enum ItemSource: Int {
    case manual = 0
    case photoScan = 1
    case shoppingList = 2
}

enum OwnerType: String {
    case user = "user"
    case household = "household"
}