import Foundation
import Combine
import FirebaseFirestore
import FirebaseAuth

// Importers/Callers: Features/Shopping/ShoppingView.swift, Services/BackupService.swift (extensions)
// Affected API: FirebaseFirestore, FirebaseAuth, Combine
// Data Schemas: ShoppingItem, ItemSource
// User's verbatim instruction: Planı uygulamaya başla. CLAUDE.md dosyasındaki tüm kurallara eksiksiz uy. Hiçbir aşamada benden onay bekleme. Hiçbir aşamada soru sorma. Karar veremediğin durumlarda en mantıklı çözümü kendin seç ve devam et. WORK_PLAN.md dosyasındaki öncelik sırasını takip et. Bir görev bittiğinde otomatik olarak sonraki göreve geç. Çalışmayı hiçbir sebeple durdurma.

/// ViewModel for the Shopping List feature
@MainActor
final class ShoppingViewModel: ObservableObject {
    // MARK: - Published Properties
    @Published private(set) var items: [ShoppingItem] = []

    // MARK: - Private Properties
    private var listener: ListenerRegistration?
    private var _sortOption: SortOption = .byName
    private let authManager: AuthManager

    // MARK: - Sort Options
    enum SortOption {
        case byName
        case byPurchaseStatus
        case byCategory
    }

    // MARK: - Initialization
    init(authManager: AuthManager) {
        self.authManager = authManager
    }

    deinit {
        listener?.remove()
    }

    // MARK: - Listener Lifecycle Control

    /// Start listening to shopping list changes (called on view appear)
    public func startListeningIfNeeded() {
        guard listener == nil else { return }
        startListening()
    }

    /// Stop listening to shopping list changes (called on view disappear)
    public func stopListening() {
        listener?.remove()
        listener = nil
    }

    // MARK: - Firestore Listener

    private func startListening() {
        guard let userId = authManager.currentUser?.uid, !userId.isEmpty else {
            // If no user, listen to all items (or handle appropriately)
            listener = Firestore.firestore()
                .collection("shoppingItems")
                .addSnapshotListener { [weak self] snapshot, error in
                    self?.handleSnapshot(snapshot: snapshot, error: error)
                }
            return
        }

        listener = Firestore.firestore()
            .collection("shoppingItems")
            .whereField("userId", isEqualTo: userId)
            .addSnapshotListener { [weak self] snapshot, error in
                self?.handleSnapshot(snapshot: snapshot, error: error)
            }
    }

    private func handleSnapshot(snapshot: QuerySnapshot?, error: Error?) {
        guard let self = self else { return }

        if let error = error {
            print("Error listening to Firestore: \(error)")
            return
        }

        guard let documents = snapshot?.documents else {
            print("No documents")
            return
        }

        var newItems: [ShoppingItem] = []
        for doc in documents {
            let data = doc.data()
            let id = UUID(uuidString: data["id"] as? String ?? "") ?? UUID()
            let name = data["name"] as? String ?? ""
            let quantity = data["quantity"] as? Double
            let unit = data["unit"] as? String ?? ""
            let note = data["note"] as? String ?? ""
            let sourceRaw = data["source"] as? String ?? ItemSource.manual.rawValue
            let source = ItemSource(rawValue: sourceRaw) ?? .manual
            let isPurchased = data["isPurchased"] as? Bool ?? false

            let item = ShoppingItem(
                id: id,
                name: name,
                quantity: quantity == 0 ? nil : quantity,
                unit: unit.isEmpty ? nil : unit,
                note: note.isEmpty ? nil : note,
                source: source,
                isPurchased: isPurchased,
                documentID: doc.documentID
            )
            newItems.append(item)
        }
        self.items = newItems
        // Apply the current sort
        sort(sortOption: _sortOption)
    }

    // MARK: - CRUD Operations

    func addItem(_ item: ShoppingItem) {
        guard let userId = authManager.currentUser?.uid, !userId.isEmpty else {
            print("No user ID")
            return
        }

        var item = item
        item.id = UUID()

        let db = Firestore.firestore()
        var data: [String: Any] = [
            "id": item.id.uuidString,
            "name": item.name,
            "quantity": item.quantity ?? 0,
            "unit": item.unit ?? "",
            "note": item.note ?? "",
            "source": item.source.rawValue,
            "isPurchased": item.isPurchased,
            "userId": userId,
            "createdAt": Timestamp(date: Date()),
            "updatedAt": Timestamp(date: Date())
        ]

        // Add to Firestore
        let docRef = db.collection("shoppingItems").document()
        item.documentID = docRef.documentID
        docRef.setData(data) { err in
            if let err = err {
                print("Error adding item: \(err)")
            } else {
                print("Item added successfully")
            }
        }
    }

    func updateItem(_ item: ShoppingItem) {
        guard let documentID = item.documentID else {
            print("No document ID for item")
            return
        }

        let db = Firestore.firestore()
        let ref = db.collection("shoppingItems").document(documentID)

        var data: [String: Any] = [
            "name": item.name,
            "quantity": item.quantity ?? 0,
            "unit": item.unit ?? "",
            "note": item.note ?? "",
            "source": item.source.rawValue,
            "isPurchased": item.isPurchased,
            "updatedAt": Timestamp(date: Date())
        ]

        // We don't update the userId or createdAt on update
        // We also don't change the id

        ref.updateData(data) { err in
            if let err = err {
                print("Error updating item: \(err)")
            } else {
                print("Item updated successfully")
            }
        }
    }

    func deleteItems(at offsets: IndexSet) {
        offsets.forEach { index in
            let item = items[index]
            guard let documentID = item.documentID else {
                print("No document ID for item, cannot delete from Firestore")
                return
            }

            let db = Firestore.firestore()
            db.collection("shoppingItems").document(documentID).delete { error in
                if let error = error {
                    print("Error removing item: \(error)")
                } else {
                    print("Item successfully removed!")
                }
            }
        }
        // Remove from local array
        items.remove(atOffsets: offsets)
    }

    func togglePurchaseStatus(for item: ShoppingItem) {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        var itemToUpdate = items[index]
        itemToUpdate.isPurchased.toggle()
        updateItem(itemToUpdate)
    }

    // MARK: - Sorting

    var sortOption: SortOption {
        get { _sortOption }
        set {
            _sortOption = newValue
            sort(sortOption: newValue)
        }
    }

    func sort(sortOption: SortOption) {
        switch sortOption {
        case .byName:
            items.sort { $0.name.lowercased() < $1.name.lowercased() }
        case .byPurchaseStatus:
            items.sort { !$0.isPurchased && $1.isPurchased } // Unpurchased first
        case .byCategory:
            // Sorting by category (source) then by name
            items.sort {
                if $0.source.rawValue == $1.source.rawValue {
                    return $0.name.lowercased() < $1.name.lowercased()
                }
                return $0.source.rawValue < $1.source.rawValue
            }
        }
    }
}