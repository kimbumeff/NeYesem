import NeYesemCore
import SwiftUI

struct HomeView: View {
    @Environment(KitchenStore.self) private var store
    let onAddTapped: () -> Void
    let onShowRecipes: () -> Void
    @State private var isProfilePresented = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    greeting
                    if store.inventory.isEmpty {
                        onboardingCard
                    } else {
                        cookNowCard
                        cookNowSection
                        favoritesSection
                        waitingSection
                    }
                    suggestedSection
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
            }
            .paperBackground()
            .navigationTitle("Ne Yesem?")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isProfilePresented = true
                    } label: {
                        Image(systemName: "person.crop.circle")
                            .font(.system(size: 19, weight: .regular))
                            .foregroundStyle(Color.ink)
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Profil ve tercihler")
                }
            }
            .sheet(isPresented: $isProfilePresented) { ProfileView() }
            .navigationDestination(for: Recipe.self) { RecipeDetailView(recipe: $0) }
        }
    }

    private var greeting: some View {
        Text(Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: "tr_TR"))))
            .font(.subheadline.weight(.medium))
            .foregroundStyle(Color.inkSoft)
            .padding(.top, -12)
    }

    /// Kitchen at a glance; tapping opens Tarifler in the most useful mode.
    private var cookNowCard: some View {
        let ready = store.cookableNow.count
        let oneAway = store.safeMatches.filter { $0.tier == .oneMissing }.count
        return Button(action: onShowRecipes) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(ready == 0 ? "Bir malzemeyle neler yapabileceğine bak" : "Şimdi pişirebileceklerin")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color.inkSoft)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.inkSoft)
                }
                HStack(alignment: .top, spacing: 0) {
                    metric(ready, "hazır tarif", color: .olive)
                    Divider().frame(height: 40).overlay(Color.rule)
                    metric(oneAway, "1 malzeme uzakta", color: .tomato)
                    Divider().frame(height: 40).overlay(Color.rule)
                    metric(store.inventory.count, "ürün dolabında", color: .ink)
                }
            }
            .padding(16)
            .cardSurface()
        }
        .buttonStyle(PressableCardStyle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(ready) tarif şimdi hazır, \(oneAway) tarif bir malzeme uzakta")
        .accessibilityIdentifier("home_cta")
    }

    private func metric(_ value: Int, _ label: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(value)")
                .font(.system(.title, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(color)
            Text(label)
                .font(.caption)
                .foregroundStyle(Color.inkSoft)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, 12)
    }

    private var onboardingCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Dolabını tanıyalım")
                .font(.title3.weight(.semibold))
                .foregroundStyle(Color.ink)
            Text("Evdeki malzemeleri ekle; elindekilerle yapabileceğin tarifleri hemen gösterelim.")
                .font(.subheadline)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            Button("Malzeme ekle", action: onAddTapped)
                .buttonStyle(PrimaryButtonStyle())
                .padding(.top, 6)
                .accessibilityIdentifier("home_onboarding_add")
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }

    @ViewBuilder
    private var cookNowSection: some View {
        let cookable = store.cookableNow
        if !cookable.isEmpty {
            rail(title: "Dolabındakilerle yapabileceklerin", matches: Array(cookable.prefix(8)))
        }
    }

    @ViewBuilder
    private var favoritesSection: some View {
        let favorites = store.favoriteMatches
        if !favorites.isEmpty {
            rail(title: "Favorilerin", matches: Array(favorites.prefix(10)))
        }
    }

    private func rail(title: String, matches: [RecipeMatch]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: title)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(matches) { match in
                        NavigationLink(value: match.recipe) {
                            RecipeCard(match: match)
                        }
                        .buttonStyle(PressableCardStyle())
                    }
                }
                .padding(.horizontal, 20)
            }
            .padding(.horizontal, -20)
        }
    }

    @ViewBuilder
    private var waitingSection: some View {
        let waiting = store.waitingItems.filter { store.daysInPantry($0) >= 3 }
        if !waiting.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeading(title: "Bunları bitirelim", trailing: "en uzun bekleyenler")
                VStack(spacing: 0) {
                    ForEach(Array(waiting.enumerated()), id: \.element.id) { index, item in
                        if index > 0 { Divider().overlay(Color.rule).padding(.leading, 16) }
                        HStack {
                            Text(item.displayName)
                                .foregroundStyle(Color.ink)
                            Spacer()
                            Text("\(store.daysInPantry(item)) gün")
                                .font(.subheadline.weight(.medium))
                                .monospacedDigit()
                                .foregroundStyle(store.daysInPantry(item) >= 5 ? Color.tomato : Color.inkSoft)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 13)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("\(item.displayName), \(store.daysInPantry(item)) gündür dolabında")
                    }
                }
                .cardSurface()
            }
        }
    }

    private var suggestedSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: "Sana uygun tarifler")
            VStack(spacing: 0) {
                ForEach(Array(store.safeMatches.prefix(5).enumerated()), id: \.element.id) { index, match in
                    if index > 0 { Divider().overlay(Color.rule).padding(.leading, 74) }
                    NavigationLink(value: match.recipe) {
                        HStack {
                            RecipeRow(match: match)
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Color.rule)
                        }
                        .padding(.horizontal, 16)
                    }
                    .buttonStyle(PressableCardStyle())
                }
            }
            .padding(.vertical, 4)
            .cardSurface()
        }
    }
}

/// Compact card for the horizontal rails.
struct RecipeCard: View {
    let match: RecipeMatch

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let name = Illustration.recipe(match.recipe) {
                Image(name)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 168, height: 120)
                    .clipped()
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 10) {
                if Illustration.recipe(match.recipe) == nil {
                    RecipeThumbnail(recipe: match.recipe, size: 40)
                }
                Text(match.recipe.title)
                    .font(.headline)
                    .foregroundStyle(Color.ink)
                    .multilineTextAlignment(.leading)
                    .lineLimit(2, reservesSpace: true)
                Text("\(match.recipe.cookingTimeMinutes) dk · \(match.recipe.difficulty.displayName)")
                    .font(.subheadline)
                    .monospacedDigit()
                    .foregroundStyle(Color.inkSoft)
            }
            .padding(14)
        }
        .frame(width: 168, alignment: .leading)
        .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
        .cardSurface()
        .accessibilityElement(children: .combine)
    }
}
