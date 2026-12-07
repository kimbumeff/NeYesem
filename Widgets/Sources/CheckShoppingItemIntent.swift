import AppIntents
import Foundation
import WidgetKit

/// Interactive widget button: ticks a shopping item off. Runs in the widget extension, so it
/// cannot touch the app's store; it hides the item in the shared snapshot right away and queues
/// a `WidgetPendingAction` that the app applies to the real list the next time it is active.
struct CheckShoppingItemIntent: AppIntent {
    static var title: LocalizedStringResource = "Ürünü aldım"

    @Parameter(title: "Ürün")
    var itemID: String

    init() {}

    init(itemID: String) {
        self.itemID = itemID
    }

    func perform() async throws -> some IntentResult {
        guard !itemID.isEmpty else { return .result() }
        try WidgetSharedStorage.appendPendingAction(
            WidgetPendingAction(kind: .checkShoppingItem, itemID: itemID, createdAt: Date())
        )
        if var snapshot = WidgetSharedStorage.loadSnapshot(),
           snapshot.shopping.contains(where: { $0.id == itemID }) {
            snapshot.shopping.removeAll { $0.id == itemID }
            snapshot.shoppingPendingCount = max(snapshot.shoppingPendingCount - 1, 0)
            try WidgetSharedStorage.save(snapshot)
        }
        return .result()
    }
}
