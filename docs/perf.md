# Performance, size and offline notes

Scope: issues #94 (offline), #96 (app size) and #97 (main-thread performance with ~300 recipes).
Line numbers refer to the tree at the time of writing (December 2026).

## 1. Hot paths, ranked by impact

### P1: Recipe browser recomputes allergy filtering on every keystroke (high)

`App/Sources/Views/RecipeBrowserView.swift:144` uses `.task(id: searchText)`, which reads
`searchText` in `body`. So **every keystroke re-runs `body`**, and `body` (line 103) calls
`results(for:)`. That calls `RecipeFilter(...).apply(store.rankedMatches, ...)` (line 64), which runs
`AllergyGuard.isSafe` on all ~305 recipes again. `isSafe` tokenizes every ingredient name and
scans 14 allergens' keyword lists, so this is the most expensive per-keystroke work in the app. It
only happens for users with allergies; without allergies `isSafe` returns early. The 250 ms
debounce on `appliedSearch` does not help, because `body` already depends on `searchText`.

Fix (two parts, same results):

1. Start from `store.safeMatches`, which is already allergy-filtered and cached. That avoids
   running the allergy scan again:

```swift
// RecipeBrowserView.results(for:)
let base = RecipeFilter(
    searchText: trimmedSearch,
    excludeAllergens: false,               // store.safeMatches is already allergy-safe
    excludeDisliked: filters.excludeDisliked
).apply(store.safeMatches, preferences: store.preferences)
```

`store.safeMatches` is `RecipeFilter().apply(rankedMatches, ...)` with `excludeAllergens: true`
and `excludeDisliked: false` (`KitchenStore.swift:231`), so the output is identical.

2. Cache the results so that a keystroke doesn't recompute anything until the debounce fires:

```swift
@State private var found: [RecipeMatch] = []

// in body, replace `let found = results(for: filters)` with the @State, and add:
.onChange(of: appliedSearch, initial: true) { found = results(for: filters) }
.onChange(of: filters) { found = results(for: filters) }
.onChange(of: mode) { found = results(for: filters) }
.onChange(of: store.safeMatches) { found = results(for: filters) }
.onChange(of: store.preferences.favoriteRecipeIds) { found = results(for: filters) }
```

(`RecipeMatch` is `Hashable`, so `onChange(of: store.safeMatches)` compiles.)

Already done in Core (`RecipeEngine.swift:400`): `RecipeFilter.apply` now checks the text search
before the allergy scan. When a query is active, most recipes are rejected before
`AllergyGuard` runs. Equivalence is covered by `RecipeMatcherPerformanceTests.filterUnchanged`.

`searchSorted` (line 88) folds `match.recipe.title` inside the sort comparator, which is
O(n log n) folds. Precompute the keys instead:

```swift
let keyed = results.map { (match: $0, rank: rank($0)) }
return keyed.sorted { $0.rank == $1.rank ? mode.areInIncreasingOrder($0.match, $1.match) : $0.rank < $1.rank }
            .map(\.match)
```

### P2: `KitchenStore.rerank()` runs on changes that cannot affect matches (high)

`replaceState(with:)` (`KitchenStore.swift:70`) always calls `rerank()` (line 229), and so does
`applyRemote` (line 205). Every **shopping-list** toggle, every shopping listener event and
every saved-recipe-independent preference change therefore re-matches ~305 recipes against the
pantry and runs the allergy filter again. Recommended change, same results:

```swift
private func replaceState(with snapshot: KitchenSnapshot) {
    let needsMatching = snapshot.inventory != inventory || snapshot.savedRecipes != savedRecipes
    let needsFiltering = needsMatching || snapshot.preferences != preferences
    inventory = snapshot.inventory
    shopping = snapshot.shopping
    preferences = snapshot.preferences
    savedRecipes = snapshot.savedRecipes
    if needsMatching { rankedMatches = matcher.rank(allRecipes, inventory: inventory) }
    if needsFiltering { refilter() }
}

private func refilter() {
    safeMatches = RecipeFilter().apply(rankedMatches, preferences: preferences)
    cookableNow = safeMatches.filter { $0.tier == .canCookNow }
}
```

Keep `rerank()` (rank + refilter) for `load()` and the catalog path. In `applyRemote`, run
`rerank()` only for `.inventory` and `.savedRecipes`, and `refilter()` for `.preferences`.
`.shopping` needs neither.

### P3: Ranking cost per pantry change (medium, done in Core)

`RecipeMatcher.match` normalized every ingredient name twice per call. Before memoization,
`isOwned` ran twice per required ingredient (once in the owned filter, once in the missing
filter), and each call normalized all accepted names again and scanned the whole pantry with
`IngredientMatcher.isSatisfied`. With 305 recipes × ~9 ingredients × 80 pantry items, most of
that work repeated the same names ("soğan", "zeytinyağı", "tuz").

Implemented (`RecipeEngine.swift:66` and `:98`, `RecipeMatchLookup`): `rank` builds a single
per-call memo for the fixed pantry. Each distinct ingredient name is normalized once and checked
against the pantry once. Owned/missing come from one pass that keeps the recipe's ingredient
order, so results are identical. Tests are in
`Packages/NeYesemCore/Tests/NeYesemCoreTests/RecipeMatcherPerformanceTests.swift`:

- `rankingIsUnchanged`: compares against a copy of the old algorithm on the real catalog with
  pantries of 0, 1, 10, 40, 80 and 200 items.
- `varietiesUnchanged`: covers generic/specific varieties, staples, mixed case and single `match`.
- `rankingIsFast`: 305 recipes × 80 pantry items must take under 2 s. The bound is generous on
  purpose, for unoptimized debug builds on shared Linux CI.

Follow-up if needed: run `rank` off the main actor. `Recipe`/`InventoryItem` are `Sendable` and
`RecipeMatcher` is a `Sendable` struct, so `KitchenStore` could do
`let ranked = await Task.detached { matcher.rank(recipes, inventory: pantry) }.value`. It would need
a generation counter like `cloudGeneration` so that stale results are dropped. Do this only if
Instruments still shows hitches after P1 and P2.

### P4: Launch decodes the whole catalog on the main thread (medium)

`KitchenStore.init` → `load()` (`KitchenStore.swift:51`) decodes `recipes.json` (892 KB, 305
recipes) synchronously inside `AppServices.init`, then ranks immediately. Measure it with the
`App Launch` template first. If it is more than about 50 ms, minify the JSON at build time (see §2)
and move decoding into a `Task.detached`, publishing `recipes` when it is ready. The home screen
already handles an empty `cookableNow`.

### P5: Image decoding in lists (low to medium)

- Every illustration is 480×480 and is drawn at 36 to 120 pt
  (`IllustrationTile`, `Illustrations.swift:126`). A 60 pt thumbnail at 3× needs 180 px, so each row
  decodes about 7× more pixels than it shows. The asset catalog decodes lazily and caches, which
  makes scrolling acceptable, but memory grows with the number of distinct rows seen. Option:
  add a 240 px `ing-*`/`recipe-*` thumbnail variant later, generated by the illustration
  pipeline, not by hand.
- `Illustration.existing` (`Illustrations.swift:115`) checks existence with `UIImage(named:)`,
  which loads (and system-caches) the image only to test a name. It is memoized per name, so the
  cost is paid once per name. That is fine. A cheaper option would be a generated `Set<String>`
  of asset names, but this is not a priority.
- `RecipeArtwork` (`Components.swift:222`) calls `Illustration.recipe(recipe)`. For AI recipes
  without art, that walks the ingredients and calls `slug()`, which builds a dictionary on every
  call (`Illustrations.swift:107`). Make `map` a `static let`. This is cheap but runs per row on
  every render.

### Not a problem

- Search is debounced (250 ms) and `TextSearch.fold` is linear. The issue was P1, not search.
- `RecipeSearchFilter.accepts` runs before matching (`RecipeSearchFilter.swift:82`), which is good.
- `InventoryMerger.adding` drops `expiresAt`/`storage` on purpose. `ShelfLife.adding`
  (`ShelfLife.swift:278`) reapplies freshness, and all store paths use it.

## 2. App size (#96)

Measured with `python3 tools/asset_report.py --estimate`. The script is read-only and never
rewrites assets.

| group | files | size |
|---|---:|---:|
| recipe illustrations (`recipe-*`) | 171 | 4.5 MB |
| ingredient illustrations (`ing-*`) | 114 | 1.4 MB |
| JSON resources (recipes, guides, techniques, collections) | 7 | 0.97 MB |
| other (metadata, privacy manifest, plist) | 293 | ~0.08 MB |
| **total bundled resources** | 585 | **6.9 MB** |

Findings:

- **The JPEGs are not at quality 0.72.** The quantization tables match roughly quality 84.
  All 285 are 480×480 baseline JPEGs.
- Re-encoding estimates (in memory, Pillow, progressive and optimized), over 5.9 MB of illustrations:

| candidate | result | saving |
|---|---:|---:|
| quality 68, 480 px | 4.3 MB | 1.6 MB (27 %) |
| 400 px, quality 72 | 3.4 MB | 2.5 MB (42 %) |
| 400 px, quality 68 | 3.2 MB | 2.7 MB (46 %) |

- `recipes.json` is 892 KB pretty-printed and 603 KB minified. The IPA is zip-compressed, so
  the download difference is small (gzip: 125 KB vs 114 KB). Installed size shrinks by about
  290 KB, and launch decoding gets a little faster.

Recommendations, in order:

1. **400 px, quality 0.72** for both illustration sets, done **in the illustration generation
   pipeline from the original renders** once the current batch is finished. Do not re-encode the
   existing JPEGs, because that adds a second round of compression loss. The largest display is
   the detail hero at about 390 pt wide with `scaledToFill`. On 3× devices that already upsamples
   from 480 px, so 400 px is a small visible step only on the hero, and the artwork is a soft
   illustrated style. Check 3 or 4 hero screenshots side by side before you commit to it.
   Expected saving: about 2.5 MB.
2. If the hero must stay crisp, keep 480 px and only lower quality to 0.72. That saves about
   1.2 to 1.6 MB with no visible loss in thumbnails.
3. Minify JSON resources in a build step, or keep pretty files in the repo and ship minified
   ones. This saves about 290 KB installed.
4. Track size in CI by running `tools/asset_report.py --json ci-out/assets.json` and alerting when
   the total grows by more than 10 % per PR.

## 3. Offline behaviour (#94)

| feature | offline today | verdict |
|---|---|---|
| Pantry, shopping list, recipes, cook log | fully local; edits saved on device | good |
| Firestore sync | Writes are queued by the Firestore SDK and the UI updates right away. `connectCloud` fetches with `source: .server`, so it fails offline, `syncStatus = .failed` and the user sees an alert. Retry happens only on `scenePhase == .active`. | Retry when the network returns (wiring below). The alert on an offline launch is noisy. |
| AI (scan, chef, chat, receipt, import, meal plan, dish analysis) | URLError → `AIServiceError.unavailable` → generic "AI'a ulaşamıyoruz" plus a diagnostic code. Quota is **not** consumed (`gate.recordUse` runs only after success). | Show a friendly offline note. |
| Open Food Facts barcode lookup | 8 s timeout → `BarcodeLookupError.unreachable`. Remembered barcodes still work. | Fine. Optionally skip the request when offline and use `OfflineCopy.barcode`. |
| Recipe import page fetch | Ephemeral session with short timeouts → `FetchError` | Use `OfflineCopy.recipeImport` when offline. |

### Sync risks found while testing (no Core change needed)

- `KitchenStore.commit` calls `markSynced()` right after `cloud.push(...)` even when offline,
  because `push` only queues. If the app is killed offline and the next `connectCloud` runs before
  the SDK flushes its queued writes, records added offline look "synced before lastSync" and the
  merge drops them locally. The Firestore SDK still delivers its queued writes, and the listener
  brings the records back, so data is not lost, but they can briefly disappear. Fix in
  `KitchenStore`: call `markSynced()` only from listener updates that carry server data
  (`!snapshot.metadata.hasPendingWrites`), not after `push`.
- Local persistence uses `.iso8601` dates, which truncate to whole seconds, while Firestore keeps
  microseconds. That is harmless: the cloud copy of the same edit wins the tie, and nothing is
  re-uploaded (see the `truncatedLocalCopyCausesNoUpload` test). Deletion detection near a
  1-second boundary can misjudge a record edited in the same second as the last sync.
- Conflict resolution is last-writer-wins by **device clock**. A device whose clock is wrong wins
  or loses conflicts accordingly. This is documented in `SyncExtraTests` ("clock skew"). Using
  server timestamps would need a schema change.

### Wiring (coordinator)

**`App/Sources/NeYesemApp.swift`, `AppServices`:**

```swift
let network: NetworkMonitor          // new stored property

// in init(), anywhere after `settings = AppSettings()`:
network = NetworkMonitor()
network.start()
```

**`NeYesemApp.body`**, next to the other `.environment(...)` lines:

```swift
.environment(services.network)
```

**`RootView`** (same file): show the banner and retry sync when the connection returns:

```swift
@Environment(NetworkMonitor.self) private var network

// on the TabView, after .widgetSnapshotSync():
.offlineBanner()
.onChange(of: network.reconnectCount) { retryCloudIfNeeded() }
```

`retryCloudIfNeeded()` already exists and only acts when `syncStatus == .failed` and the user is
signed in.

Optional: hide the "Bulut senkronu başlatılamadı" alert while offline. In `KitchenStore.connectCloud`'s
catch block (or in RootView), set `userMessage` only when the failure was not a network error.
The banner already tells the user what is going on.

**AI screens.** Use `@Environment(NetworkMonitor.self) private var network` and pass `network.isOnline`.

`ChefView.errorCard` (`ChefView.swift:342`), `ChefChatView` (`:104`), and
`DishAnalysisView.errorMessage` (`:345`):

```swift
private func errorCard(_ error: AIServiceError) -> some View {
    Group {
        if error.isLikelyOffline(isOnline: network.isOnline) {
            OfflineNoticeCard(onRetry: lastRequest.map { request in { startGeneration(request) } })
        } else {
            existingErrorCard(error)   // the current VStack, unchanged
        }
    }
}
```

Screens that only show text (`ScanFlowView.swift:200`, `MealPlannerView`, `RecipeImportView`)
can swap the message:

```swift
noticeCard(error.offlineAwareMessage(isOnline: network.isOnline), symbol: network.isOnline ? "exclamationmark.circle" : "wifi.slash")
```

Hide the `Kod: …` diagnostic line when `!network.isOnline`, because it is noise offline.
Optionally disable AI start buttons offline and show `OfflineCopy.aiDisabledHint` under them.
Never block sending based on the monitor alone (it can be wrong); a soft hint is enough.

UI tests can launch with `-uiTesting -simulateOffline` to see the banner
(`accessibilityIdentifier("offline_banner")`).
