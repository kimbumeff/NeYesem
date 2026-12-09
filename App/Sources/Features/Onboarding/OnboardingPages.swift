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
            Kicker(eyebrow)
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

/// "1  Dolabını saniyeler içinde doldur": Archivo numeral + text; numeral on top at AX sizes.
private struct OnboardingNumberedLine: View {
    let number: Int
    let text: String

    var body: some View {
        AdaptiveStack(verticalAlignment: .firstTextBaseline, spacing: Space.s3) {
            Text(verbatim: "\(number)")
                .typeStyle(.numeralM)
                .foregroundStyle(Color.inkSoft)
                .accessibilityHidden(true)
            Text(text)
                .typeStyle(.body)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Numbered lines separated by hairlines.
private struct OnboardingNumberedList: View {
    let lines: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                OnboardingNumberedLine(number: index + 1, text: line)
                    .padding(.vertical, Space.s3)
                Rule(.hair)
            }
        }
    }
}

/// Selectable word (allergy / diet): selected = `ink` semibold, underlined, trailing ✓.
private struct OnboardingWordToggle: View {
    let title: String
    let isSelected: Bool
    let identifier: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Space.s1) {
                Text(title)
                    .typeStyle(isSelected ? .rowTitle : .body)
                    .underline(isSelected, color: Color.ink)
                    .foregroundStyle(isSelected ? Color.ink : Color.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                if isSelected {
                    Image(systemName: "checkmark")
                        .imageScale(.small)
                        .fontWeight(.semibold)
                        .foregroundStyle(Color.ink)
                        .accessibilityHidden(true)
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, minHeight: Theme.minHit, alignment: .leading)
        }
        .buttonStyle(PressableRowStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(identifier)
    }
}

/// Edge-to-edge row of three plates (the "sofra" until the photo set lands). The middle plate is
/// centred; the outer ones are cut by the screen edges.
private struct OnboardingTableScene: View {
    let assets: [(name: String, title: String)]

    static let maxPlate: CGFloat = 220

    /// Three plates side by side inside the screen margins: the row must never be wider than the
    /// screen, or it pushes the whole onboarding (and its top bar) off-screen.
    static func plateSize(for width: CGFloat, count: Int) -> CGFloat {
        let plates = CGFloat(max(count, 1))
        let gaps = Space.s3 * (plates - 1)
        let available = width - 2 * Theme.screenMargin - gaps
        return max(0, min(available / plates, maxPlate))
    }

    var body: some View {
        HStack(spacing: Space.s3) {
            ForEach(Array(assets.enumerated()), id: \.offset) { _, asset in
                PlateImage(assetName: asset.name, title: asset.title, size: .hero)
                    .containerRelativeFrame(.horizontal) { width, _ in
                        OnboardingTableScene.plateSize(for: width, count: assets.count)
                    }
            }
        }
        .frame(maxWidth: .infinity)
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
            VStack(alignment: .leading, spacing: Space.s8) {
                OnboardingTableScene(assets: Self.scene)
                    .padding(.top, Space.s2)
                OnboardingHeader(
                    eyebrow: String(localized: "Ne Yesem?'e hoş geldin"),
                    title: String(localized: "Dolabındakilerle ne pişireceğini bul"),
                    message: String(localized: "Evdeki malzemeleri ekle, hemen yapabileceğin tarifleri görelim. Eksik bir şey varsa tek dokunuşla alışveriş listene ekleriz.")
                )
                OnboardingNumberedList(lines: [
                    String(localized: "Dolabını saniyeler içinde doldur"),
                    String(localized: "Elindekilerle yapabileceğin tarifler"),
                    String(localized: "Eksikler reyon reyon alışveriş listende"),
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
            repeating: GridItem(.flexible(), spacing: Space.s4, alignment: .leading),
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
                    eyebrow: String(localized: "Sana göre tarifler"),
                    title: String(localized: "Neye dikkat edelim?"),
                    message: String(localized: "Alerjilerini seçersen bu malzemeleri içeren tarifleri sana hiç göstermeyiz. İstediğin zaman Profil'den değiştirebilirsin.")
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
            SectionHeader(String(localized: "Alerjiler"), count: store.preferences.allergies.count)
            LazyVGrid(columns: columns, alignment: .leading, spacing: 0) {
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
            SectionHeader(String(localized: "Beslenme tarzı"), variant: .inline)
            Rule(.hair)
            LazyVGrid(columns: columns, alignment: .leading, spacing: 0) {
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
    private var toggleAllTitle: String { allSelected ? String(localized: "Temizle") : String(localized: "Hepsini seç") }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.s5) {
                OnboardingHeader(
                    eyebrow: String(localized: "Hızlı başlangıç"),
                    title: String(localized: "Dolabını hızlıca doldur"),
                    message: String(localized: "Evde olanlara dokun, hepsini tek seferde dolabına ekleyelim. Miktarları sonra Dolabım'dan ayarlayabilirsin.")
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
                Text(item.displayName)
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
        .accessibilityLabel("\(item.displayName), \(item.amountText)")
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
                    eyebrow: String(localized: "İsteğe bağlı"),
                    title: String(localized: "Hiçbir şey çöpe gitmesin"),
                    message: String(localized: "Dolabında uzun süredir bekleyen taze ürünler olduğunda akşamüstü kısa bir hatırlatma gönderelim. Ne zaman ve hangi bildirimlerin geleceğini Profil'den seçebilirsin.")
                )
                OnboardingNumberedList(lines: [
                    String(localized: "Bekleyen sebze ve süt ürünleri için “Bunları bitirelim”"),
                    String(localized: "Günde en fazla bir bildirim, reklam yok"),
                    String(localized: "İzni istediğin an kapatabilirsin"),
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
