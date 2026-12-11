import Foundation
import Testing
@testable import NeYesemCore

// `AllergyGuard.allergens(inIngredientNamed:)` is memoized; the cached answer must always equal
// the uncached scan, and filtering after a prewarm must be cheap (onboarding allergy taps).

@Suite("Allergen scan cache")
struct AllergenCacheTests {
    @Test("Cached result equals the uncached scan for every catalog ingredient name")
    func cachedEqualsScan() throws {
        let recipes = try RecipeCatalog.loadBundled()
        AllergyGuard.prewarm(recipes)
        let names = Set(recipes.flatMap { $0.ingredients.flatMap(\.acceptedNames) })
        #expect(!names.isEmpty)
        for name in names {
            #expect(AllergyGuard.allergens(inIngredientNamed: name) == AllergyGuard.scanAllergens(inIngredientNamed: name))
        }
    }

    @Test("Repeated lookups of a free-from name stay correct")
    func freeFromNameStaysCorrect() {
        let first = AllergyGuard.allergens(inIngredientNamed: "glutensiz makarna")
        let second = AllergyGuard.allergens(inIngredientNamed: "glutensiz makarna")
        #expect(first == second)
        #expect(!first.contains(.gluten))
        #expect(AllergyGuard.allergens(inIngredientNamed: "süzme yoğurt").contains(.sut))
    }

    @Test("Cache starts over instead of growing past its limit")
    func cacheIsBounded() {
        let cache = AllergenScanCache()
        for index in 0...(AllergenScanCache.limit + 10) {
            cache.store([], for: "ad \(index)")
        }
        #expect(cache.count <= AllergenScanCache.limit)
        #expect(cache.value(for: "ad \(AllergenScanCache.limit + 10)") == [])
    }

    @Test("Concurrent lookups agree with the scan")
    func concurrentLookups() async throws {
        let recipes = try RecipeCatalog.loadBundled()
        let names = Array(Set(recipes.prefix(80).flatMap { $0.ingredients.map(\.name) }))
        await withTaskGroup(of: Bool.self) { group in
            for chunk in 0..<4 {
                group.addTask {
                    names.enumerated()
                        .filter { $0.offset % 4 == chunk }
                        .allSatisfy {
                            AllergyGuard.allergens(inIngredientNamed: $0.element)
                                == AllergyGuard.scanAllergens(inIngredientNamed: $0.element)
                        }
                }
            }
            for await agreed in group {
                #expect(agreed)
            }
        }
    }

    @Test("Toggling allergies on a prewarmed catalog is fast")
    func filteringAfterPrewarmIsFast() throws {
        let recipes = try RecipeCatalog.loadBundled()
        AllergyGuard.prewarm(recipes)
        let matches = RecipeMatcher().rank(recipes, inventory: [])
        let clock = ContinuousClock()
        let elapsed = clock.measure {
            for allergen in Allergen.allCases {
                let preferences = UserPreferences.empty.with(allergies: [allergen])
                _ = RecipeFilter().apply(matches, preferences: preferences)
            }
        }
        // 14 full-catalog filters; generous bound for slow CI machines.
        #expect(elapsed < .seconds(2))
    }
}
