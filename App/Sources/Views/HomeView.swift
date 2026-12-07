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
                VStack(alignment: .leading, spacing: 32) {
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
                            .font(.system(size: 20, weight: .regular))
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
        VStack(alignment: .leading, spacing: 4) {
            Text(Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: "tr_TR"))))
                .font(.subheadline)
                .foregroundStyle(Color.inkSoft)
            Text("Bugün ne pişirelim?")
                .font(.display(26))
                .foregroundStyle(Color.ink)
        }
    }

    /// The one big decision on the screen: how many dishes are ready right now.
    private var cookNowCard: some View {
        let count = store.cookableNow.count
        return Button(action: onShowRecipes) {
            HStack(alignment: .center, spacing: 16) {
                Text("\(count)")
                    .font(.system(size: 56, weight: .bold, design: .serif))
                    .monospacedDigit()
                    .foregroundStyle(Color.paper)
                VStack(alignment: .leading, spacing: 4) {
                    Text(count == 0 ? "Şu an hazır tarif yok" : "tarif şimdi hazır")
                        .font(.display(20))
                        .foregroundStyle(Color.paper)
                    Text(count == 0 ? "Bir malzemeyle yapabileceklerine bak" : "Hepsi dolabındakilerle yapılıyor")
                        .font(.footnote)
                        .foregroundStyle(Color.paper.opacity(0.72))
                }
                Spacer(minLength: 0)
                Image(systemName: "arrow.right")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Color.paper)
                    .frame(width: 40, height: 40)
                    .background(Color.paper.opacity(0.14), in: Circle())
            }
            .padding(20)
            .background(Color.ink, in: RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
        }
        .buttonStyle(PressableCardStyle())
        .accessibilityIdentifier("home_cta")
    }

    private var onboardingCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Dolabını tanıyalım")
                .font(.display(22))
                .foregroundStyle(Color.ink)
            Text("Evdeki malzemeleri ekle; elindekilerle yapabileceğin tarifleri hemen gösterelim.")
                .font(.subheadline)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            Button("Malzeme ekle", action: onAddTapped)
                .buttonStyle(PrimaryButtonStyle())
                .padding(.top, 4)
                .accessibilityIdentifier("home_onboarding_add")
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }

    @ViewBuilder
    private var cookNowSection: some View {
        let cookable = store.cookableNow
        if !cookable.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeading(title: "Dolabındakilerle yapabileceklerin")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(cookable.prefix(8)) { match in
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
    }

    @ViewBuilder
    private var favoritesSection: some View {
        let favorites = store.favoriteMatches
        if !favorites.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeading(title: "Favorilerin")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(favorites.prefix(10)) { match in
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
                        .padding(.vertical, 12)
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
                    if index > 0 { Divider().overlay(Color.rule).padding(.leading, 86) }
                    NavigationLink(value: match.recipe) {
                        RecipeRow(match: match)
                            .padding(.horizontal, 16)
                    }
                    .buttonStyle(PressableCardStyle())
                }
            }
            .padding(.vertical, 6)
            .cardSurface()
        }
    }
}

/// Tall card for the horizontal "cook now" rail.
struct RecipeCard: View {
    let match: RecipeMatch

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                Rectangle()
                    .fill(match.recipe.category.tint)
                Text(match.recipe.title.prefix(1))
                    .font(.system(size: 64, weight: .bold, design: .serif))
                    .foregroundStyle(Color.white.opacity(0.22))
                    .offset(x: 92, y: 18)
                    .accessibilityHidden(true)
                Text(match.recipe.category.displayName.uppercased(with: Locale(identifier: "tr_TR")))
                    .font(.eyebrow)
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.black.opacity(0.38), in: Capsule())
                    .padding(10)
            }
            .frame(height: 96)
            .clipped()
            VStack(alignment: .leading, spacing: 6) {
                Text(match.recipe.title)
                    .font(.display(17))
                    .foregroundStyle(Color.ink)
                    .lineLimit(2, reservesSpace: true)
                Text("\(match.recipe.cookingTimeMinutes) dk · \(match.recipe.difficulty.displayName)")
                    .font(.footnote)
                    .monospacedDigit()
                    .foregroundStyle(Color.inkSoft)
            }
            .padding(12)
        }
        .frame(width: 164)
        .background(Color.card)
        .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous).strokeBorder(Color.rule))
        .accessibilityElement(children: .combine)
    }
}
