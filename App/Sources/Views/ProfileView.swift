import NeYesemCore
import SwiftUI

struct ProfileView: View {
    @Environment(KitchenStore.self) private var store
    @Environment(AppSettings.self) private var settings
    @Environment(RemoteFlags.self) private var flags
    @Environment(\.dismiss) private var dismiss
    @State private var newDisliked = ""

    var body: some View {
        NavigationStack {
            Form {
                AccountSection()

                PremiumStatusView()

                Section {
                    AllergenPicker(
                        selection: store.preferences.allergies,
                        onToggle: { allergen in
                            store.setAllergy(allergen, enabled: !store.preferences.allergies.contains(allergen))
                        }
                    )
                    .listRowInsets(EdgeInsets(top: 12, leading: 12, bottom: 14, trailing: 12))
                } header: {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Alerjilerim")
                        Spacer()
                        Text(allergyCountText)
                            .monospacedDigit()
                            .foregroundStyle(store.preferences.allergies.isEmpty ? Color.inkSoft : Color.tomato)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("profile_allergies_header")
                } footer: {
                    Text("Seçtiğin alerjenleri içeren tarifler gösterilmez. Bu kontrol malzeme listesine göre yapılır; etiketleri yine de kontrol et. Alerji seçimin sağlık bilgisi sayılabilir; yalnızca tarifleri filtrelemek için kullanılır, giriş yaptıysan hesabınla eşitlenir ve istediğin an kaldırabilirsin. Seçim yaparak bu kullanıma açık rıza vermiş olursun.")
                }

                Section {
                    ForEach(store.preferences.dislikedIngredients, id: \.self) { name in
                        Text(TextNormalizer.capitalizedTurkish(name))
                    }
                    .onDelete { offsets in
                        offsets.map { store.preferences.dislikedIngredients[$0] }.forEach(store.removeDisliked)
                    }
                    HStack {
                        TextField("Ör. patlıcan", text: $newDisliked)
                            .onSubmit(addDisliked)
                        Button("Ekle", action: addDisliked)
                            .disabled(newDisliked.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                } header: {
                    Text("Sevmediğim malzemeler")
                } footer: {
                    Text("Tarifler ekranındaki filtreden \"Sevmediklerimi çıkar\" seçeneğiyle gizleyebilirsin.")
                }

                Section {
                    NavigationLink {
                        FavoritesView()
                    } label: {
                        Label("Favorilerim ve koleksiyonlar", systemImage: "heart.text.square")
                    }
                    .accessibilityIdentifier("profile_library")
                    NavigationLink {
                        CookHistoryView()
                    } label: {
                        Label("Pişirdiklerim", systemImage: "frying.pan")
                    }
                    .accessibilityIdentifier("profile_cook_history")
                    NavigationLink {
                        RecipeImportView()
                    } label: {
                        Label("Linkten tarif ekle", systemImage: "square.and.arrow.down")
                    }
                    .accessibilityIdentifier("profile_recipe_import")
                    NavigationLink {
                        DishAnalysisView()
                    } label: {
                        Label("Tabağımı analiz et", systemImage: "chart.pie")
                    }
                    .accessibilityIdentifier("profile_dish_analysis")
                    NavigationLink {
                        KitchenGuideHub(remoteJSON: flags.curatedCollectionsJSON)
                    } label: {
                        Label("Mutfak rehberi", systemImage: "book.pages")
                    }
                    .accessibilityIdentifier("profile_kitchen_guide")
                } header: {
                    Text("Tarif defterim")
                }

                Section {
                    NavigationLink {
                        HouseholdView()
                    } label: {
                        Label("Evim", systemImage: "house")
                    }
                    .accessibilityIdentifier("profile_household")
                    NavigationLink {
                        ReminderSettingsView()
                    } label: {
                        Label("Bildirimler", systemImage: "bell")
                    }
                    .accessibilityIdentifier("profile_reminders")
                    EngagementNotificationToggle()
                }

                Section {
                    InviteFriendsCard()
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }

                Section {
                    Toggle(isOn: Binding(
                        get: { settings.analyticsEnabled },
                        set: { settings.analyticsEnabled = $0 }
                    )) {
                        Label("Anonim kullanım verileri ve çökme raporları", systemImage: "chart.bar.xaxis")
                    }
                    .tint(Color.olive)
                    .accessibilityIdentifier("profile_analytics_toggle")
                } header: {
                    Text("Gizlilik")
                } footer: {
                    Text("Uygulamayı iyileştirmek için anonim kullanım istatistikleri ve çökme raporları toplarız. Kişisel bilgi, dolap içeriği veya alerji bilgisi gönderilmez. Kapatırsan analiz hemen, çökme raporları en geç bir sonraki açılışta durur.")
                }

                Section("Hakkında") {
                    LabeledContent("Sürüm", value: Bundle.main.appVersion)
                    Link(destination: PremiumConfig.privacyURL) {
                        Label("Gizlilik Politikası", systemImage: "hand.raised")
                    }
                    Link(destination: PremiumConfig.termsURL) {
                        Label("Kullanım Koşulları", systemImage: "doc.text")
                    }
                }
            }
            .readableContentWidth()
            .paperBackground()
            .navigationTitle("Profil")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Bitti") { dismiss() }
                }
            }
        }
    }

    private var allergyCountText: String {
        let count = store.preferences.allergies.count
        return count == 0
            ? String(localized: "Seçilmedi")
            : String(localized: "\(count) / \(Allergen.allCases.count) seçili")
    }

    private func addDisliked() {
        store.addDisliked(newDisliked)
        newDisliked = ""
    }
}

extension Bundle {
    var appVersion: String {
        let version = infoDictionary?["CFBundleShortVersionString"] as? String ?? "-"
        let build = infoDictionary?["CFBundleVersion"] as? String ?? "-"
        return "\(version) (\(build))"
    }
}

// MARK: - Allergen picker

/// Grouped grid of selectable allergen chips (emoji, name, short examples).
/// Selection lives in `KitchenStore`; this view only reports taps.
private struct AllergenPicker: View {
    let selection: Set<Allergen>
    let onToggle: (Allergen) -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Two columns; one at accessibility text sizes so names and hints are not squeezed.
    private var columns: [GridItem] {
        let count = dynamicTypeSize.isAccessibilitySize ? 1 : 2
        return Array(repeating: GridItem(.flexible(), spacing: 10, alignment: .top), count: count)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(AllergenGroup.allCases, id: \.self) { group in
                VStack(alignment: .leading, spacing: 8) {
                    Text(group.title)
                        .font(.eyebrow)
                        .foregroundStyle(Color.inkSoft)
                        .accessibilityAddTraits(.isHeader)
                    LazyVGrid(columns: columns, alignment: .leading, spacing: 10) {
                        ForEach(group.members, id: \.self) { allergen in
                            AllergenChip(
                                allergen: allergen,
                                isSelected: selection.contains(allergen),
                                action: { onToggle(allergen) }
                            )
                        }
                    }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
    }
}

private struct AllergenChip: View {
    let allergen: Allergen
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .center, spacing: 6) {
                    Text(allergen.emoji)
                        .font(.title3)
                        .accessibilityHidden(true)
                    Text(allergen.displayName.localizedKey)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.ink)
                        .lineLimit(2)
                        .minimumScaleFactor(0.85)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.body)
                        .foregroundStyle(isSelected ? Color.tomato : Color.inkSoft.opacity(0.5))
                        .accessibilityHidden(true)
                }
                Text(allergen.hint)
                    .font(.caption)
                    .foregroundStyle(Color.inkSoft)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(10)
            .frame(maxWidth: .infinity, minHeight: 78, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: Theme.tileRadius, style: .continuous)
                    .fill(isSelected ? Color.tomato.opacity(0.1) : Color.well)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.tileRadius, style: .continuous)
                    .strokeBorder(isSelected ? Color.tomato : Color.clear, lineWidth: 1.5)
            )
            .contentShape(RoundedRectangle(cornerRadius: Theme.tileRadius, style: .continuous))
        }
        // Several buttons share one Form row: a plain style keeps taps on the tapped chip only.
        .buttonStyle(.plain)
        .animation(.easeOut(duration: 0.15), value: isSelected)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(allergen.displayName.localizedKey)
        .accessibilityHint(allergen.hint)
        .accessibilityAddTraits(.isButton)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("allergy_\(allergen.rawValue)")
    }
}

private enum AllergenGroup: CaseIterable {
    case common, nutsAndSeeds, seafood, other

    var title: String {
        switch self {
        case .common: return String(localized: "TEMEL")
        case .nutsAndSeeds: return String(localized: "KURUYEMİŞ VE TOHUMLAR")
        case .seafood: return String(localized: "DENİZ ÜRÜNLERİ")
        case .other: return String(localized: "DİĞER")
        }
    }

    /// Members in display order; every allergen belongs to exactly one group (see `Allergen.group`).
    var members: [Allergen] {
        Allergen.allCases.filter { $0.group == self }
    }
}

/// Profile-only presentation of allergens. Exhaustive switches: a new `Allergen` case fails the
/// build here until it gets a group, an emoji and a hint.
private extension Allergen {
    var group: AllergenGroup {
        switch self {
        case .gluten, .sut, .yumurta, .soya: return .common
        case .yerfistigi, .kuruyemis, .susam, .hardal, .acibakla: return .nutsAndSeeds
        case .balik, .kabuklu, .yumusakca: return .seafood
        case .kereviz, .sulfit: return .other
        }
    }

    var emoji: String {
        switch self {
        case .gluten: return "🌾"
        case .sut: return "🥛"
        case .yumurta: return "🥚"
        case .soya: return "🫘"
        case .yerfistigi: return "🥜"
        case .kuruyemis: return "🌰"
        case .susam: return "🥯"
        case .hardal: return "🌭"
        case .acibakla: return "🫛"
        case .balik: return "🐟"
        case .kabuklu: return "🦐"
        case .yumusakca: return "🦑"
        case .kereviz: return "🥬"
        case .sulfit: return "🍷"
        }
    }

    /// Short examples of what the filter catches (mirrors `AllergyGuard` keywords).
    var hint: String {
        switch self {
        case .gluten: return String(localized: "Buğday, arpa, çavdar, yulaf; un, ekmek, makarna")
        case .sut: return String(localized: "Süt, yoğurt, peynir, tereyağı, krema")
        case .yumurta: return String(localized: "Yumurta, mayonez")
        case .soya: return String(localized: "Soya sosu, tofu, edamame")
        case .yerfistigi: return String(localized: "Yer fıstığı, fıstık ezmesi, fıstık yağı")
        case .kuruyemis: return String(localized: "Fındık, ceviz, badem, antep fıstığı; yer fıstığı da")
        case .susam: return String(localized: "Susam, tahin, simit")
        case .hardal: return String(localized: "Hardal, hardal tohumu, mayonez")
        case .acibakla: return String(localized: "Acı bakla (termiye), lupin unu")
        case .balik: return String(localized: "Somon, hamsi, ton balığı ve diğer balıklar")
        case .kabuklu: return String(localized: "Karides, yengeç, ıstakoz; midye, kalamar da")
        case .yumusakca: return String(localized: "Midye, kalamar, ahtapot, istiridye")
        case .kereviz: return String(localized: "Kereviz sapı ve kökü, bulyon")
        case .sulfit: return String(localized: "Şarap, sirke, kuru kayısı, limon sosu")
        }
    }
}
