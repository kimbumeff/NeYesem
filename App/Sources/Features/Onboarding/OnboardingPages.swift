import NeYesemCore
import SwiftUI

// MARK: - Shared layout

/// Title + subtitle block used at the top of every onboarding page.
private struct OnboardingHeader: View {
    let eyebrow: String
    let title: String
    let message: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(eyebrow.uppercased(with: Locale(identifier: Bundle.main.preferredLocalizations.first ?? "tr")))
                .font(.eyebrow)
                .foregroundStyle(Color.tomato)
            Text(title)
                .font(.display(30))
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(message)
                .font(.body)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Selectable capsule used for allergies and diets.
private struct OnboardingChip: View {
    let title: String
    let isSelected: Bool
    var tint: Color = .tomato
    let identifier: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if isSelected {
                    Image(systemName: "checkmark")
                        .scaledFont(size: 12, weight: .heavy, relativeTo: .subheadline)
                        .accessibilityHidden(true)
                }
                Text(title)
                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(isSelected ? tint : Color.ink)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(isSelected ? tint.opacity(0.14) : Color.card, in: Capsule())
            .overlay(Capsule().strokeBorder(isSelected ? tint.opacity(0.6) : Color.rule, lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(PressableCardStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(identifier)
    }
}

// MARK: - (a) Welcome

struct OnboardingWelcomePage: View {
    private static let artwork = ["recipe-menemen", "recipe-mercimek-corbasi", "recipe-domatesli-makarna"]

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                collage
                    .padding(.top, 16)
                    .staggeredAppear(0)
                FoodHopAnimation(size: 22)
                    .staggeredAppear(1)
                OnboardingHeader(
                    eyebrow: String(localized: "Ne Yesem?'e hoş geldin"),
                    title: String(localized: "Dolabındakilerle ne pişireceğini bul"),
                    message: String(localized: "Evdeki malzemeleri ekle, hemen yapabileceğin tarifleri görelim. Eksik bir şey varsa tek dokunuşla alışveriş listene ekleriz.")
                )
                .staggeredAppear(2)
                VStack(alignment: .leading, spacing: 12) {
                    benefit("refrigerator.fill", tint: .olive, text: String(localized: "Dolabını saniyeler içinde doldur"))
                    benefit("fork.knife", tint: .tomato, text: String(localized: "Elindekilerle yapabileceğin tarifler"))
                    benefit("cart.fill", tint: .saffron, text: String(localized: "Eksikler reyon reyon alışveriş listende"))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .staggeredAppear(3)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 12)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    /// Three dish illustrations fanned out like recipe cards on a table.
    private var collage: some View {
        ZStack {
            Circle()
                .fill(LinearGradient(colors: [Color.saffron.opacity(0.28), Color.tomato.opacity(0.12)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 250, height: 250)
            ForEach(Array(Self.artwork.enumerated()), id: \.offset) { index, name in
                IllustrationTile(name: name, cornerRadius: 22)
                    .frame(width: 140, height: 140)
                    .softShadow()
                    .rotationEffect(.degrees(Double(index - 1) * 9))
                    .offset(x: CGFloat(index - 1) * 74, y: index == 1 ? -14 : 14)
                    .zIndex(index == 1 ? 1 : 0)
            }
        }
        .frame(height: 250)
        .frame(maxWidth: .infinity)
        .accessibilityHidden(true)
    }

    private func benefit(_ symbol: String, tint: Color, text: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 34, height: 34)
                .background(Circle().fill(tint.opacity(0.14)))
                .accessibilityHidden(true)
            Text(text)
                .font(.system(.subheadline, design: .rounded, weight: .medium))
                .foregroundStyle(Color.ink)
        }
    }
}

// MARK: - (b) Allergies & diet

struct OnboardingPreferencesPage: View {
    /// Comma-separated `DietaryTag` raw values chosen here; recipe filters may start from it.
    static let dietTagsKey = "preferences.dietTags"

    @Environment(KitchenStore.self) private var store
    @AppStorage(OnboardingPreferencesPage.dietTagsKey) private var dietTagsRaw = ""
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private static let diets: [DietaryTag] = [.vejetaryen, .vegan, .saglikli, .ekonomik]

    /// Two columns; one at accessibility text sizes so chip titles are not cut off.
    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 10), count: dynamicTypeSize.isAccessibilitySize ? 1 : 2)
    }

    private var selectedDiets: Set<DietaryTag> {
        Set(dietTagsRaw.split(separator: ",").compactMap { DietaryTag(rawValue: String($0)) })
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                OnboardingHeader(
                    eyebrow: String(localized: "Sana göre tarifler"),
                    title: String(localized: "Neye dikkat edelim?"),
                    message: String(localized: "Alerjilerini seçersen bu malzemeleri içeren tarifleri sana hiç göstermeyiz. İstediğin zaman Profil'den değiştirebilirsin.")
                )
                .staggeredAppear(0)

                section(title: String(localized: "Alerjiler"), symbol: "exclamationmark.shield.fill", tint: .tomato) {
                    LazyVGrid(columns: columns, spacing: 10) {
                        ForEach(Allergen.allCases, id: \.self) { allergen in
                            OnboardingChip(
                                title: allergen.displayName.localizedKey,
                                isSelected: store.preferences.allergies.contains(allergen),
                                identifier: "onboarding_allergy_\(allergen.rawValue)",
                                action: {
                                    store.setAllergy(allergen, enabled: !store.preferences.allergies.contains(allergen))
                                }
                            )
                        }
                    }
                }
                .staggeredAppear(1)

                section(title: String(localized: "Beslenme tarzı"), symbol: "leaf.fill", tint: .olive) {
                    LazyVGrid(columns: columns, spacing: 10) {
                        ForEach(Self.diets, id: \.self) { diet in
                            OnboardingChip(
                                title: diet.displayName.localizedKey,
                                isSelected: selectedDiets.contains(diet),
                                tint: .olive,
                                identifier: "onboarding_diet_\(diet.rawValue)",
                                action: { toggle(diet) }
                            )
                        }
                    }
                }
                .staggeredAppear(2)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
        }
        .scrollBounceBehavior(.basedOnSize)
        .sensoryFeedback(.selection, trigger: store.preferences.allergies)
        .sensoryFeedback(.selection, trigger: dietTagsRaw)
    }

    private func section<Content: View>(
        title: String,
        symbol: String,
        tint: Color,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: symbol)
                .font(.system(.headline, design: .rounded, weight: .bold))
                .foregroundStyle(tint)
                .accessibilityAddTraits(.isHeader)
            content()
        }
    }

    private func toggle(_ diet: DietaryTag) {
        let current = selectedDiets
        let updated = current.contains(diet) ? current.subtracting([diet]) : current.union([diet])
        dietTagsRaw = updated.map(\.rawValue).sorted().joined(separator: ",")
    }
}

// MARK: - (c) Starter pantry

struct OnboardingPantryPage: View {
    @Binding var selection: Set<String>

    init(selection: Binding<Set<String>>) {
        _selection = selection
    }

    /// 96pt tiles at the default text size; wider (so fewer per row) as Dynamic Type grows.
    @ScaledMetric(relativeTo: .footnote) private var tileMinimumWidth: CGFloat = 96
    private var columns: [GridItem] { [GridItem(.adaptive(minimum: tileMinimumWidth), spacing: 12)] }
    private var allSelected: Bool { selection.count == StarterPack.items.count }
    private var toggleAllTitle: String { allSelected ? String(localized: "Temizle") : String(localized: "Hepsini seç") }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                OnboardingHeader(
                    eyebrow: String(localized: "Hızlı başlangıç"),
                    title: String(localized: "Dolabını hızlıca doldur"),
                    message: String(localized: "Evde olanlara dokun, hepsini tek seferde dolabına ekleyelim. Miktarları sonra Dolabım'dan ayarlayabilirsin.")
                )
                .staggeredAppear(0)

                HStack {
                    Text("\(selection.count) ürün seçili")
                        .font(.system(.subheadline, design: .rounded, weight: .semibold))
                        .foregroundStyle(Color.inkSoft)
                        .monospacedDigit()
                    Spacer()
                    Button(toggleAllTitle) {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                            selection = allSelected ? [] : Set(StarterPack.items.map(\.name))
                        }
                    }
                    .font(.system(.subheadline, design: .rounded, weight: .bold))
                    .foregroundStyle(Color.tomato)
                    .accessibilityIdentifier("starter_toggle_all")
                }

                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(Array(StarterPack.items.enumerated()), id: \.element.id) { index, item in
                        StarterTile(item: item, isSelected: selection.contains(item.name)) {
                            toggle(item)
                        }
                        .staggeredAppear(index + 1)
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
        }
        .scrollBounceBehavior(.basedOnSize)
        .sensoryFeedback(.selection, trigger: selection)
    }

    private func toggle(_ item: StarterItem) {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
            if selection.contains(item.name) {
                selection.remove(item.name)
            } else {
                selection.insert(item.name)
            }
        }
    }
}

/// Illustrated staple tile: picture, name and the amount that will be added.
private struct StarterTile: View {
    let item: StarterItem
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                IngredientThumbnail(normalizedName: item.name, category: item.category, size: 56)
                    .overlay(alignment: .topTrailing) {
                        if isSelected {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundStyle(Color.white, Color.olive)
                                .offset(x: 8, y: -8)
                                .transition(.scale.combined(with: .opacity))
                        }
                    }
                Text(item.displayName)
                    .font(.system(.footnote, design: .rounded, weight: .semibold))
                    .foregroundStyle(Color.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(item.amountText)
                    .font(.system(.caption2, design: .rounded, weight: .medium))
                    .foregroundStyle(Color.inkSoft)
                    .monospacedDigit()
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity)
            .background(isSelected ? Color.olive.opacity(0.12) : Color.card,
                        in: RoundedRectangle(cornerRadius: Theme.tileRadius + 4, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.tileRadius + 4, style: .continuous)
                    .strokeBorder(isSelected ? Color.olive.opacity(0.7) : Color.rule, lineWidth: isSelected ? 1.5 : 0.5)
            )
            .contentShape(RoundedRectangle(cornerRadius: Theme.tileRadius + 4, style: .continuous))
        }
        .buttonStyle(PressableCardStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(item.displayName), \(item.amountText)")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("starter_\(Illustration.slug(item.name))")
    }
}

// MARK: - (d) Reminders

struct OnboardingRemindersPage: View {
    @State private var ring = 0

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                bell
                    .padding(.top, 24)
                    .staggeredAppear(0)
                OnboardingHeader(
                    eyebrow: String(localized: "İsteğe bağlı"),
                    title: String(localized: "Hiçbir şey çöpe gitmesin"),
                    message: String(localized: "Dolabında uzun süredir bekleyen taze ürünler olduğunda akşamüstü kısa bir hatırlatma gönderelim. Ne zaman ve hangi bildirimlerin geleceğini Profil'den seçebilirsin.")
                )
                .staggeredAppear(1)
                VStack(alignment: .leading, spacing: 12) {
                    point("leaf.fill", tint: .olive, text: String(localized: "Bekleyen sebze ve süt ürünleri için “Bunları bitirelim”"))
                    point("clock.fill", tint: .saffron, text: String(localized: "Günde en fazla bir bildirim, reklam yok"))
                    point("hand.raised.fill", tint: .plum, text: String(localized: "İzni istediğin an kapatabilirsin"))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .staggeredAppear(2)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 12)
        }
        .scrollBounceBehavior(.basedOnSize)
        .onAppear { ring += 1 }
    }

    private var bell: some View {
        ZStack {
            Circle()
                .fill(LinearGradient(colors: [Color.saffron.opacity(0.3), Color.tomato.opacity(0.14)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 150, height: 150)
            Circle()
                .fill(Color.card)
                .frame(width: 104, height: 104)
                .softShadow()
            Image(systemName: "bell.badge.fill")
                .font(.system(size: 44, weight: .semibold))
                .foregroundStyle(Color.tomato, Color.saffron)
                .symbolEffect(.bounce, value: ring)
        }
        .accessibilityHidden(true)
    }

    private func point(_ symbol: String, tint: Color, text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 30, height: 30)
                .background(Circle().fill(tint.opacity(0.14)))
                .accessibilityHidden(true)
            Text(text)
                .font(.system(.subheadline, design: .rounded, weight: .medium))
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
