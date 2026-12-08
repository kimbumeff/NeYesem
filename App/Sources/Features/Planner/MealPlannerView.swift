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

    @State private var selectedDay: Int?
    @State private var isRefining = false
    @State private var banner: PlannerBanner?
    @State private var feedbackTrigger = 0

    init() {}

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

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                intro
                PlannerSetupCard(options: optionsBinding, hasPlan: plans.plan != nil, onGenerate: generate)
                    .padding(.horizontal, 20)
                if let banner {
                    bannerView(banner)
                        .padding(.horizontal, 20)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
                if let plan = plans.plan {
                    if plan.isEmpty {
                        noRecipesState
                    } else {
                        planSection(plan)
                    }
                } else {
                    notYetState
                }
            }
            .padding(.vertical, 12)
        }
        .contentMargins(.bottom, 24, for: .scrollContent)
        .readableContentWidth()
        .paperBackground()
        .navigationTitle("Haftalık Menü")
        .navigationBarTitleDisplayMode(.large)
        .sensoryFeedback(.success, trigger: feedbackTrigger)
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: banner)
        .onAppear {
            plans.adoptDefaultServings(store.preferences.defaultServings)
            showStoreMessage()
        }
        .onChange(of: plans.userMessage) { showStoreMessage() }
        .accessibilityIdentifier("planner_screen")
    }

    // MARK: Sections

    private var intro: some View {
        VStack(alignment: .leading, spacing: 6) {
            FoodHopAnimation(size: 18)
            Text("Bu hafta ne yesek? Dolabına, bütçene ve damak zevkine göre bir menü çıkaralım.")
                .font(.subheadline)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 20)
    }

    private func planSection(_ plan: MealPlan) -> some View {
        let recipes = recipesById
        let shoppingItems = plan.shoppingList(
            recipes: store.allRecipes, pantry: store.inventory, allergies: store.preferences.allergies
        )
        return VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                SectionHeading(
                    title: String(localized: "Menün"),
                    trailing: String(localized: "\(plan.days.count) gün · \(plan.recipeIds.count) öğün"),
                    symbol: "calendar"
                )
                planBadges(plan)
            }
            .padding(.horizontal, 20)
            dayPager(plan, recipes: recipes)
            dayDots(plan)
            if ai.isAvailable {
                if !isOnline {
                    OfflineNoticeCard()
                        .padding(.horizontal, 20)
                }
                aiButton(plan)
                    .padding(.horizontal, 20)
            }
            PlannerShoppingCard(items: shoppingItems) {
                addMissing(shoppingItems)
            }
            .padding(.horizontal, 20)
        }
    }

    @ViewBuilder
    private func planBadges(_ plan: MealPlan) -> some View {
        if plans.hasPendingOptionChanges || plan.isAIRefined {
            HStack(spacing: 8) {
                if plan.isAIRefined {
                    MetaPill(symbol: "sparkles", text: String(localized: "AI ile dengelendi"), tint: .plum)
                        .accessibilityIdentifier("planner_ai_badge")
                }
                if plans.hasPendingOptionChanges {
                    MetaPill(symbol: "slider.horizontal.3", text: String(localized: "Ayarlar değişti, yeniden oluştur"), tint: .saffron)
                }
            }
        }
    }

    private func dayPager(_ plan: MealPlan, recipes: [String: Recipe]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 12) {
                ForEach(plan.days) { day in
                    PlannerDayCard(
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
                    .containerRelativeFrame(.horizontal) { length, _ in max(length - 40, 260) }
                    .id(day.index)
                }
            }
            .scrollTargetLayout()
            .padding(.vertical, 6)
        }
        .contentMargins(.horizontal, 20, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        .scrollPosition(id: $selectedDay)
        .accessibilityIdentifier("planner_days_pager")
    }

    private func dayDots(_ plan: MealPlan) -> some View {
        HStack(spacing: 6) {
            ForEach(plan.days) { day in
                let isCurrent = (selectedDay ?? 0) == day.index
                Button {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { selectedDay = day.index }
                } label: {
                    Capsule()
                        .fill(isCurrent ? Color.tomato : Color.inkSoft.opacity(0.25))
                        .frame(width: isCurrent ? 20 : 8, height: 8)
                        .frame(minWidth: 24, minHeight: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(day.index + 1). gün")
                .accessibilityAddTraits(isCurrent ? .isSelected : [])
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func aiButton(_ plan: MealPlan) -> some View {
        Button {
            refine(plan)
        } label: {
            HStack(spacing: 8) {
                if isRefining {
                    ProgressView().tint(Color.plum)
                } else {
                    Image(systemName: "sparkles")
                }
                Text(isRefining ? "AI menünü dengeliyor…" : "AI ile dengele")
            }
            .font(.system(.headline, design: .rounded, weight: .semibold))
            .foregroundStyle(Color.plum)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(Color.plum.opacity(0.11), in: RoundedRectangle(cornerRadius: Theme.buttonRadius, style: .continuous))
        }
        .buttonStyle(PressableCardStyle())
        .disabled(isRefining || !isOnline)
        .opacity(isOnline ? 1 : 0.45)
        .accessibilityHint("Seçimleri yalnızca listedeki tariflerden dengeler")
        .accessibilityIdentifier("planner_ai_refine")
    }

    private var notYetState: some View {
        EmptyStateView(
            symbol: "fork.knife.circle",
            title: String(localized: "Menün burada belirecek"),
            message: String(localized: "Ayarları seç, \"Menüyü oluştur\"a dokun. Beğenmediğin öğünü tek dokunuşla değiştirebilirsin."),
            tint: .saffron
        )
        .accessibilityIdentifier("planner_empty")
    }

    private var noRecipesState: some View {
        EmptyStateView(
            symbol: "exclamationmark.magnifyingglass",
            title: String(localized: "Uygun tarif bulamadık"),
            message: String(localized: "Alerji ve sevmediklerin tüm tarifleri eledi. Profil'den tercihlerini gözden geçirmeyi dene."),
            tint: .tomato
        )
        .accessibilityIdentifier("planner_no_recipes")
    }

    private func bannerView(_ banner: PlannerBanner) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: banner.symbol)
                .foregroundStyle(banner.tint)
                .accessibilityHidden(true)
            Text(banner.text)
                .font(.system(.subheadline, design: .rounded, weight: .medium))
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button {
                self.banner = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Color.inkSoft)
                    .frame(width: 32, height: 32)
                    .expandedHitArea(6)
            }
            .accessibilityLabel("Kapat")
        }
        .padding(12)
        .background(banner.tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("planner_banner")
    }

    // MARK: Actions

    private func generate() {
        guard !isRefining else { return }
        let filled = plans.generate(with: planner)
        selectedDay = 0
        banner = filled ? nil : PlannerBanner(
            text: String(localized: "Bu ayarlarla uygun tarif bulamadık."), symbol: "exclamationmark.circle.fill", tint: .tomato
        )
        if filled { feedbackTrigger += 1 }
    }

    private func swapSlot(_ key: MealPlanSlotKey) {
        guard !isRefining else { return }
        guard plans.swap(key, with: planner) else {
            banner = PlannerBanner(
                text: String(localized: "Bu öğün için başka uygun tarif kalmadı."), symbol: "info.circle.fill", tint: .saffron
            )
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
                banner = PlannerBanner(text: String(localized: "AI menünü dengeledi, günlerin notlarına göz at."), symbol: "sparkles", tint: .plum)
                feedbackTrigger += 1
            } catch {
                let aiError = (error as? AIServiceError) ?? .unavailable
                let isOffline = aiError.isLikelyOffline(isOnline: isOnline)
                banner = PlannerBanner(
                    text: String(localized: "\(aiError.offlineAwareMessage(isOnline: isOnline)) Menün olduğu gibi duruyor."),
                    symbol: isOffline ? "wifi.slash" : "exclamationmark.triangle.fill",
                    tint: isOffline ? .amber : .tomato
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
            text: added > 0 ? String(localized: "\(added) malzeme alışveriş listene eklendi.")
                : String(localized: "Hepsi zaten alışveriş listende."),
            symbol: "cart.fill.badge.plus",
            tint: .olive
        )
    }

    /// Load / save problems of the plan store, shown once.
    private func showStoreMessage() {
        guard let message = plans.userMessage else { return }
        banner = PlannerBanner(text: message, symbol: "exclamationmark.triangle.fill", tint: .tomato)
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
    let symbol: String
    let tint: Color
}
