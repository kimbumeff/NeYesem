import Foundation
import NeYesemCore

/// Turns `neyesem://…` URLs from widgets and the cooking Live Activity into app destinations.
/// Stateless: the root view decides what to show (tab switch, recipe sheet).
@MainActor
enum DeepLinkRouter {
    /// nil for anything that is not one of our links (never trust an incoming URL further).
    static func link(from url: URL) -> NeYesemDeepLink? {
        NeYesemDeepLink(url: url)
    }

    /// The recipe a `.recipe` link points at, from the catalog or the user's saved recipes.
    static func recipe(for link: NeYesemDeepLink, in store: KitchenStore) -> Recipe? {
        guard case let .recipe(id) = link else { return nil }
        let decoded = id.removingPercentEncoding ?? id
        return store.allRecipes.first { $0.id == decoded }
    }
}
