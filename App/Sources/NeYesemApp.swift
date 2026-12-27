import NeYesemCore
import SwiftUI

@main
struct NeYesemApp: App {
    @State private var services = AppServices()

    init() {
        Theme.applyAppearance()
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if services.kitchen.uid != services.account.signedInUID {
                    ProgressView()
                } else if services.kitchen.ready {
                    RootView()
                } else {
                    VStack {
                        Text("Kayıtlı verilerin okunamadı. Verilerini korumak için bu dosyaya kayıt durduruldu.")
                        Button("Tekrar dene") {
                            services.changeKitchen(to: services.account.signedInUID)
                        }
                        Button("Çıkış yap") { services.account.signOut() }
                    }
                    .padding()
                }
            }
                // A language switch rebuilds every screen so all text is read again.
                .id(services.language.language)
                .id(services.account.signedInUID)
                .onboardingGate()
                .whatsNewOnUpdate()
                .launchAnimation()
                .environment(services.store)
                .environment(services.account)
                .environment(services.ai)
                .environment(services.usage)
                .environment(services.subscriptions)
                .environment(services.reminders)
                .environment(services.household)
                .environment(services.settings)
                .environment(services.analytics)
                .environment(services.flags)
                .environment(services.library)
                .environment(services.mealPlans)
                .environment(services.watchSync)
                .environment(services.network)
                .environment(services.language)
                .environment(\.locale, AppLocale.locale)
                .tint(Color.cobalt)
                .task {
                    let analytics = services.analytics
                    services.account.onNewAccount = { method in analytics.log(.signup(method: method)) }
                    services.account.start()
                }
                .task { await services.subscriptions.start() }
                .onChange(of: services.account.signedInUID) { oldUID, newUID in
                    if oldUID != nil && oldUID != newUID { services.ai.sharingAllowed = false }
                    services.usage.selectAccount(newUID)
                    CloudSession.userChanged(from: oldUID, to: newUID, services: services)
                }
                .onChange(of: services.settings.analyticsEnabled) { _, enabled in
                    services.applyAnalyticsConsent(enabled)
                }
        }
    }
}

/// Builds every long-lived service once, in the right order (Firebase before anything that uses it).
@MainActor
final class AppServices {
    let language: LanguageSettings
    let kitchen: KitchenSession
    var store: KitchenStore { kitchen.store }
    let account: AccountService
    let subscriptions: SubscriptionStore
    let usage: UsageTracker
    let ai: AIClient
    let reminders: ReminderScheduler
    let household: HouseholdService
    let settings: AppSettings
    let analytics: AppAnalytics
    let flags: RemoteFlags
    var library: RecipeLibrary { kitchen.library }
    var mealPlans: MealPlanStore { kitchen.plans }
    let watchSync: WatchSyncService
    let network: NetworkMonitor

    init() {
        // First: the app language (interface strings and bundled content read it).
        language = LanguageSettings()
        // Decode the recipe catalog while Firebase and the other services start.
        CatalogPrefetch.shared.start()
        let isUITesting = ProcessInfo.processInfo.arguments.contains("-uiTesting")
        let firebaseReady = AccountService.configureFirebaseIfPossible()
        // Observability right after Firebase: never in UI tests (firebaseReady is false there),
        // and only with the user's consent.
        settings = AppSettings()
        if firebaseReady {
            CrashReporter.shared.activate(collectionEnabled: settings.analyticsEnabled)
        }
        analytics = AppAnalytics(isLive: firebaseReady, isEnabled: settings.analyticsEnabled)
        flags = RemoteFlags(useRemoteConfig: firebaseReady)
        flags.start()
        account = AccountService(isAvailable: firebaseReady)
        kitchen = KitchenSession(uid: account.signedInUID)
        watchSync = WatchSyncService()
        network = NetworkMonitor()
        network.start()
        #if DEBUG && targetEnvironment(simulator)
        let testStore = ProcessInfo.processInfo.arguments.contains("-localStoreKitTest")
        subscriptions = SubscriptionStore(isEnabled: !isUITesting || testStore)
        #else
        subscriptions = SubscriptionStore(isEnabled: !isUITesting)
        #endif
        usage = isUITesting
            ? UsageTracker.makeForUITesting(subscriptions: subscriptions)
            : UsageTracker(subscriptions: subscriptions, limits: { [flags] in flags.usageLimits }, usesCloud: false)
        reminders = ReminderScheduler.makeDefault()
        household = HouseholdService(isAvailable: firebaseReady)

        let service: any AIService
        if isUITesting {
            service = MockAIService()
        } else if firebaseReady {
            service = KitchenAssistant()
        } else {
            service = UnavailableAIService()
        }
        let accountService = self.account
        let remoteFlags = flags
        ai = AIClient(
            service: service,
            gate: usage,
            currentUID: { isUITesting ? "mock-ui" : accountService.signedInUID },
            dailyCap: { isUITesting ? 0 : remoteFlags.aiDailyCap },
            defaults: isUITesting ? UserDefaults(suiteName: "NeYesem.MockAI")! : .standard
        )
        usage.selectAccount(account.signedInUID)
        if kitchen.ready {
            watchSync.start(store: store)
            if let uid = account.signedInUID { household.start(uid: uid) }
        }
        if isUITesting { ai.sharingAllowed = !ProcessInfo.processInfo.arguments.contains("-testAIConsent") }
    }

    /// Applies the analytics/crash-report toggle from `AppSettings` without waiting for a relaunch.
    func changeKitchen(to uid: String?) {
        household.stop()
        kitchen.select(uid)
        watchSync.replaceStore(store)
        WidgetSnapshotWriter.shared.update(from: store)
        guard kitchen.ready else { return }
        watchSync.start(store: store)
        if let uid { household.start(uid: uid) }
    }

    func applyAnalyticsConsent(_ enabled: Bool) {
        analytics.setCollectionEnabled(enabled)
        CrashReporter.shared.setCollectionEnabled(enabled)
    }
}

/// Decides which cloud kitchen the store follows. Sign-in only starts the household lookup;
/// the store connects once `HouseholdService.kitchenOwner` is known (personal or shared kitchen).
@MainActor
enum CloudSession {
    static func userChanged(from oldUID: String?, to newUID: String?, services: AppServices) {
        guard oldUID != newUID else { return }
        services.changeKitchen(to: newUID)
    }

    /// Attaches the store to `owner`'s kitchen, first dropping the device copy if it belongs elsewhere.
    static func connect(
        to owner: KitchenOwner,
        uid: String,
        store: KitchenStore,
        household: HouseholdService
    ) async {
        guard household.prepareLocalKitchen(for: owner, uid: uid, discard: store.discardLocalKitchen) else { return }
        await store.connectCloud(FirestoreKitchenSync(uid: uid, owner: owner), key: key(for: owner))
    }

    /// Retry after a failure, using the kitchen the household lookup resolved.
    static func reconnect(store: KitchenStore, account: AccountService, household: HouseholdService) async {
        guard let uid = account.signedInUID, uid != account.deletingUID, household.uid == uid else { return }
        guard let owner = household.kitchenOwner else {
            household.retry()
            return
        }
        // A failed deletion can leave us in the personal kitchen after leaving a household.
        // Apply the same ownership check as an ordinary kitchen transition.
        await connect(to: owner, uid: uid, store: store, household: household)
    }

    private static func key(for owner: KitchenOwner) -> String {
        switch owner {
        case let .user(uid): return "user:\(uid)"
        case let .household(id): return "household:\(id)"
        }
    }
}

enum AppTab: Hashable {
    case home, recipes, add, inventory, shopping
}

struct RootView: View {
    @Environment(KitchenStore.self) private var store
    @Environment(AccountService.self) private var account
    @Environment(AppAnalytics.self) private var analytics
    @Environment(ReminderScheduler.self) private var reminders
    @Environment(HouseholdService.self) private var household
    @Environment(\.scenePhase) private var scenePhase
    @Environment(NetworkMonitor.self) private var network
    @Environment(SubscriptionStore.self) private var subscriptions
    @State private var selection: AppTab = .home
    @State private var recipeMode: DiscoveryMode = .canCookNow
    @State private var isAddSheetPresented = false
    @State private var deepLinkedRecipe: Recipe?

    /// The middle "+" tab opens a sheet instead of switching tabs. Tab glyphs are the outline
    /// symbols (SYSTEM.md §5.2); the system tab bar fills the selected one, tint `cobalt`.
    private var tabSelection: Binding<AppTab> {
        Binding(
            get: { selection },
            set: { newValue in
                if newValue == .add {
                    isAddSheetPresented = true
                } else {
                    selection = newValue
                }
            }
        )
    }

    var body: some View {
        TabView(selection: tabSelection) {
            HomeView(onAddTapped: { isAddSheetPresented = true }, onShowRecipes: {
                // With nothing ready, "one ingredient away" is the useful view.
                recipeMode = store.cookableNow.isEmpty ? .oneMissing : .canCookNow
                selection = .recipes
            }, onShowPantry: { selection = .inventory })
                .tabItem { Label("Ana Sayfa", systemImage: "house") }
                .tag(AppTab.home)

            RecipeBrowserView(mode: $recipeMode)
                .tabItem { Label("Tarifler", systemImage: "book") }
                .tag(AppTab.recipes)

            // Never meant to show, but the iOS 26 tab bar briefly selects it before the binding
            // bounces back: paint it paper so that moment is not a black flash under the sheet.
            Color.paper
                .ignoresSafeArea()
                .tabItem { Label("Ekle", systemImage: "plus.circle") }
                .tag(AppTab.add)

            InventoryView(onAddTapped: { isAddSheetPresented = true })
                .tabItem { Label("Dolabım", systemImage: "refrigerator") }
                .tag(AppTab.inventory)

            ShoppingView()
                .tabItem { Label("Alışveriş", systemImage: "cart") }
                .tag(AppTab.shopping)
        }
        .sheet(isPresented: $isAddSheetPresented) {
            AddItemSheet()
        }
        .widgetSnapshotSync()
        .offlineBanner()
        .onChange(of: network.reconnectCount) { retryCloudIfNeeded() }
        .firstPantryFillCelebration(itemCount: store.inventory.count)
        .onOpenURL { url in
            if AccountService.handleOpenURL(url) { return }
            guard let link = DeepLinkRouter.link(from: url) else { return }
            analytics.log(.widgetOpened)
            switch link {
            case .recipe: deepLinkedRecipe = DeepLinkRouter.recipe(for: link, in: store)
            case .shopping: selection = .shopping
            case .pantry: selection = .inventory
            case .cooking: break
            }
        }
        .sheet(item: $deepLinkedRecipe) { recipe in
            NavigationStack { RecipeDetailView(recipe: recipe, source: "widget") }
        }
        .alert(
            "Bir sorun oluştu",
            isPresented: Binding(get: { store.userMessage != nil }, set: { if !$0 { store.userMessage = nil } }),
            actions: { Button("Tamam", role: .cancel) {} },
            message: { Text(store.userMessage ?? "") }
        )
        .task { refreshReminders() }
        // Cooking mode is never open at launch: a timer Live Activity still on the Lock Screen
        // is a leftover from a crash or force quit.
        .task { CookingLiveActivityController.shared.endAll() }
        .onChange(of: household.kitchenOwner, initial: true) { _, owner in
            // nil = not resolved yet (or signed out): never guess which kitchen to merge into.
            guard let owner, let uid = account.signedInUID, uid != account.deletingUID else { return }
            Task { @MainActor in
                guard account.signedInUID == uid, account.deletingUID != uid,
                      household.uid == uid, household.kitchenOwner == owner else { return }
                await CloudSession.connect(to: owner, uid: uid, store: store, household: household)
            }
        }
        .onChange(of: store.inventory) { refreshReminders() }
        .onChange(of: store.shopping) { refreshReminders() }
        .onChange(of: store.preferences) { refreshReminders() }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                refreshReminders()
                Task { await reminders.appBecameActive() }
                retryCloudIfNeeded()
                // A subscription can lapse while the app stays in memory.
                Task { await subscriptions.refreshEntitlements() }
                ReviewPromptCoordinator.shared.recordSession()
                Task { await EngagementNotifications.shared.appBecameActive() }
            case .background:
                let title = store.cookableNow.first?.recipe.displayTitle
                let dinnerOn = reminders.settings.dinnerEnabled
                Task {
                    await EngagementNotifications.shared.appEnteredBackground(
                        cookableRecipeTitle: title,
                        dinnerReminderEnabled: dinnerOn
                    )
                }
            default:
                break
            }
        }
    }

    private func refreshReminders() {
        reminders.refresh(inventory: store.inventory, shopping: store.shopping, cookableNow: store.cookableNow)
    }

    /// An offline launch leaves sync failed; try again whenever the user comes back to the app.
    private func retryCloudIfNeeded() {
        guard store.syncStatus == .failed, account.signedInUID != nil else { return }
        Task { await CloudSession.reconnect(store: store, account: account, household: household) }
    }
}
