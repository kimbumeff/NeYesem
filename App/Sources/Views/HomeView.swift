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
                    hero
                    if store.inventory.isEmpty {
                        onboardingCard
                    } else {
                        cookNowSection
                        waitingSection
                    }
                    suggestedSection
                }
                .padding()
            }
            .navigationTitle("Ne Yesem?")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isProfilePresented = true
                    } label: {
                        Image(systemName: "person.crop.circle")
                    }
                    .accessibilityLabel("Profil ve tercihler")
                }
            }
            .sheet(isPresented: $isProfilePresented) { ProfileView() }
            .navigationDestination(for: Recipe.self) { RecipeDetailView(recipe: $0) }
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Bugün ne pişirelim?")
                .font(.title2.weight(.semibold))
                .foregroundStyle(.secondary)
            Button(action: onShowRecipes) {
                HStack {
                    Image(systemName: "sparkles")
                    Text("Ne Yesem?")
                        .font(.title3.weight(.bold))
                    Spacer()
                    Text(store.cookableNow.isEmpty ? "Tarifleri gör" : "\(store.cookableNow.count) tarif hazır")
                        .font(.subheadline)
                    Image(systemName: "chevron.right")
                }
                .padding()
                .frame(maxWidth: .infinity)
                .foregroundStyle(.white)
                .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 16))
            }
            .accessibilityIdentifier("home_cta")
        }
    }

    private var onboardingCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Dolabını tanıyalım")
                .font(.headline)
            Text("Evdeki malzemeleri ekle, sana hemen yapabileceğin tarifleri gösterelim.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Button("Malzeme ekle", action: onAddTapped)
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("home_onboarding_add")
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    @ViewBuilder
    private var cookNowSection: some View {
        let cookable = store.cookableNow
        VStack(alignment: .leading, spacing: 12) {
            Text("Dolabındakilerle yapabileceklerin")
                .font(.headline)
            if cookable.isEmpty {
                Text("Şu an tüm malzemeleri olan bir tarif yok. \"1 Malzeme Al\" sekmesine göz at.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(cookable.prefix(8)) { match in
                            NavigationLink(value: match.recipe) {
                                RecipeCard(match: match)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var waitingSection: some View {
        let waiting = store.waitingItems.filter { store.daysInPantry($0) >= 3 }
        if !waiting.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("Bunları bitirelim")
                    .font(.headline)
                ForEach(waiting) { item in
                    HStack {
                        Image(systemName: item.category.symbolName)
                            .foregroundStyle(Color.accentColor)
                            .frame(width: 28)
                        Text(item.displayName)
                        Spacer()
                        Text("\(store.daysInPantry(item)) gündür dolabında")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private var suggestedSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Sana uygun tarifler")
                .font(.headline)
            ForEach(store.rankedMatches.prefix(5)) { match in
                NavigationLink(value: match.recipe) {
                    RecipeRow(match: match)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

struct RecipeCard: View {
    let match: RecipeMatch

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            RecipeThumbnail(category: match.recipe.category, size: 64)
            Text(match.recipe.title)
                .font(.subheadline.weight(.semibold))
                .lineLimit(2)
            Label("\(match.recipe.cookingTimeMinutes) dk", systemImage: "clock")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(width: 140, alignment: .leading)
        .padding(12)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
        .accessibilityElement(children: .combine)
    }
}
