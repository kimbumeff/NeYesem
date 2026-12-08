import NeYesemCore
import SwiftUI

struct HomeView: View {
    @Environment(KitchenStore.self) private var store
    @Environment(RemoteFlags.self) private var flags
    let onAddTapped: () -> Void
    let onShowRecipes: () -> Void
    @State private var isProfilePresented = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 30) {
                    greeting
                        .staggeredAppear(0)
                    if store.inventory.isEmpty {
                        onboardingCard
                            .staggeredAppear(1)
                    } else {
                        cookNowCard
                            .staggeredAppear(1)
                    }
                    categorySection
                        .staggeredAppear(2)
                    CuratedCollectionsRail(remoteJSON: flags.curatedCollectionsJSON)
                        .staggeredAppear(2)
                    favoritesEntry
                        .staggeredAppear(3)
                    if flags.isMealPlannerEnabled {
                        plannerEntry
                            .staggeredAppear(3)
                    }
                    toolsRow
                        .staggeredAppear(3)
                    if !store.inventory.isEmpty {
                        cookNowSection
                            .staggeredAppear(3)
                        favoritesSection
                            .staggeredAppear(4)
                        waitingSection
                            .staggeredAppear(5)
                    }
                    suggestedSection
                        .staggeredAppear(6)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
            }
            // Keep the last section clear of the (floating) tab bar.
            .contentMargins(.bottom, 24, for: .scrollContent)
            .safeAreaPadding(.bottom, 12)
            .readableContentWidth()
            .paperBackground()
            .navigationTitle("Ne Yesem?")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isProfilePresented = true
                    } label: {
                        Image(systemName: "person.crop.circle.fill")
                            .font(.system(size: 22, weight: .regular))
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(Color.tomato)
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Profil ve tercihler")
                }
            }
            .sheet(isPresented: $isProfilePresented) { ProfileView() }
            .navigationDestination(for: Recipe.self) { RecipeDetailView(recipe: $0, source: "home") }
            .navigationDestination(for: RecipeCategory.self) { CategoryRecipesView(category: $0) }
        }
    }

    // MARK: Header

    private var greeting: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: "tr_TR"))))
                .font(.system(.subheadline, design: .rounded, weight: .semibold))
                .foregroundStyle(Color.inkSoft)
            Text(Self.salutation(for: Date.now))
                .font(.display(22, weight: .semibold))
                .foregroundStyle(Color.ink)
        }
        .padding(.top, -10)
        .accessibilityElement(children: .combine)
    }

    private static func salutation(for date: Date) -> String {
        switch Calendar.current.component(.hour, from: date) {
        case 5..<11: return String(localized: "Günaydın, kahvaltıya ne dersin? ☀️")
        case 11..<16: return String(localized: "Öğle için güzel bir şeyler 🥗")
        case 16..<22: return String(localized: "Akşam yemeği vakti 🍲")
        default: return String(localized: "Gece atıştırmalığı? 🌙")
        }
    }

    // MARK: Hero

    /// Kitchen at a glance with the best recipe full-bleed; tapping opens Tarifler in the most useful mode.
    private var cookNowCard: some View {
        let ready = store.cookableNow.count
        let oneAwayMatches = store.safeMatches.filter { $0.tier == .oneMissing }
        let hour = Calendar.current.component(.hour, from: Date.now)
        // Time-of-day pick that is never a drink or a dessert.
        let featured = HeroRecipePicker.pick(cookable: store.cookableNow, oneAway: oneAwayMatches, hour: hour)
        let headline: String
        if featured?.tier == .canCookNow {
            headline = MealSlot(hour: hour).readyHeadline
        } else if ready == 0 {
            headline = String(localized: "Bir malzemeyle neler yapabileceğine bak")
        } else {
            headline = String(localized: "Şimdi pişirebileceklerin")
        }
        return Button(action: onShowRecipes) {
            HomeHeroCard(
                headline: headline,
                recipe: featured?.recipe,
                ready: ready,
                oneAway: oneAwayMatches.count,
                pantryCount: store.inventory.count
            )
        }
        .buttonStyle(PressableCardStyle())
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.6), trigger: store.cookableNow.count)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(ready) tarif şimdi hazır, \(oneAwayMatches.count) tarif bir malzeme uzakta")
        .accessibilityIdentifier("home_cta")
    }

    private var onboardingCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: -8) {
                ForEach(["🍅", "🥚", "🧀", "🥖"], id: \.self) { emoji in
                    Text(emoji)
                        .font(.system(size: 26))
                        .frame(width: 48, height: 48)
                        .background(Color.white.opacity(0.9), in: Circle())
                        .overlay(Circle().strokeBorder(Color.white, lineWidth: 2))
                }
            }
            .accessibilityHidden(true)
            Text("Dolabını tanıyalım")
                .font(.display(26))
                .foregroundStyle(Color.white)
            Text("Evdeki malzemeleri ekle; elindekilerle yapabileceğin tarifleri hemen gösterelim.")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.white.opacity(0.92))
                .fixedSize(horizontal: false, vertical: true)
            Button(action: onAddTapped) {
                Label("Malzeme ekle", systemImage: "plus")
            }
            .buttonStyle(PrimaryButtonStyle(color: .ink))
            .padding(.top, 6)
            .accessibilityIdentifier("home_onboarding_add")
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.sunriseGradient, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .softShadow(strength: 1.4)
    }

    // MARK: Categories

    private var categorySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: String(localized: "Kategoriler"), symbol: "square.grid.2x2.fill", tint: .saffron)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 8) {
                    ForEach(RecipeCategory.allCases, id: \.self) { category in
                        NavigationLink(value: category) {
                            HomeCategoryTile(category: category)
                        }
                        .buttonStyle(PressableCardStyle())
                        .accessibilityIdentifier("home_category_\(category.rawValue)")
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 8)
            }
            .padding(.horizontal, -20)
        }
    }

    // MARK: Favorites

    private var favoritesEntry: some View {
        NavigationLink {
            FavoritesView()
        } label: {
            FavoritesEntryCard(count: store.preferences.favoriteRecipeIds.count)
        }
        .buttonStyle(PressableCardStyle())
        .accessibilityIdentifier("home_favorites")
    }

    private var plannerEntry: some View {
        NavigationLink {
            MealPlannerView()
        } label: {
            MealPlannerEntryCard()
        }
        .buttonStyle(PressableCardStyle())
        .accessibilityIdentifier("home_meal_planner")
    }

    /// Small shortcuts to the kitchen guide and the conversational chef.
    private var toolsRow: some View {
        AdaptiveStack(spacing: 12) {
            NavigationLink {
                KitchenGuideHub(remoteJSON: flags.curatedCollectionsJSON)
            } label: {
                HomeToolTile(title: String(localized: "Mutfak rehberi"), subtitle: String(localized: "Teknikler, ölçüler"), symbol: "book.pages.fill", tint: .olive)
            }
            .buttonStyle(PressableCardStyle())
            .accessibilityIdentifier("home_kitchen_guide")
            if flags.isChefChatEnabled {
                NavigationLink {
                    ChefChatView()
                } label: {
                    HomeToolTile(title: String(localized: "Şefe sor"), subtitle: String(localized: "Aklına takılanı sor"), symbol: "bubble.left.and.bubble.right.fill", tint: .plum)
                }
                .buttonStyle(PressableCardStyle())
                .accessibilityIdentifier("home_chef_chat")
            }
        }
    }

    // MARK: Rails

    @ViewBuilder
    private var cookNowSection: some View {
        let cookable = store.cookableNow
        if !cookable.isEmpty {
            rail(title: String(localized: "Dolabındakilerle yapabileceklerin"), symbol: "flame.fill", tint: .tomato,
                 matches: Array(cookable.prefix(8)))
        }
    }

    @ViewBuilder
    private var favoritesSection: some View {
        let favorites = store.favoriteMatches
        if !favorites.isEmpty {
            rail(title: String(localized: "Favorilerin"), symbol: "heart.fill", tint: .plum, matches: Array(favorites.prefix(10)))
        }
    }

    private func rail(title: String, symbol: String, tint: Color, matches: [RecipeMatch]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: title, symbol: symbol, tint: tint)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 14) {
                    ForEach(matches) { match in
                        NavigationLink(value: match.recipe) {
                            RecipeCard(match: match)
                        }
                        .buttonStyle(PressableCardStyle())
                        .railScrollTransition()
                    }
                }
                .scrollTargetLayout()
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            }
            .scrollTargetBehavior(.viewAligned)
            .padding(.horizontal, -20)
            .padding(.vertical, -12)
        }
    }

    // MARK: Lists

    @ViewBuilder
    private var waitingSection: some View {
        let waiting = store.waitingItems.filter { store.daysInPantry($0) >= 3 }
        if !waiting.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeading(title: String(localized: "Bunları bitirelim"), trailing: String(localized: "en uzun bekleyenler"),
                               symbol: "leaf.fill", tint: .olive)
                VStack(spacing: 0) {
                    ForEach(Array(waiting.enumerated()), id: \.element.id) { index, item in
                        if index > 0 { Divider().overlay(Color.rule).padding(.leading, 68) }
                        WaitingItemRow(item: item, days: store.daysInPantry(item))
                    }
                }
                .padding(.vertical, 4)
                .cardSurface()
            }
        }
    }

    private var suggestedSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: String(localized: "Sana uygun tarifler"), symbol: "sparkles", tint: .saffron)
            VStack(spacing: 0) {
                ForEach(Array(store.safeMatches.prefix(5).enumerated()), id: \.element.id) { index, match in
                    if index > 0 { Divider().overlay(Color.rule).padding(.leading, 104) }
                    NavigationLink(value: match.recipe) {
                        HStack {
                            RecipeRow(match: match)
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.bold))
                                .foregroundStyle(Color.inkSoft.opacity(0.5))
                                .accessibilityHidden(true)
                        }
                        .padding(.horizontal, 14)
                    }
                    .buttonStyle(PressableCardStyle())
                }
            }
            .padding(.vertical, 4)
            .cardSurface()
        }
    }
}

/// Compact square-ish shortcut tile used on Home.
private struct HomeToolTile: View {
    let title: String
    let subtitle: String
    let symbol: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 40, height: 40)
                .background(Circle().fill(tint.opacity(0.14)))
                .accessibilityHidden(true)
            Text(title)
                .font(.system(.headline, design: .rounded, weight: .bold))
                .foregroundStyle(Color.ink)
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(Color.inkSoft)
                .lineLimit(1)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
        .accessibilityElement(children: .combine)
    }
}
