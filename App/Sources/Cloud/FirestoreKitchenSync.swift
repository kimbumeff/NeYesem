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

    private enum SyncReadError: Error { case pendingWrites, invalidDocumentID }

    // MARK: Read

    func fetch() async throws -> KitchenSnapshot {
        // Server only: an offline cache could look empty and the merge would then overwrite
        // the user's real cloud data (allergies included). Offline, this throws and we retry later.
        let inventory = try await inventoryRef.getDocuments(source: .server)
        let shopping = try await shoppingRef.getDocuments(source: .server)
        let recipes = try await recipesRef.getDocuments(source: .server)
        let preferences = try await preferencesRef.getDocument(source: .server)
        // Server reads can still include this device's unacknowledged Firestore overlay.
        guard !inventory.metadata.hasPendingWrites, !shopping.metadata.hasPendingWrites,
              !recipes.metadata.hasPendingWrites, !preferences.metadata.hasPendingWrites else {
            throw SyncReadError.pendingWrites
        }
        return try KitchenSnapshot(
            inventory: Self.decodeAll(inventory, as: InventoryItem.self),
            shopping: Self.decodeAll(shopping, as: ShoppingItem.self),
            preferences: Self.decodePreferences(preferences),
            savedRecipes: Self.decodeAll(recipes, as: SavedRecipe.self)
        )
    }

    func startListening(
        onUpdate: @escaping @MainActor (CloudUpdate) -> Void,
        onError: @escaping @MainActor (Error) -> Void
    ) {
        stopListening()
        listeners = [
            inventoryRef.addSnapshotListener(includeMetadataChanges: true) { snapshot, error in
                if let snapshot, error == nil, snapshot.metadata.isFromCache || snapshot.metadata.hasPendingWrites { return }
                Self.deliver(snapshot, error, onUpdate, onError) {
                    .inventory(try Self.decodeAll($0, as: InventoryItem.self))
                }
            },
            shoppingRef.addSnapshotListener(includeMetadataChanges: true) { snapshot, error in
                if let snapshot, error == nil, snapshot.metadata.isFromCache || snapshot.metadata.hasPendingWrites { return }
                Self.deliver(snapshot, error, onUpdate, onError) {
                    .shopping(try Self.decodeAll($0, as: ShoppingItem.self))
                }
            },
            recipesRef.addSnapshotListener(includeMetadataChanges: true) { snapshot, error in
                if let snapshot, error == nil, snapshot.metadata.isFromCache || snapshot.metadata.hasPendingWrites { return }
                Self.deliver(snapshot, error, onUpdate, onError) {
                    .savedRecipes(try Self.decodeAll($0, as: SavedRecipe.self))
                }
            },
            preferencesRef.addSnapshotListener(includeMetadataChanges: true) { snapshot, error in
                if let snapshot, error == nil, snapshot.metadata.isFromCache || snapshot.metadata.hasPendingWrites { return }
                Self.deliver(snapshot, error, onUpdate, onError) {
                    .preferences(try Self.decodePreferences($0))
                }
            }
        ]
    }

    func stopListening() {
        listeners.forEach { $0.remove() }
        listeners = []
    }

    // MARK: Write

    func push(_ changes: KitchenChanges, completion: @escaping @MainActor (Error?) -> Void) throws {
        guard !changes.isEmpty else { completion(nil); return }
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

        let batches = writes.chunked(into: Self.batchLimit)
        let result = BatchResult(remaining: batches.count, completion: completion)
        for chunk in batches {
            let batch = db.batch()
            chunk.forEach { $0(batch) }
            batch.commit { error in
                Task { @MainActor in result.receive(error) }
            }
        }
    }

    @MainActor
    private final class BatchResult {
        var remaining: Int
        let completion: @MainActor (Error?) -> Void
        init(remaining: Int, completion: @escaping @MainActor (Error?) -> Void) {
            self.remaining = remaining
            self.completion = completion
        }
        func receive(_ error: Error?) {
            guard remaining > 0 else { return }
            remaining = error == nil ? remaining - 1 : 0
            if remaining == 0 { completion(error) }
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

    nonisolated private static func deliver<Snapshot>(
        _ snapshot: Snapshot?,
        _ error: Error?,
        _ onUpdate: @escaping @MainActor (CloudUpdate) -> Void,
        _ onError: @escaping @MainActor (Error) -> Void,
        decode: (Snapshot) throws -> CloudUpdate
    ) {
        do {
            if let error { throw error }
            guard let snapshot else { return }
            let update = try decode(snapshot)
            Task { @MainActor in onUpdate(update) }
        } catch {
            logger.error("Listener failed: \(error.localizedDescription, privacy: .private)")
            Task { @MainActor in onError(error) }
        }
    }

    // A collection is a replacement, not a delta. Omitting one bad document would
    // be indistinguishable from a remote deletion on a previously synced device.
    nonisolated static func checkedRecords<Source, Record: Identifiable>(
        _ sources: [Source], decode: (Source) throws -> (String, Record)
    ) throws -> [Record] where Record.ID == UUID {
        var ids = Set<UUID>()
        return try sources.map { source in
            let (key, record) = try decode(source)
            guard UUID(uuidString: key) == record.id, ids.insert(record.id).inserted else {
                throw SyncReadError.invalidDocumentID
            }
            return record
        }
    }

    nonisolated private static func decodeAll<Record: Decodable & Identifiable>(
        _ snapshot: QuerySnapshot, as type: Record.Type
    ) throws -> [Record] where Record.ID == UUID {
        try checkedRecords(snapshot.documents) { document in
            (document.documentID, try document.data(as: Record.self))
        }
    }

    // Only an absent document represents empty preferences. Malformed data stops
    // the merge so the client cannot publish defaults over an existing allergy list.
    nonisolated private static func decodePreferences(_ snapshot: DocumentSnapshot) throws -> UserPreferences {
        guard snapshot.exists else { return .empty }
        return try snapshot.data(as: UserPreferences.self)
    }
}
