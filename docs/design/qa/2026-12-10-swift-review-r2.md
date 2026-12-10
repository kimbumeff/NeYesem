# Swift review r2 (680e462..HEAD)

Scope: App, Packages, Widgets, WatchApp, AppUITests. Static read only, no build or test run.
P1 must fix, P2 should fix, P3 nice to have.

## P1

### P1-1 StepSpeaker: didCancel of the OLD utterance restarts the mic during the NEW one
- `Features/Cooking/StepSpeaker.swift:26,46-48`, `Views/CookingModeView.swift:99-102,246-252`
- Scenario: read-aloud and voice commands on, user taps İleri. `readCurrentStep()` sets
  `isReading = true`, `speak()` calls `stopSpeaking(.immediate)`, which delivers `didCancel` for the old
  utterance. Its `Task { @MainActor }` hop runs after the new utterance started, so `onFinish` sets
  `isReading = false` and calls `transcriber.start()`. `begin` sets the session to `.record`, which
  mutes the TTS mid-sentence, and the open `isReading` guard lets the mic hear the app.
- Fix: keep `current: AVSpeechUtterance?`; call `onFinish` only when `utterance === current`, then
  clear it. `stop()` sets `current = nil` first (silent).

## P2

### P2-1 Retain cycle: `speaker.onFinish` captures the view value
- `CookingModeView.swift:99-102`
- The closure captures `self`, so the `@State` boxes. The speaker lives in that storage, so
  storage -> speaker -> onFinish -> storage. Every cooking session leaks a synthesizer, a
  `SpeechTranscriber` (AVAudioEngine, recognition task) and `CookingTimers`.
- Fix: `speaker.onFinish = nil` in `.onDisappear`, or capture `[weak transcriber]` and a state
  holder class instead of the view.

### P2-2 Mic toggle: permission Task not cancelled or re-checked
- `CookingModeView.swift:193-198`
- Turn mic on, permission alert shows, turn it off or close the screen. `prepare()` returns and
  `transcriber.start()` runs with `listensForCommands == false`: the mic records while the toggle
  shows off, and after dismissal.
- Fix: after the await use `guard listensForCommands, !isReading else { return }`; keep the Task in
  state and cancel it on toggle-off and in `onDisappear`.

### P2-3 Restart loop with no backoff
- `CookingModeView.swift:113-120`, `Features/PantryInput/SpeechTranscriber.swift:155-170`
- A recognizer that fails at once (`failed == true`: no speech, busy, offline model) goes
  `finish()` -> `.idle` -> `start()` immediately, each cycle running `tearDown()` and
  `setActive(false, .notifyOthersOnDeactivation)`. Tight CPU/battery loop, music ducks up and
  down every cycle.
- Fix: restart after a cancellable `Task.sleep` (~0.5 s) and give up (`listensForCommands = false`)
  after N failures within a few seconds.

### P2-4 Inventory multi-select: row buttons swallow taps, non-item rows get circles
- `Views/InventoryView.swift:231-257` (`List(selection:)`), `:672-680` (`editButton`)
- Rows are `Button(onEdit)` plus inline -/+ buttons. In `.active` edit mode the inner Button still
  fires, so tapping a row opens the editor sheet instead of selecting. Summary, `cookSuggestionRow`
  and `noResultsRow` have no selection id but still show a selection circle.
- Fix: pass `isSelecting` to `PantryRow` and disable its buttons (`allowsHitTesting(false)`) so the
  List handles the tap; hide the non-item rows while editing. Verify on a device.

### P2-5 Selection drifts from what is on screen
- `InventoryView.swift:228-300`
- Search hides rows but their ids stay in `selection`; the bar says "N ürünü çıkar" and removes
  items the user cannot see. Items removed elsewhere (sync) leave dead ids. Switching to Raf
  (`showsShelves`) keeps `editMode == .active` and the selection, so the list returns still editing.
- Fix: count and act on `selection.intersection(visibleIds)`;
  `onChange(of: showsShelves)` and `onChange(of: query)` call `finishBulk()`.

### P2-6 SimilarRecipesRail does catalog-wide work in `body`
- `Features/Discovery/SimilarRecipesRail.swift:17-22`, `Packages/.../DishAnalysis.swift:229-256`
- `similar` runs on every body pass (the rail reads `KitchenStore`, so every pantry change and every
  re-init from `RecipeDetailView`). It maps all `safeMatches` (~487 recipes), runs
  `normalizeIngredient` (strip, brand, alias, allocations) on every ingredient of every recipe, then
  sorts. Frame drops on the detail page after any store change.
- Fix: `.task(id: recipe.id)` into `@State similar`, work off the main actor; cache
  `keyIngredients` per recipe id once. Do not depend on `safeMatches` ordering.

### P2-7 Bulk freeze commits once per item
- `InventoryView.swift:274-280` (`items.forEach { store.freeze($0) }`), `Store/KitchenStore.swift` `freeze`
- Each call runs `commit`: persist, cloud push, `rerank()`. 30 items = 30 reranks and pushes on the
  main actor.
- Fix: `store.freeze(_ items: [InventoryItem])` that maps once and commits once.

### P2-8 UI tests: `app.buttons["1 Malzeme Al"]` can match two elements
- `Views/RecipeBrowserView.swift:12,442`; `AppUITests/CoreLoopUITests.swift`, `DiscoveryUITests.swift`
- The empty state has a primary action "1 Malzeme Al" next to the segment with the same title. When
  the empty state shows, the query has two matches and XCTest fails ("multiple matching elements").
  The old `segmentedControls.buttons[...]` was scoped; the move to `app.buttons[...]` dropped that.
- Fix: scope to the container: `app.otherElements["discovery_mode"].buttons["..."]` (ChoiceSegments is
  `.contain` with an identifier). Same for `library_tabs`.

### P2-9 `nyTapWhenHittable` falls back to a blind coordinate tap
- `AppUITests/Support/UITestHelpers.swift:81-84`
- An element that exists but is not hittable (under a sheet or keyboard, off screen in a lazy list)
  is tapped at its centre anyway. The tap lands on something else or does nothing, and the test
  fails later with a misleading error. Now used on ~40 call sites.
- Fix: XCTFail when not hittable, or scroll first (as `OnboardingUITests.scrollUntilHittable`).

## P3
- P3-1 `Design/ChoiceSegments.swift:11`: `Option.id = title`; duplicate titles give duplicate ForEach
  ids. The pill is fine (only the selected segment owns `id "pill"`). Use the offset.
- P3-2 `ChoiceSegments.swift:77`: `.sensoryFeedback` on every segment fires twice per change (old off,
  new on). Put one on the container with `trigger: selection`.
- P3-4 `CookingModeView.swift:30,33`: `@State ... = StepSpeaker()` / `SpeechTranscriber()` build an
  `AVSpeechSynthesizer`, `SFSpeechRecognizer` and `AVAudioEngine` on every view re-init, then discard
  them. Create them lazily on first use.
- P3-5 `CookingModeView.swift:96-104`: `.onAppear` logs `cookingStarted` and re-reads the step on
  every appear. Guard with `@State didStart`.
- P3-6 `CookingModeView.swift:191-215`: toggle state is conveyed only by swapping labels. Use one
  label plus `.accessibilityValue`/`isSelected`. Four trailing items crowd the bar at AX sizes; move
  the two toggles into a `Menu`.
- P3-7 `Views/AddItemSheet.swift` (edit mode): a stored date opens as "Tahmini" but save passes it as
  an explicit `expiresAt`, so it stops re-estimating on later storage changes. Open stored dates as
  `.custom`.
- P3-8 `KitchenStore.freeze`: on a `noExpiry` item `expiryAfterFreezing` estimates from the name and
  clears "Tarih yok"; "Açtım" is also offered on frozen items. Hide both in those states.
- P3-9 `Views/ShoppingView.swift:54,215`: `store.frequentPurchases` (set + sort) is evaluated twice per
  body; `id: \.displayName` can collide. Add `normalizedName` to `Purchase` and use it.
- P3-10 `Design/FreshnessRing.swift:38-41`: `daysLeft == nil` draws a full olive ring, same as "fresh".
  Use a thin neutral ring for unknown / "Tarih yok".
- P3-11 `Widgets/Sources/WidgetSupport.swift:40-50`: `.system(size:)` replaced `custom(relativeTo:)`,
  so widget text no longer scales with Dynamic Type; the `relativeTo` argument is now unused.
- P3-12 `NeYesemApp.swift:36-39`: `.signup` fires on every sign-in with `oldUID == nil` (returning
  users too); `lastSignInMethod` is never cleared. Only `email_new` is a signup.

## Checked, no issue
- StepSpeaker delegate isolation, tombstone Codable/merge rules and CookingModeView sheet placement look correct.

## Status after the fix round (2026-12-10)
- Fixed: P1-1 (current-utterance check), P2-1 (`onFinish` cleared on disappear), P2-2 (task kept,
  cancelled, `listensForCommands` re-checked), P2-3 (0.5 s pause, gives up after 6 restarts in 10 s
  with a message), P2-4 (rows step aside while selecting; summary/suggestion rows hidden), P2-5
  (bar acts on the visible selection; switching to Raf ends selection), P2-6 (`.task(id:)`, detached),
  P2-7 (`KitchenStore.freeze(_ items:)`, one commit), P2-8 (scoped to `discovery_mode`), P3-2, P3-5,
  P3-8, P3-10, P3-12.
- Not changed: P2-9 (`nyTapWhenHittable` coordinate fallback is what keeps taps on elements XCTest
  wrongly reports as not hittable working; failures still surface at the next assertion), P3-1
  (titles are unique per control by construction), P3-4, P3-6, P3-7, P3-9, P3-11 (widget families
  have fixed sizes; system-size text keeps them from clipping).
