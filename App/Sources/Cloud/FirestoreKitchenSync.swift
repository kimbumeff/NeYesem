import FirebaseFirestore
import Foundation
import NeYesemCore
import os

/// Whose kitchen is synced: the user's own, or the household they belong to.
enum KitchenOwner: Equatable, Sendable {
    case user(uid: String)
    case household(id: String)
}

/// Firestore layout (see firebase/firestore.rules):
///   {kitchen}/inventory/{itemId}      kitchen = users/{uid} or households/{householdId}
///   {kitchen}/shopping/{itemId}
///   {kitchen}/recipes/{savedRecipeId}
///   users/{uid}/settings/preferences   always personal (allergies are per person)
@MainActor
final class FirestoreKitchenSync: KitchenCloudSync {
    /// Firestore allows 500 writes per batch; stay below it.
    private static let batchLimit = 450
    nonisolated private static let logger = Logger(subsystem: "com.neyesem.app", category: "FirestoreSync")

    private let db: Firestore
    private let userRef: DocumentReference
    private let kitchenRef: DocumentReference
    private var listeners: [ListenerRegistration] = []
    private var onError: (@MainActor (Error) -> Void)?

    init(uid: String, owner: KitchenOwner? = nil, db: Firestore = Firestore.firestore()) {
        self.db = db
        self.userRef = db.collection("users").document(uid)
        switch owner ?? .user(uid: uid) {
        case let .user(ownerUID): kitchenRef = db.collection("users").document(ownerUID)
        case let .household(id): kitchenRef = db.collection("households").document(id)
        }
    }

    private var inventoryRef: CollectionReference { kitchenRef.collection("inventory") }
    private var shoppingRef: CollectionReference { kitchenRef.collection("shopping") }
    private var recipesRef: CollectionReference { kitchenRef.collection("recipes") }
    private var preferencesRef: DocumentReference { userRef.collection("settings").document("preferences") }

    // MARK: Read

    func fetch() async throws -> KitchenSnapshot {
        // Server only: an offline cache could look empty and the merge would then overwrite
        // the user's real cloud data (allergies included). Offline, this throws and we retry later.
        let inventory = try await inventoryRef.getDocuments(source: .server)
        let shopping = try await shoppingRef.getDocuments(source: .server)
        let recipes = try await recipesRef.getDocuments(source: .server)
        let preferences = try await preferencesRef.getDocument(source: .server)
        return KitchenSnapshot(
            inventory: Self.decodeAll(inventory, as: InventoryItem.self),
            shopping: Self.decodeAll(shopping, as: ShoppingItem.self),
            preferences: Self.decodePreferences(preferences) ?? .empty,
            savedRecipes: Self.decodeAll(recipes, as: SavedRecipe.self)
        )
    }

    func startListening(
        onUpdate: @escaping @MainActor (CloudUpdate) -> Void,
        onError: @escaping @MainActor (Error) -> Void
    ) {
        stopListening()
        self.onError = onError
        listeners = [
            inventoryRef.addSnapshotListener { snapshot, error in
                let update = snapshot.map { CloudUpdate.inventory(Self.decodeAll($0, as: InventoryItem.self)) }
                Self.deliver(update, error, onUpdate, onError)
            },
            shoppingRef.addSnapshotListener { snapshot, error in
                let update = snapshot.map { CloudUpdate.shopping(Self.decodeAll($0, as: ShoppingItem.self)) }
                Self.deliver(update, error, onUpdate, onError)
            },
            recipesRef.addSnapshotListener { snapshot, error in
                let update = snapshot.map { CloudUpdate.savedRecipes(Self.decodeAll($0, as: SavedRecipe.self)) }
                Self.deliver(update, error, onUpdate, onError)
            },
            preferencesRef.addSnapshotListener { snapshot, error in
                // An unreadable document must never wipe the user's allergies: skip it instead.
                let update = snapshot.flatMap(Self.decodePreferences).map(CloudUpdate.preferences)
                Self.deliver(update, error, onUpdate, onError)
            }
        ]
    }

    func stopListening() {
        listeners.forEach { $0.remove() }
        listeners = []
        onError = nil
    }

    // MARK: Write

    func push(_ changes: KitchenChanges) throws {
        guard !changes.isEmpty else { return }
        let encoder = Firestore.Encoder()
        var writes: [(WriteBatch) -> Void] = []

        for item in changes.inventory.upserts {
            let data = try encoder.encode(item)
            let ref = inventoryRef.document(item.id.uuidString)
            writes.append { $0.setData(data, forDocument: ref) }
        }
        for id in changes.inventory.deletions {
            let ref = inventoryRef.document(id.uuidString)
            writes.append { $0.deleteDocument(ref) }
        }
        for item in changes.shopping.upserts {
            let data = try encoder.encode(item)
            let ref = shoppingRef.document(item.id.uuidString)
            writes.append { $0.setData(data, forDocument: ref) }
        }
        for id in changes.shopping.deletions {
            let ref = shoppingRef.document(id.uuidString)
            writes.append { $0.deleteDocument(ref) }
        }
        for item in changes.savedRecipes.upserts {
            let data = try encoder.encode(item)
            let ref = recipesRef.document(item.id.uuidString)
            writes.append { $0.setData(data, forDocument: ref) }
        }
        for id in changes.savedRecipes.deletions {
            let ref = recipesRef.document(id.uuidString)
            writes.append { $0.deleteDocument(ref) }
        }
        if let preferences = changes.preferences {
            let data = try encoder.encode(preferences)
            let ref = preferencesRef
            writes.append { $0.setData(data, forDocument: ref) }
        }

        for chunk in writes.chunked(into: Self.batchLimit) {
            let batch = db.batch()
            chunk.forEach { $0(batch) }
            // The completion only runs once the server accepts or rejects the write;
            // offline, the change is already visible locally and is retried automatically.
            // `onError` is read when the answer arrives, not now: the first upload in
            // `connectCloud` is pushed before `startListening` installs the handler.
            batch.commit { [weak self] error in
                guard let error else { return }
                Self.logger.error("Batch commit failed: \(error.localizedDescription, privacy: .private)")
                Task { @MainActor in self?.onError?(error) }
            }
        }
    }

    /// Deletes the personal kitchen and preferences. Household data is left to the household
    /// (leaving it is handled by the household service).
    func deleteAll() async throws {
        stopListening()
        let personal = userRef
        let collections = ["inventory", "shopping", "recipes"].map { personal.collection($0) }
        for collection in collections {
            let documents = try await collection.getDocuments(source: .server).documents
            for chunk in documents.chunked(into: Self.batchLimit) {
                let batch = db.batch()
                chunk.forEach { batch.deleteDocument($0.reference) }
                try await batch.commit()
            }
        }
        try await preferencesRef.delete()
        // Only the server-side quota marker. The StoreKit subscription remains with Apple.
        try await personal.collection("entitlements").document("current").delete()
    }

    // MARK: Decoding

    nonisolated private static func deliver(
        _ update: CloudUpdate?,
        _ error: Error?,
        _ onUpdate: @escaping @MainActor (CloudUpdate) -> Void,
        _ onError: @escaping @MainActor (Error) -> Void
    ) {
        if let error {
            logger.error("Listener failed: \(error.localizedDescription, privacy: .private)")
            Task { @MainActor in onError(error) }
        } else if let update {
            Task { @MainActor in onUpdate(update) }
        }
    }

    /// Skips (and logs) documents that cannot be decoded instead of failing the whole collection.
    nonisolated private static func decodeAll<Record: Decodable>(_ snapshot: QuerySnapshot, as type: Record.Type) -> [Record] {
        snapshot.documents.compactMap { document in
            do {
                return try document.data(as: Record.self)
            } catch {
                logger.error("Skipping unreadable document \(document.documentID, privacy: .private): \(String(describing: error), privacy: .private)")
                return nil
            }
        }
    }

    /// `.empty` when nothing is stored yet; `nil` when the stored document cannot be read.
    nonisolated private static func decodePreferences(_ snapshot: DocumentSnapshot) -> UserPreferences? {
        guard snapshot.exists else { return .empty }
        do {
            return try snapshot.data(as: UserPreferences.self)
        } catch {
            logger.error("Unreadable preferences: \(String(describing: error), privacy: .private)")
            return nil
        }
    }
}
