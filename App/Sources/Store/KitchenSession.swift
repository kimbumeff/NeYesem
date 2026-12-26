import Foundation
import Observation

@MainActor
@Observable
final class KitchenSession {
    private(set) var uid: String?
    private(set) var store: KitchenStore
    private(set) var library: RecipeLibrary
    private(set) var plans: MealPlanStore
    private(set) var ready: Bool

    private static func open(_ uid: String?) -> (KitchenStore, RecipeLibrary, MealPlanStore, Bool) {
        guard let uid, !uid.isEmpty else {
            let store = KitchenStore.makeDefault()
            return (store, RecipeLibrary.makeDefault(store: store), MealPlanStore.makeDefault(), true)
        }

        let scope = KitchenScope(uid: uid)
        do {
            try scope.prepare()
            guard let defaults = UserDefaults(suiteName: scope.suite) else { throw CocoaError(.fileReadUnknown) }
            let store = KitchenStore(persistence: FileKitchenPersistence(
                fileURL: scope.directory.appendingPathComponent("kitchen.json")), defaults: defaults)
            let library = RecipeLibrary(store: store, persistence: FileRecipeLibraryPersistence(
                fileURL: scope.directory.appendingPathComponent("recipe-library.json")),
                photos: RecipePhotoStore(directory: scope.directory.appendingPathComponent("RecipePhotos", isDirectory: true)))
            let plans = MealPlanStore(persistence: FileMealPlanPersistence(
                fileURL: scope.directory.appendingPathComponent("meal-plan.json")))
            return (store, library, plans, true)
        } catch {
            // An unavailable protected folder must never fall back to guest files.
            let store = KitchenStore(persistence: InMemoryKitchenPersistence(),
                                     defaults: UserDefaults(suiteName: scope.suite) ?? UserDefaults())
            let library = RecipeLibrary(store: store, persistence: InMemoryRecipeLibraryPersistence(),
                                        photos: RecipePhotoStore(directory: scope.directory.appendingPathComponent("RecipePhotos")))
            return (store, library, MealPlanStore(persistence: InMemoryMealPlanPersistence()), false)
        }
    }

    init(uid: String?) {
        self.uid = uid
        let (store, library, plans, ready) = Self.open(uid)
        self.store = store
        self.library = library
        self.plans = plans
        self.ready = ready
    }

    func select(_ next: String?) {
        guard next != uid || !ready else { return }
        store.disconnectCloud(clearingLocalData: false)
        let (newStore, newLibrary, newPlans, available) = Self.open(next)
        uid = next
        store = newStore
        library = newLibrary
        plans = newPlans
        ready = available
    }
}
