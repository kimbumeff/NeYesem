import Foundation
import FirebaseFirestore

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
    let documentID: String? // Firestore document ID
    let barcode: String?
    let storageLocation: StorageLocation?
    let nutritionalScore: Int?
    let expiryDate: Date?
}

enum OwnerType: String {
    case user = "user"
    case household = "household"
}

enum StorageLocation: String, CaseIterable {
    case pantry = "Pantry"
    case fridge = "Fridge"
    case freezer = "Freezer"
}