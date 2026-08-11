import Foundation
import FirebaseFirestore

// MARK: - InventoryService Protocol
protocol InventoryServiceProtocol {
    func addItem(_ item: InventoryItem, completion: @escaping (Result<Void, Error>) -> Void)
    func addItems(_ items: [InventoryItem], completion: @escaping (Result<Void, Error>) -> Void)
    func updateItem(_ item: InventoryItem, completion: @escaping (Result<Void, Error>) -> Void)
    func deleteItem(id: String, completion: @escaping (Result<Void, Error>) -> Void)
    func listenToItems(userId: String?, completion: @escaping (Result<[InventoryItem], Error>) -> Void) -> ListenerRegistration
}

// MARK: - InventoryService Implementation
final class InventoryService: InventoryServiceProtocol {
    private let db: Firestore

    init(db: Firestore = Firestore.firestore()) {
        self.db = db
    }

    func addItem(_ item: InventoryItem, completion: @escaping (Result<Void, Error>) -> Void) {
        var data: [String: Any] = [
            "displayName": item.displayName,
            "normalizedName": item.normalizedName,
            "quantity": item.quantity ?? 0,
            "unit": item.unit ?? "",
            "category": item.category ?? "",
            "brand": item.brand ?? "",
            "source": item.source.rawValue, // Now uses String value from ItemSource
            "ownerType": item.ownerType.rawValue,
            "createdBy": item.createdBy,
            "createdAt": Timestamp(date: item.createdAt),
            "updatedAt": Timestamp(date: item.updatedAt)
        ]

        // Add ownerId if provided
        if !item.ownerId.isEmpty {
            data["ownerId"] = item.ownerId
        }

        // Add optional fields
        if let barcode = item.barcode, !barcode.isEmpty {
            data["barcode"] = barcode
        }
        if let storageLocation = item.storageLocation {
            data["storageLocation"] = storageLocation.rawValue
        }
        if let nutritionalScore = item.nutritionalScore {
            data["nutritionalScore"] = nutritionalScore
        }
        if let expiryDate = item.expiryDate {
            data["expiryDate"] = Timestamp(date: expiryDate)
        }

        // Use auto-generated ID
        db.collection("items").addDocument(data: data) { error in
            if let error = error {
                completion(.failure(error))
            } else {
                completion(.success(()))
            }
        }
    }

    func addItems(_ items: [InventoryItem], completion: @escaping (Result<Void, Error>) -> Void) {
        let batch = db.batch()

        items.forEach { item in
            let ref = db.collection("items").document()

            var data: [String: Any] = [
                "displayName": item.displayName,
                "normalizedName": item.normalizedName,
                "quantity": item.quantity ?? 0,
                "unit": item.unit ?? "",
                "category": item.category ?? "",
                "brand": item.brand ?? "",
                "source": item.source.rawValue, // Now uses String value from ItemSource
                "ownerType": item.ownerType.rawValue,
                "createdBy": item.createdBy,
                "createdAt": Timestamp(date: item.createdAt),
                "updatedAt": Timestamp(date: item.updatedAt)
            ]

            // Add ownerId if provided
            if !item.ownerId.isEmpty {
                data["ownerId"] = item.ownerId
            }

            // Add optional fields
            if let barcode = item.barcode, !barcode.isEmpty {
                data["barcode"] = barcode
            }
            if let storageLocation = item.storageLocation {
                data["storageLocation"] = storageLocation.rawValue
            }
            if let nutritionalScore = item.nutritionalScore {
                data["nutritionalScore"] = nutritionalScore
            }
            if let expiryDate = item.expiryDate {
                data["expiryDate"] = Timestamp(date: expiryDate)
            }

            batch.setData(data, document: ref)
        }

        batch.commit { error in
            if let error = error {
                completion(.failure(error))
            } else {
                completion(.success(()))
            }
        }
    }

    func updateItem(_ item: InventoryItem, completion: @escaping (Result<Void, Error>) -> Void) {
        guard let documentID = item.documentID else {
            completion(.failure(NSError(domain: "", code: -1, userInfo: [NSLocalizedDescriptionKey: "No document ID for item"])))
            return
        }

        let ref = db.collection("items").document(documentID)

        var data: [String: Any] = [
            "displayName": item.displayName,
            "normalizedName": item.normalizedName,
            "quantity": item.quantity ?? 0,
            "unit": item.unit ?? "",
            "category": item.category ?? "",
            "brand": item.brand ?? "",
            "source": item.source.rawValue,
            "ownerType": item.ownerType.rawValue,
            "updatedAt": Timestamp(date: item.updatedAt)
        ]

        // We don't update the createdAt or createdBy on update
        // We also don't change the ownerId on update (should be immutable)
        // But we do update ownerId if it's provided (in case it was missing before)
        if !item.ownerId.isEmpty {
            data["ownerId"] = item.ownerId
        }

        ref.updateData(data) { error in
            if let error = error {
                completion(.failure(error))
            } else {
                completion(.success(()))
            }
        }
    }

    func deleteItem(id: String, completion: @escaping (Result<Void, Error>) -> Void) {
        db.collection("items").document(id).delete { error in
            if let error = error {
                completion(.failure(error))
            } else {
                completion(.success(()))
            }
        }
    }

    func listenToItems(userId: String?, completion: @escaping (Result<[InventoryItem], Error>) -> Void) -> ListenerRegistration {
        var query: Query

        if let userId = userId, !userId.isEmpty {
            query = db.collection("items").whereField("ownerId", isEqualTo: userId)
        } else {
            // If no user ID, listen to all items (or handle appropriately based on your app's logic)
            query = db.collection("items")
        }

        return query.addSnapshotListener { snapshot, error in
            if let error = error {
                completion(.failure(error))
                return
            }

            guard let documents = snapshot?.documents else {
                completion(.success([]))
                return
            }

            var items: [InventoryItem] = []

            for document in documents {
                let data = document.data()
                let id = document.documentID

                let displayName = data["displayName"] as? String ?? ""
                let normalizedName = data["normalizedName"] as? String ?? ""
                let quantity = data["quantity"] as? Double
                let unit = data["unit"] as? String ?? ""
                let category = data["category"] as? String ?? ""
                let brand = data["brand"] as? String
                let sourceRaw = data["source"] as? String ?? ItemSource.manual.rawValue
                let ownerTypeRaw = data["ownerType"] as? String ?? "user"
                let ownerId = data["ownerId"] as? String ?? ""
                let createdBy = data["createdBy"] as? String ?? ""
                let createdAtTimestamp = data["createdAt"] as? Timestamp
                let updatedAtTimestamp = data["updatedAt"] as? Timestamp
                let barcode = data["barcode"] as? String
                let storageLocationRaw = data["storageLocation"] as? String
                let nutritionalScore = data["nutritionalScore"] as? Int
                let expiryDateTimestamp = data["expiryDate"] as? Timestamp

                let source: ItemSource = ItemSource(rawValue: sourceRaw) ?? .manual

                let ownerType: OwnerType = (ownerTypeRaw == "household") ? .household : .user

                let createdAt = createdAtTimestamp?.dateValue() ?? Date()
                let updatedAt = updatedAtTimestamp?.dateValue() ?? Date()
                let expiryDate = expiryDateTimestamp?.dateValue()
                let storageLocation = storageLocationRaw.flatMap { StorageLocation(rawValue: $0) }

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
                    updatedAt: updatedAt,
                    documentID: id,
                    barcode: barcode,
                    storageLocation: storageLocation,
                    nutritionalScore: nutritionalScore,
                    expiryDate: expiryDate
                )

                items.append(item)
            }

            completion(.success(items))
        }
    }
}