# Ne Yesem? — Architecture (v1.0 build-out)

Read this before touching code. Product rules: `docs/PRODUCT_BRIEF.md`, `docs/TECHNICAL_SPEC.md`, `docs/AI_SPEC.md`.

## Constraints that shape everything

- **No local Swift toolchain.** Code is compiled only in GitHub Actions (Linux `swift:6.0` for
  `Packages/NeYesemCore`; `macos-26` / Xcode 26 for the app). macOS minutes are scarce:
  write code that compiles the first time. Verify every third-party API against its source
  (Firebase: `https://raw.githubusercontent.com/firebase/firebase-ios-sdk/13.2.0/...`, or Context7).
- **Free tier.** Firebase Spark plan: no Cloud Functions. AI = **Firebase AI Logic with the Gemini
  Developer API** (`import FirebaseAILogic`, `FirebaseAI.firebaseAI(backend: .googleAI())`).
  The API key never ships in the app; App Check + Firebase per-user rate limits protect it.
- **Model names are not hard-coded in UI.** Read from Remote Config with a code default
  (the old project died because its model was retired).
- Deployment target iOS 17. App target: `SWIFT_VERSION 5.0`. Core package: Swift 6 language mode.
- UI language: Turkish, casual "sen". Visual language: `App/Sources/Design/Theme.swift`
  (`Color.paper/card/ink/inkSoft/rule/tomato/olive`, `Font.display(_:)`, `.eyebrow`,
  `PrimaryButtonStyle`, `SecondaryButtonStyle`, `PressableCardStyle`, `.paperBackground()`,
  `.cardSurface()`, `SectionHeading`, `EmptyStateView`, `RecipeRow`, `RecipeThumbnail`).
  No sparkles icons, no gradients, no generic "AI" look.
- Immutability: core functions return new values; the store replaces state via `commit`.
- Errors: never show raw errors; log with `os.Logger`, show Turkish text. No `print`.

## Layers

```
Packages/NeYesemCore   pure logic, Linux-tested (Swift Testing)
  Models.swift          InventoryItem, ShoppingItem, Recipe, UserPreferences (+favoriteRecipeIds) …
  Sync.swift            KitchenSnapshot (+savedRecipes), SyncDiff, KitchenChanges, SnapshotMerger
  AIModels.swift        AIFeature, ScannedItem, ChefRequest, SavedRecipe        (shared contract)
  RecipeEngine.swift    RecipeMatcher, AllergyGuard, RecipeFilter, InventoryMerger, ShoppingListBuilder
App/Sources
  Store/KitchenStore    single source of truth (@MainActor @Observable), all edits via commit()
  Cloud/                Firebase-only code: AccountService, FirestoreKitchenSync(uid:owner:), KitchenOwner
  AI/AIService.swift    AIService protocol, AIUsageGate protocol, AIClient, AIServiceError (shared contract)
  Design/Theme.swift    design system
  Views/                existing screens
  Features/<Feature>/   new feature UI (one folder per feature)
```

## Shared contracts (do not change without the integrator)

- `AIClient` (environment object): `scan(images:)`, `chefRecipe(for:)`, `remainingUses(_:)`,
  `isAvailable`. Throws `AIServiceError` (has `.message`). On `.quotaExceeded` show `PaywallView`.
- `KitchenStore` hooks: `addScannedItems(_:)`, `saveAIRecipe(_:)`, `removeSavedRecipe(_:)`,
  `isSaved(_:)`, `toggleFavorite(_:)`, `isFavorite(_:)`, `favoriteMatches`, `inventory`,
  `preferences`, `allRecipes`, `rankedMatches`.
- Environment objects available to all views after integration: `KitchenStore`, `AccountService`,
  `AIClient`, `SubscriptionStore`, `HouseholdService`, `ReminderScheduler`.
- UI test mode: launch argument `-uiTesting` → in-memory store with a seeded pantry,
  `MockAIService`, no Firebase, notifications not requested.
  - Mock scan returns exactly: "Süt" 1 L (sut_urunleri), "Yumurta" 10 adet (kahvaltilik),
    "Domates" no quantity (sebze_meyve, confidence 0.55).
  - Mock chef returns a recipe titled **"Fırında Sebzeli Omlet"** (kahvalti, 25 dk, 2 kişilik,
    isAiGenerated = true, ingredients yumurta/domates/sivri biber/tuz, 3 steps, no allergens
    except yumurta).
  - Free allowance in UI tests: same as production free tier.

## Integration points owned by the integrator (feature agents: do NOT edit)

`NeYesemApp.swift`, `RootView`, `KitchenStore.swift`, `ProfileView.swift`, `AddItemSheet.swift`,
`HomeView.swift`, `RecipeBrowserView.swift`, `RecipeDetailView.swift`, `project.yml`,
`.github/workflows/ci.yml`, `AppUITests/CoreLoopUITests.swift`, `Theme.swift`, `Components.swift`,
`AIService.swift`, `AIModels.swift`, `Sync.swift`, `Models.swift`.
Each feature agent reports the exact integration it needs (entry points, environment objects,
Info.plist keys, SPM products) in its final message.
