import Foundation
import NeYesemCore

/// A change pushed from the cloud copy (another device, or the server confirming our own write).
enum CloudUpdate: Sendable {
    case inventory([InventoryItem])
    case shopping([ShoppingItem])
    case preferences(UserPreferences)
    case savedRecipes([SavedRecipe])
}

/// Cloud copy of one user's kitchen. The store stays the single source of truth for the UI;
/// this only moves data to and from the server.
@MainActor
protocol KitchenCloudSync: AnyObject {
    /// Everything currently stored for the user (empty snapshot when nothing is stored yet).
    func fetch() async throws -> KitchenSnapshot
    /// Queues writes. Applied to the local cache immediately and sent when online.
    func push(_ changes: KitchenChanges, completion: @escaping @MainActor (Error?) -> Void) throws
    func startListening(
        onUpdate: @escaping @MainActor (CloudUpdate) -> Void,
        onError: @escaping @MainActor (Error) -> Void
    )
    func stopListening()
    /// Permanently removes the user's cloud data. Requires a connection.
    func deleteAll() async throws
}

enum SyncStatus: Equatable {
    case off
    case connecting
    case on
    case failed
}

extension Array {
    /// Splits into consecutive slices of at most `size` elements.
    func chunked(into size: Int) -> [[Element]] {
        guard size > 0 else { return [self] }
        return stride(from: 0, to: count, by: size).map { Array(self[$0..<Swift.min($0 + size, count)]) }
    }
}
