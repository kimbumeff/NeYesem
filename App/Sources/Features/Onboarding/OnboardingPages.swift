import NeYesemCore
import SwiftUI

// Onboarding pages (docs/design/screens/onboarding.md): left-aligned text on paper, plates as the
// only picture, numbered lines instead of icon bullets, word toggles instead of capsules.

// MARK: - Shared layout

/// Kicker + Archivo display title + New York message at the top of every page.
private struct OnboardingHeader: View {
    let eyebrow: String
    let title: String
    let message: String

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            Kicker(eyebrow, color: .cobalt)
            Text(title)
                .typeStyle(.display)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(message)
                .typeStyle(.reading)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// "1  Dolabını saniyeler içinde doldur": tomato number disc + text; disc on top at AX sizes.
private struct OnboardingNumberedLine: View {
    let number: Int
    let text: String

    @ScaledMetric(relativeTo: .body) private var disc: CGFloat = 30

    var body: some View {
        AdaptiveStack(verticalAlignment: .center, spacing: Space.s3) {
            Text(verbatim: "\(number)")
                .typeStyle(.numeralS)
                .foregroundStyle(Color.accent)
                .frame(minWidth: disc, minHeight: disc)
                .background(Circle().fill(Color.accent.opacity(0.12)))
                .accessibilityHidden(true)
            Text(text)
                .typeStyle(.body)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Numbered lines on one card, hairlines between.
private struct OnboardingNumberedList: View {
    let lines: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                OnboardingNumberedLine(number: index + 1, text: line)
                    .padding(.vertical, Space.s3)
                if index < lines.count - 1 {
                    Rule(.hair)
                }
            }
        }
        .padding(.horizontal, Space.s4)
        .cardSurface()
    }
}

/// Selectable allergy / diet: a full-width `SelectableChip` in the two-column grid.
private struct OnboardingWordToggle: View {
    let title: String
    let isSelected: Bool
    let identifier: String
    let action: () -> Void

    var body: some View {
        SelectableChip(title: title, isSelected: isSelected, fill: true, action: action)
            .accessibilityIdentifier(identifier)
    }
}

/// Warm linen under the welcome plates, with room for the larger centre dish.
private struct OnboardingTableScene: View {
    let assets: [(name: String, title: String)]

    static let maxPlate: CGFloat = 220

    /// Three plates side by side inside the screen margins: the row must never be wider than the
    /// screen, or it pushes the whole onboarding (and its top bar) off-screen.
    static func plateSize(for width: CGFloat, count: Int) -> CGFloat {
        let plates = CGFloat(max(count, 1))
        let gaps = Space.s3 * (plates - 1)
        let available = width - 2 * (Theme.screenMargin + Space.s3) - gaps
        return max(0, min(available / plates, maxPlate))
    }

    var body: some View {
        HStack(spacing: Space.s3) {
            ForEach(Array(assets.enumerated()), id: \.offset) { index, asset in
                PlateImage(assetName: asset.name, title: asset.title, size: .hero)
                    .containerRelativeFrame(.horizontal) { width, _ in
                        OnboardingTableScene.plateSize(for: width, count: assets.count)
                    }
                    .scaleEffect(index == 1 ? 1.06 : 0.94)
            }
        }
        .padding(.vertical, Space.s3)
        .frame(maxWidth: .infinity)
        .background { KitchenLinen() }
        .clipShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .accessibilityHidden(true)
    }
}

// MARK: - (a) Welcome

struct OnboardingWelcomePage: View {
    private static let scene: [(name: String, title: String)] = [
        ("recipe-mercimek-corbasi", "Mercimek"),
        ("recipe-menemen", "Menemen"),
        ("recipe-domatesli-makarna", "Makarna"),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.s5) {
                // First thing on first launch: the app's language, independent of the phone.
                LanguagePicker()
                    .padding(.top, Space.s2)
                OnboardingTableScene(assets: Self.scene)
                OnboardingHeader(
                    eyebrow: String(appLocalized: "Ne Yesem?'e hoş geldin"),
                    title: String(appLocalized: "Dolabındakilerle ne pişireceğini bul"),
                    message: String(appLocalized: "Evdeki malzemeleri ekle, hemen yapabileceğin tarifleri görelim. Eksik bir şey varsa tek dokunuşla alışveriş listene ekleriz.")
                )
                OnboardingNumberedList(lines: [
                    String(appLocalized: "Dolabını saniyeler içinde doldur"),
                    String(appLocalized: "Elindekilerle yapabileceğin tarifler"),
                    String(appLocalized: "Eksikler reyon reyon alışveriş listende"),
                ])
            }
            .screenMargin()
            .padding(.bottom, Space.s3)
        }
        .scrollBounceBehavior(.basedOnSize)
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

    /// Two columns of words; one at accessibility text sizes.
    private var columns: [GridItem] {
        Array(
            repeating: GridItem(.flexible(), spacing: Space.s2, alignment: .leading),
            count: dynamicTypeSize.isAccessibilitySize ? 1 : 2
        )
    }

    private var selectedDiets: Set<DietaryTag> {
        Set(dietTagsRaw.split(separator: ",").compactMap { DietaryTag(rawValue: String($0)) })
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.s8) {
                OnboardingHeader(
                    eyebrow: String(appLocalized: "Sana göre tarifler"),
                    title: String(appLocalized: "Neye dikkat edelim?"),
                    message: String(appLocalized: "Alerjilerini seçersen bu malzemeleri içeren tarifleri sana hiç göstermeyiz. İstediğin zaman Profil'den değiştirebilirsin.")
                )
                allergySection
                dietSection
            }
            .screenMargin()
            .padding(.vertical, Space.s3)
        }
        .scrollBounceBehavior(.basedOnSize)
        .sensoryFeedback(.selection, trigger: store.preferences.allergies)
        .sensoryFeedback(.selection, trigger: dietTagsRaw)
    }

    private var allergySection: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            SectionHeader(String(appLocalized: "Alerjiler"), count: store.preferences.allergies.count)
            LazyVGrid(columns: columns, alignment: .leading, spacing: Space.s2) {
                ForEach(Allergen.allCases, id: \.self) { allergen in
                    OnboardingWordToggle(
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
    }

    private var dietSection: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            SectionHeader(String(appLocalized: "Beslenme tarzı"), variant: .inline)
            LazyVGrid(columns: columns, alignment: .leading, spacing: Space.s2) {
                ForEach(Self.diets, id: \.self) { diet in
                    OnboardingWordToggle(
                        title: diet.displayName.localizedKey,
                        isSelected: selectedDiets.contains(diet),
                        identifier: "onboarding_diet_\(diet.rawValue)",
                        action: { toggle(diet) }
                    )
                }
            }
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(selection: Binding<Set<String>>) {
        _selection = selection
    }

    /// 96pt columns at the default text size (3 on SE); wider as Dynamic Type grows.
    @ScaledMetric(relativeTo: .footnote) private var tileMinimumWidth: CGFloat = 96
    private var columns: [GridItem] {
        [GridItem(.adaptive(minimum: tileMinimumWidth), spacing: Space.s3, alignment: .top)]
    }
    private var allSelected: Bool { selection.count == StarterPack.items.count }
    private var toggleAllTitle: String { allSelected ? String(appLocalized: "Temizle") : String(appLocalized: "Hepsini seç") }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.s5) {
                OnboardingHeader(
                    eyebrow: String(appLocalized: "Hızlı başlangıç"),
                    title: String(appLocalized: "Dolabını hızlıca doldur"),
                    message: String(appLocalized: "Evde olanlara dokun, hepsini tek seferde dolabına ekleyelim. Miktarları sonra Dolabım'dan ayarlayabilirsin.")
                )

                VStack(alignment: .leading, spacing: 0) {
                    Rule(.section)
                    HStack(alignment: .firstTextBaseline, spacing: Space.s2) {
                        Text("\(selection.count) ürün seçili")
                            .typeStyle(.meta)
                            .foregroundStyle(Color.inkSoft)
                            .countTransition(value: selection.count)
                        Spacer(minLength: Space.s2)
                        Button(toggleAllTitle) {
                            withAnimation(Motion.state.animation(reduceMotion: reduceMotion)) {
                                selection = allSelected ? [] : Set(StarterPack.items.map(\.name))
                            }
                        }
                        .buttonStyle(TextButtonStyle())
                        .accessibilityIdentifier("starter_toggle_all")
                    }
                }

                LazyVGrid(columns: columns, spacing: Space.s5) {
                    ForEach(StarterPack.items) { item in
                        OnboardingStarterTile(item: item, isSelected: selection.contains(item.name)) {
                            toggle(item)
                        }
                    }
                }
            }
            .screenMargin()
            .padding(.vertical, Space.s3)
        }
        .scrollBounceBehavior(.basedOnSize)
        .sensoryFeedback(.selection, trigger: selection)
    }

    private func toggle(_ item: StarterItem) {
        withAnimation(Motion.state.animation(reduceMotion: reduceMotion)) {
            if selection.contains(item.name) {
                selection.remove(item.name)
            } else {
                selection.insert(item.name)
            }
        }
    }
}

/// Staple on paper: ingredient plate, name and the amount that will be added. Selected = `ink`
/// ring around the plate + check.
private struct OnboardingStarterTile: View {
    let item: StarterItem
    let isSelected: Bool
    let action: () -> Void

    static let ringWidth: CGFloat = 2

    var body: some View {
        Button(action: action) {
            VStack(spacing: Space.s1) {
                PlateImage(ingredient: item.name, size: .s)
                    .padding(Space.s1)
                    .overlay {
                        if isSelected {
                            Circle()
                                .strokeBorder(Color.olive, lineWidth: OnboardingStarterTile.ringWidth)
                        }
                    }
                    .overlay(alignment: .topTrailing) {
                        if isSelected {
                            CheckCircle(isChecked: true)
                                .offset(x: Space.s1, y: -Space.s1)
                        }
                    }
                Text(IngredientNames.displayStored(item.displayName))
                    .typeStyle(.meta)
                    .foregroundStyle(Color.ink)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                Text(item.amountText)
                    .typeStyle(.numeralS)
                    .foregroundStyle(Color.inkSoft)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, Space.s1)
        }
        .buttonStyle(PressableRowStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(IngredientNames.displayStored(item.displayName)), \(item.amountText)")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("starter_\(Illustration.slug(item.name))")
    }
}

// MARK: - (d) Reminders

struct OnboardingRemindersPage: View {
    static let plateFraction: CGFloat = 0.36
    static let maxPlate: CGFloat = 220

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.s8) {
                produce
                    .padding(.top, Space.s4)
                OnboardingHeader(
                    eyebrow: String(appLocalized: "İsteğe bağlı"),
                    title: String(appLocalized: "Hiçbir şey çöpe gitmesin"),
                    message: String(appLocalized: "Dolabında uzun süredir bekleyen taze ürünler olduğunda akşamüstü kısa bir hatırlatma gönderelim. Ne zaman ve hangi bildirimlerin geleceğini Profil'den seçebilirsin.")
                )
                OnboardingNumberedList(lines: [
                    String(appLocalized: "Bekleyen sebze ve süt ürünleri için “Bunları bitirelim”"),
                    String(appLocalized: "Günde en fazla bir bildirim, reklam yok"),
                    String(appLocalized: "İzni istediğin an kapatabilirsin"),
                ])
            }
            .screenMargin()
            .padding(.bottom, Space.s3)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    /// A yogurt bowl and a tomato on the counter, the tomato bleeding off the trailing edge.
    private var produce: some View {
        HStack(alignment: .bottom, spacing: Space.s3) {
            plate("ing-yogurt", title: "Yoğurt", scale: 0.8)
            plate("ing-domates", title: "Domates", scale: 1)
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
        .padding(.trailing, -Space.s12)
        .accessibilityHidden(true)
    }

    private func plate(_ asset: String, title: String, scale: CGFloat) -> some View {
        PlateImage(assetName: asset, title: title, size: .hero)
            .containerRelativeFrame(.horizontal) { width, _ in
                min(width * OnboardingRemindersPage.plateFraction, OnboardingRemindersPage.maxPlate) * scale
            }
    }
}
