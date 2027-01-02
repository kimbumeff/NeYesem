import NeYesemCore
import SwiftUI

/// "Haftalık menü": set up days / meals / servings and wishes, get a week of recipes from the
/// catalog (deterministic `MealPlanner`), swap or lock single meals, optionally let the AI
/// rebalance it, and send everything missing to the shopping list.
///
/// Push it inside an existing `NavigationStack`; it has none of its own.
/// Needs `KitchenStore`, `MealPlanStore`, `AIClient` and `AppAnalytics` in the environment.
struct MealPlannerView: View {
    @Environment(KitchenStore.self) private var store
    @Environment(MealPlanStore.self) private var plans
    @Environment(AIClient.self) private var ai
    @Environment(AppAnalytics.self) private var analytics
    /// Optional so the view still works where no monitor is injected (previews).
    @Environment(NetworkMonitor.self) private var network: NetworkMonitor?

    @State private var showsPaywall = false
    @State private var isRefining = false
    @State private var banner: PlannerBanner?
    @State private var feedbackTrigger = 0
    @State private var showsSettings = false
    @State private var screenWidth: CGFloat = 0
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    init() {}

    /// Wide iPad windows show the day blocks in two columns (planner.md "iPad").
    private var isSpread: Bool {
        SpreadLayout.isSpread(sizeClass: horizontalSizeClass, width: screenWidth, minimum: Theme.wideSpreadMinWidth)
    }

    /// Treated as online when no monitor is injected.
    private var isOnline: Bool { network?.isOnline ?? true }

    private var planner: MealPlanner {
        MealPlanner(recipes: store.allRecipes, pantry: store.inventory, preferences: store.preferences)
    }

    private var recipesById: [String: Recipe] {
        Dictionary(store.allRecipes.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    private var optionsBinding: Binding<MealPlanOptions> {
        Binding(get: { plans.options }, set: { plans.setOptions($0) })
    }

    /// The filled plan, if any (an empty plan means no recipe fit the preferences).
    private var filledPlan: MealPlan? {
        guard let plan = plans.plan, !plan.isEmpty else { return nil }
        return plan
    }

    private var shoppingItems: [MealPlanShoppingItem] {
        guard let plan = filledPlan else { return [] }
        return plan.shoppingList(recipes: store.allRecipes, pantry: store.inventory, allergies: store.preferences.allergies)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.sectionGap) {
                if let banner {
                    bannerView(banner)
                        .transition(.opacity)
                }
                if let plan = filledPlan {
                    planContent(plan)
                } else {
                    setupContent
                }
            }
            .screenMargin()
            .padding(.top, Space.s4)
            .padding(.bottom, Space.s6)
        }
        // On the scroll view only: on the whole screen it would also rename the bottom bar's
        // buttons (`planner_generate`, `planner_add_shopping`).
        .accessibilityIdentifier("planner_screen")
        .readableContentWidth(SpreadLayout.contentWidth(isSpread: isSpread))
        .readsWidth($screenWidth)
        .paperBackground()
        .navigationTitle("Haftalık Menü")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if filledPlan != nil {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showsSettings = true
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                    }
                    .buttonStyle(IconButtonStyle())
                    .accessibilityLabel("Menünü ayarla")
                    .accessibilityIdentifier("planner_settings")
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { bottomBar.readableContentWidth() }
        .sheet(isPresented: $showsPaywall) { PaywallView(source: "meal_plan") }
        .sheet(isPresented: $showsSettings) { settingsSheet }
        .sensoryFeedback(.success, trigger: feedbackTrigger)
        .motion(.appear, value: banner)
        .motion(.appear, value: plans.plan?.recipeIds)
        .onAppear {
            plans.adoptDefaultServings(store.preferences.defaultServings)
            showStoreMessage()
        }
        .onChange(of: plans.userMessage) { showStoreMessage() }
    }

    // MARK: Sections

    /// No plan yet (or nothing fit): headline, settings inline, the empty notebook.
    @ViewBuilder
    private var setupContent: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            Text("Bu hafta ne yesek?")
                .typeStyle(.display)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text("Dolabına, bütçene ve damak zevkine göre bir menü çıkaralım.")
                .typeStyle(.lede)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        if plans.plan != nil {
            noRecipesState
        }
        PlannerSetupPanel(options: optionsBinding)
            .padding(.horizontal, Space.s4)
            .cardSurface()
        if plans.plan == nil {
            PlannerEmptyNotebook(days: plans.options.days)
                .accessibilityIdentifier("planner_empty")
        }
    }

    private func planContent(_ plan: MealPlan) -> some View {
        let recipes = recipesById
        let items = shoppingItems
        return VStack(alignment: .leading, spacing: Theme.sectionGap) {
            planHeader(plan, missingCount: items.count)
            dayBlocks(plan, recipes: recipes)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("planner_days_pager")
            VStack(alignment: .leading, spacing: Space.s4) {
                PlannerMissingSection(items: items)
                if ai.hasPremium && ai.isAvailable {
                    if !isOnline { OfflineNoticeCard() }
                    aiButton(plan)
                }
            }
        }
    }

    /// Day blocks in one column, or split in two halves (first days left) on wide iPad windows.
    @ViewBuilder
    private func dayBlocks(_ plan: MealPlan, recipes: [String: Recipe]) -> some View {
        if isSpread {
            let half = (plan.days.count + 1) / 2
            SpreadColumns {
                dayColumn(Array(plan.days.prefix(half)), plan: plan, recipes: recipes)
            } trailing: {
                dayColumn(Array(plan.days.dropFirst(half)), plan: plan, recipes: recipes)
            }
        } else {
            dayColumn(plan.days, plan: plan, recipes: recipes)
        }
    }

    private func dayColumn(_ days: [MealPlanDay], plan: MealPlan, recipes: [String: Recipe]) -> some View {
        VStack(alignment: .leading, spacing: Space.s4) {
            ForEach(days) { day in
                PlannerDayBlock(
                    day: day,
                    date: date(of: day, in: plan),
                    recipes: recipes,
                    kcal: plan.kcal(ofDay: day.index, recipes: recipes),
                    match: { store.match(for: $0) },
                    isUnsafe: { !AllergyGuard.isSafe($0, for: store.preferences) },
                    onSwap: { swapSlot($0) },
                    onToggleLock: { key in
                        guard !isRefining else { return }
                        plans.toggleLock(key)
                    }
                )
            }
        }
    }

    /// "Bu haftanın menüsü" + "7 gün · 21 öğün · 12 eksik" + cobalt AI word (planner.md ①).
    private func planHeader(_ plan: MealPlan, missingCount: Int) -> some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            Text("Bu haftanın menüsü")
                .typeStyle(.display)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(verbatim: factLine(plan, missingCount: missingCount))
                .typeStyle(.meta)
                .monospacedDigit()
                .foregroundStyle(Color.inkSoft)
            if plan.isAIRefined {
                Text("AI ile dengelendi")
                    .typeStyle(.meta)
                    .foregroundStyle(Color.cobalt)
                    .accessibilityIdentifier("planner_ai_badge")
            }
            if plans.hasPendingOptionChanges {
                Text("Ayarlar değişti, yeniden oluştur")
                    .typeStyle(.meta)
                    .foregroundStyle(Color.mustard)
            }
            Button(action: generate) {
                Text("Tümünü yeniden oluştur")
            }
            .buttonStyle(TextButtonStyle())
            .disabled(plans.options.mealTimes.isEmpty || isRefining)
            .accessibilityIdentifier("planner_generate")
        }
    }

    private func factLine(_ plan: MealPlan, missingCount: Int) -> String {
        let base = String(appLocalized: "\(plan.days.count) gün · \(plan.recipeIds.count) öğün")
        guard missingCount > 0 else { return base }
        return base + " · " + String(appLocalized: "\(missingCount) eksik")
    }

    /// "AI ile dengele →" as a cobalt text action (planner.md ⑤).
    private func aiButton(_ plan: MealPlan) -> some View {
        Button {
            refine(plan)
        } label: {
            HStack(spacing: Space.s2) {
                if isRefining {
                    ProgressView().tint(Color.cobalt)
                    Text("AI menünü dengeliyor…")
                } else {
                    Text("AI ile dengele")
                    Image(systemName: "arrow.right")
                        .font(.footnote.weight(.semibold))
                        .accessibilityHidden(true)
                }
            }
        }
        .buttonStyle(TextButtonStyle())
        .disabled(isRefining || !isOnline)
        .accessibilityHint("Seçimleri yalnızca listedeki tariflerden dengeler")
        .accessibilityIdentifier("planner_ai_refine")
    }

    /// One coral fill: "Menüyü oluştur" before a plan, "Eksikleri alışveriş listesine ekle" after.
    @ViewBuilder
    private var bottomBar: some View {
        if filledPlan == nil {
            FolioBottomBar {
                Button(action: generate) {
                    Text(plans.plan == nil ? LocalizedStringKey("Menüyü oluştur") : LocalizedStringKey("Tümünü yeniden oluştur"))
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(plans.options.mealTimes.isEmpty)
                .accessibilityIdentifier("planner_generate")
            }
        } else if !shoppingItems.isEmpty {
            FolioBottomBar {
                Button {
                    addMissing(shoppingItems)
                } label: {
                    Text("Eksikleri alışveriş listesine ekle")
                }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("planner_add_shopping")
            }
        }
    }

    private var settingsSheet: some View {
        NavigationStack {
            ScrollView {
                PlannerSetupPanel(options: optionsBinding)
                    .screenMargin()
                    .padding(.vertical, Space.s4)
            }
            .readableContentWidth()
            .background(Color.raised.ignoresSafeArea())
            .navigationTitle("Menünü ayarla")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Bitti") { showsSettings = false }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color.raised)
    }

    private var noRecipesState: some View {
        FolioEmptyBlock(
            title: String(appLocalized: "Uygun tarif bulamadık"),
            message: String(appLocalized: "Alerji ve sevmediklerin tüm tarifleri eledi. Profil'den tercihlerini gözden geçirmeyi dene.")
        )
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("planner_no_recipes")
    }

    /// Message strip (SYSTEM.md §5.15 toast look): `ink` fill, `onInk` text, close button.
    private func bannerView(_ banner: PlannerBanner) -> some View {
        HStack(alignment: .center, spacing: Space.s2) {
            Text(verbatim: banner.text)
                .typeStyle(.meta)
                .foregroundStyle(Color.onInk)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button {
                self.banner = nil
            } label: {
                Image(systemName: "xmark")
                    .foregroundStyle(Color.onInk)
            }
            .buttonStyle(PressableRowStyle())
            .frame(minWidth: Theme.minHit, minHeight: Theme.minHit)
            .accessibilityLabel("Kapat")
        }
        .padding(.leading, Space.s4)
        .background(Color.ink, in: RoundedRectangle(cornerRadius: Radius.control, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("planner_banner")
    }

    // MARK: Actions

    private func generate() {
        guard !isRefining else { return }
        let filled = plans.generate(with: planner)
        banner = filled ? nil : PlannerBanner(text: String(appLocalized: "Bu ayarlarla uygun tarif bulamadık."))
        if filled { feedbackTrigger += 1 }
    }

    private func swapSlot(_ key: MealPlanSlotKey) {
        guard !isRefining else { return }
        guard plans.swap(key, with: planner) else {
            banner = PlannerBanner(text: String(appLocalized: "Bu öğün için başka uygun tarif kalmadı."))
            return
        }
        banner = nil
    }

    private func refine(_ plan: MealPlan) {
        isRefining = true
        let currentPlanner = planner
        Task {
            do {
                let refined = try await ai.refineMealPlan(plan, planner: currentPlanner)
                // The user may have regenerated meanwhile; never overwrite a newer plan.
                guard plans.plan == plan else {
                    isRefining = false
                    return
                }
                plans.applyRefined(refined)
                banner = PlannerBanner(text: String(appLocalized: "AI menünü dengeledi, günlerin notlarına göz at."))
                feedbackTrigger += 1
            } catch {
                let aiError = (error as? AIServiceError) ?? .unavailable
                if !Task.isCancelled, plans.plan == plan, ai.shouldOfferPremium(for: aiError) {
                    showsPaywall = true
                }
                banner = PlannerBanner(
                    text: String(appLocalized: "\(aiError.offlineAwareMessage(isOnline: isOnline)) Menün olduğu gibi duruyor.")
                )
            }
            isRefining = false
        }
    }

    /// Goes through the store's public API one item at a time; items already waiting on the
    /// list are skipped by the store.
    private func addMissing(_ items: [MealPlanShoppingItem]) {
        let before = store.shopping.count
        for item in items {
            store.addShopping(text: item.shoppingText)
        }
        let added = store.shopping.count - before
        if added > 0 {
            analytics.log(.shoppingItemAdded(source: "meal_plan"))
            feedbackTrigger += 1
        }
        banner = PlannerBanner(
            text: added > 0 ? String(appLocalized: "\(added) malzeme alışveriş listene eklendi.")
                : String(appLocalized: "Hepsi zaten alışveriş listende.")
        )
    }

    /// Load / save problems of the plan store, shown once.
    private func showStoreMessage() {
        guard let message = plans.userMessage else { return }
        banner = PlannerBanner(text: message)
        plans.userMessage = nil
    }

    private func date(of day: MealPlanDay, in plan: MealPlan) -> Date {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: plan.createdAt)
        return calendar.date(byAdding: .day, value: day.index, to: start) ?? start
    }
}

/// Short message above the plan (swap / AI / shopping results).
struct PlannerBanner: Equatable {
    let text: String
}
