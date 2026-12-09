import NeYesemCore
import SwiftUI

/// Profil (docs/design/screens/profile.md): a ruled paper list, not a grouped `Form`. Section
/// heads are kicker rows (`Rule.section` + KICKER), rows carry no icons, allergies are underlined
/// words. `List` stays the container so the system swipe-to-delete and the Premium section
/// (`PremiumStatusView`, a `Section`) keep working.
struct ProfileView: View {
    @Environment(KitchenStore.self) private var store
    @Environment(AppSettings.self) private var settings
    @Environment(RemoteFlags.self) private var flags
    @Environment(\.dismiss) private var dismiss
    @State private var newDisliked = ""
    @FocusState private var isDislikedFocused: Bool

    var body: some View {
        NavigationStack {
            List {
                AccountSection()

                PremiumStatusView()
                    .profileRow()

                allergiesSection
                dislikedSection
                librarySection
                homeSection

                Section {
                    InviteFriendsCard()
                        .profileRow()
                }

                privacySection
                aboutSection
            }
            .listStyle(.plain)
            .environment(\.defaultMinListRowHeight, Theme.minRowHeight)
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

    // MARK: Allergies

    private var allergiesSection: some View {
        Section {
            ProfileSectionHead(title: String(localized: "Alerjilerim"), trailing: allergyCountText)
                .accessibilityIdentifier("profile_allergies_header")
                .profileRow(separator: false)
            AllergenPicker(
                selection: store.preferences.allergies,
                onToggle: { allergen in
                    store.setAllergy(allergen, enabled: !store.preferences.allergies.contains(allergen))
                }
            )
            .profileRow(separator: false)
            ProfileFootnote(text: String(localized: "Seçtiğin alerjenleri içeren tarifler gösterilmez. Bu kontrol malzeme listesine göre yapılır; etiketleri yine de kontrol et. Alerji seçimin sağlık bilgisi sayılabilir; yalnızca tarifleri filtrelemek için kullanılır, giriş yaptıysan hesabınla eşitlenir ve istediğin an kaldırabilirsin. Seçim yaparak bu kullanıma açık rıza vermiş olursun."))
                .profileRow(separator: false)
        }
    }

    private var dislikedSection: some View {
        Section {
            ProfileSectionHead(title: String(localized: "Sevmediğim malzemeler"))
                .profileRow(separator: false)
            ForEach(store.preferences.dislikedIngredients, id: \.self) { name in
                Text(verbatim: TextNormalizer.capitalizedTurkish(name))
                    .typeStyle(.body)
                    .foregroundStyle(Color.ink)
                    .profileRow()
            }
            .onDelete { offsets in
                offsets.map { store.preferences.dislikedIngredients[$0] }.forEach(store.removeDisliked)
            }
            HStack(spacing: Space.s2) {
                TextField("Ör. patlıcan", text: $newDisliked)
                    .typeStyle(.body)
                    .focused($isDislikedFocused)
                    .onSubmit(addDisliked)
                    .folioField(isFocused: isDislikedFocused)
                Button("Ekle", action: addDisliked)
                    .buttonStyle(TextButtonStyle())
                    .disabled(newDisliked.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(.vertical, Space.s2)
            .profileRow(separator: false)
            ProfileFootnote(text: String(localized: "Tarifler ekranındaki filtreden \"Sevmediklerimi çıkar\" seçeneğiyle gizleyebilirsin."))
                .profileRow(separator: false)
        }
    }

    // MARK: Links

    private var librarySection: some View {
        Section {
            ProfileSectionHead(title: String(localized: "Tarif defterim"))
                .profileRow(separator: false)
            NavigationLink {
                FavoritesView()
            } label: {
                ProfileLinkText(title: String(localized: "Favorilerim ve koleksiyonlar"))
            }
            .accessibilityIdentifier("profile_library")
            .profileRow()
            NavigationLink {
                CookHistoryView()
            } label: {
                ProfileLinkText(title: String(localized: "Pişirdiklerim"))
            }
            .accessibilityIdentifier("profile_cook_history")
            .profileRow()
            NavigationLink {
                RecipeImportView()
            } label: {
                ProfileLinkText(title: String(localized: "Linkten tarif ekle"))
            }
            .accessibilityIdentifier("profile_recipe_import")
            .profileRow()
            NavigationLink {
                DishAnalysisView()
            } label: {
                ProfileLinkText(title: String(localized: "Tabağımı analiz et"))
            }
            .accessibilityIdentifier("profile_dish_analysis")
            .profileRow()
            NavigationLink {
                KitchenGuideHub(remoteJSON: flags.curatedCollectionsJSON)
            } label: {
                ProfileLinkText(title: String(localized: "Mutfak rehberi"))
            }
            .accessibilityIdentifier("profile_kitchen_guide")
            .profileRow()
        }
    }

    private var homeSection: some View {
        Section {
            ProfileSectionHead(title: String(localized: "Evim"))
                .profileRow(separator: false)
            NavigationLink {
                HouseholdView()
            } label: {
                ProfileLinkText(title: String(localized: "Evim"))
            }
            .accessibilityIdentifier("profile_household")
            .profileRow()
            NavigationLink {
                ReminderSettingsView()
            } label: {
                ProfileLinkText(title: String(localized: "Bildirimler"))
            }
            .accessibilityIdentifier("profile_reminders")
            .profileRow()
            EngagementNotificationToggle()
                .profileRow()
        }
    }

    // MARK: Privacy, about

    private var privacySection: some View {
        Section {
            ProfileSectionHead(title: String(localized: "Gizlilik"))
                .profileRow(separator: false)
            FolioToggleRow(
                String(localized: "Anonim kullanım verileri ve çökme raporları"),
                isOn: Binding(
                    get: { settings.analyticsEnabled },
                    set: { settings.analyticsEnabled = $0 }
                )
            )
            .accessibilityIdentifier("profile_analytics_toggle")
            .profileRow(separator: false)
            ProfileFootnote(text: String(localized: "Uygulamayı iyileştirmek için anonim kullanım istatistikleri ve çökme raporları toplarız. Kişisel bilgi, dolap içeriği veya alerji bilgisi gönderilmez. Kapatırsan analiz hemen, çökme raporları en geç bir sonraki açılışta durur."))
                .profileRow(separator: false)
        }
    }

    /// Footnote links and version (profile.md ⑦).
    private var aboutSection: some View {
        Section {
            ProfileSectionHead(title: String(localized: "Hakkında"))
                .profileRow(separator: false)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Space.s4) { legalLinks }
                VStack(alignment: .leading, spacing: 0) { legalLinks }
            }
            .profileRow(separator: false)
            VStack(alignment: .leading, spacing: Space.s1) {
                HStack(spacing: Space.s1) {
                    Text("Sürüm")
                    Text(verbatim: Bundle.main.appVersion)
                        .monospacedDigit()
                }
                .accessibilityElement(children: .combine)
                // Font acknowledgement (App/Resources/Fonts/OFL.txt).
                Text("Archivo yazı tipi: SIL Open Font License 1.1")
                    .fixedSize(horizontal: false, vertical: true)
            }
            .typeStyle(.footnote)
            .foregroundStyle(Color.inkSoft)
            .padding(.bottom, Space.s6)
            .profileRow(separator: false)
        }
    }

    @ViewBuilder
    private var legalLinks: some View {
        Link("Gizlilik Politikası", destination: PremiumConfig.privacyURL)
            .buttonStyle(TextButtonStyle())
        Link("Kullanım Koşulları", destination: PremiumConfig.termsURL)
            .buttonStyle(TextButtonStyle())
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

// MARK: - Ruled list pieces (shared with AccountSection)

extension View {
    /// Plain-list row on paper: screen-margin insets, `rule` separator (or none).
    func profileRow(separator: Bool = true) -> some View {
        listRowBackground(Color.paper)
            .listRowInsets(EdgeInsets(top: 0, leading: Theme.screenMargin, bottom: 0, trailing: Theme.screenMargin))
            .listRowSeparator(separator ? .visible : .hidden)
            .listRowSeparatorTint(Color.rule)
    }
}

/// Section head inside the list: `Rule.section` + kicker, optional trailing meta (count).
struct ProfileSectionHead: View {
    let title: String
    var trailing: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            Rule(.section)
            HStack(alignment: .firstTextBaseline, spacing: Space.s2) {
                Kicker(title)
                Spacer(minLength: Space.s2)
                if let trailing {
                    Text(verbatim: trailing)
                        .typeStyle(.meta)
                        .monospacedDigit()
                        .foregroundStyle(Color.inkSoft)
                        .countTransition(value: trailing)
                }
            }
        }
        .padding(.top, Space.s8)
        .padding(.bottom, Space.s1)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// `footnote` explanation under a block.
struct ProfileFootnote: View {
    let text: String

    var body: some View {
        Text(verbatim: text)
            .typeStyle(.footnote)
            .foregroundStyle(Color.inkSoft)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, Space.s2)
    }
}

/// Icon-less link title (the list draws the disclosure chevron).
private struct ProfileLinkText: View {
    let title: String

    var body: some View {
        Text(verbatim: title)
            .typeStyle(.body)
            .foregroundStyle(Color.ink)
            .padding(.vertical, Theme.rowPadding)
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

/// Allergens as underlined word rows grouped under small kickers (profile.md ③). Selected words
/// are `ink`, underlined, with a check (not coral). Wraps; one word per line at AX sizes.
/// Selection lives in `KitchenStore`; this view only reports taps.
private struct AllergenPicker: View {
    let selection: Set<Allergen>
    let onToggle: (Allergen) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            ForEach(AllergenGroup.allCases, id: \.self) { group in
                VStack(alignment: .leading, spacing: 0) {
                    Kicker(group.title)
                        .accessibilityAddTraits(.isHeader)
                    ChefFlowLayout(spacing: Space.s4) {
                        ForEach(group.members, id: \.self) { allergen in
                            AllergenWord(
                                allergen: allergen,
                                isSelected: selection.contains(allergen),
                                action: { onToggle(allergen) }
                            )
                        }
                    }
                }
            }
        }
        .padding(.vertical, Space.s2)
        .sensoryFeedback(.selection, trigger: selection)
    }
}

private struct AllergenWord: View {
    let allergen: Allergen
    let isSelected: Bool
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            HStack(spacing: Space.s1) {
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color.raised)
                }
                Text(verbatim: allergen.displayName.localizedKey)
                    .typeStyle(.callout)
                    .foregroundStyle(isSelected ? Color.raised : Color.ink)
            }
            .padding(.horizontal, Space.s3)
            .padding(.vertical, Space.s2)
            .background(Capsule().fill(isSelected ? Color.accent : Color.raised))
            .overlay(Capsule().strokeBorder(isSelected ? Color.clear : Color.rule, lineWidth: 1))
            .fixedSize()
            .frame(minHeight: Theme.minHit)
            .contentShape(Rectangle())
        }
        // Several buttons share one list row: a custom style keeps taps on the tapped word only.
        .buttonStyle(PressableRowStyle())
        .animation(Motion.state.animation(reduceMotion: reduceMotion), value: isSelected)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: allergen.displayName.localizedKey))
        .accessibilityHint(Text(verbatim: allergen.hint))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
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
/// build here until it gets a group and a hint.
private extension Allergen {
    var group: AllergenGroup {
        switch self {
        case .gluten, .sut, .yumurta, .soya: return .common
        case .yerfistigi, .kuruyemis, .susam, .hardal, .acibakla: return .nutsAndSeeds
        case .balik, .kabuklu, .yumusakca: return .seafood
        case .kereviz, .sulfit: return .other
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
