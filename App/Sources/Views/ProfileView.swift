import NeYesemCore
import StoreKit
import SwiftUI

/// Profil (docs/design/screens/profile.md, v3): grouped cards on paper. Section heads are kickers
/// above each card, rows carry no icons, allergies are capsules. `List` stays the container so the
/// system swipe-to-delete and the Premium section (`PremiumStatusView`, a `Section`) keep working.
struct ProfileView: View {
    @Environment(SubscriptionStore.self) private var subscriptions
    @State private var isPaywallPresented = false
    @State private var isManagingSubscription = false
    @State private var managementReturns = 0
    @Environment(AIClient.self) private var ai
    @Environment(AccountService.self) private var account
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

                PremiumStatusView(
                    isPaywallPresented: $isPaywallPresented,
                    isManagingSubscription: $isManagingSubscription
                )
                .profileRow()

                allergiesSection
                dislikedSection
                librarySection
                homeSection

                Section {
                    InviteFriendsCard()
                        .profileRow()
                }

                languageSection
                privacySection
                aboutSection
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .environment(\.defaultMinListRowHeight, Theme.minRowHeight)
            .readableContentWidth()
            .paperBackground()
            // A scrolled-off List row can be recycled before the visible upgrade button is tapped.
            // Keep presentation on the list itself, including after Premium changes its contents.
            .sheet(isPresented: $isPaywallPresented) {
                PaywallView(source: "profile")
            }
            .manageSubscriptionsSheet(isPresented: $isManagingSubscription)
            .onChange(of: isManagingSubscription) { _, isPresented in
                if !isPresented { managementReturns += 1 }
            }
            .task(id: isManagingSubscription ? -1 : managementReturns) {
                guard !isManagingSubscription, managementReturns > 0 else { return }
                await subscriptions.refreshAfterManagement()
            }
            .task {
                guard subscriptions.isEnabled else { return }
                // A status event is only a hint. Access still requires verified StoreKit data.
                for await _ in Product.SubscriptionInfo.Status.updates {
                    guard !Task.isCancelled else { return }
                    await subscriptions.renewalStatusChanged()
                }
            }
            .onAppear {
                // Reconcile expiry even if the app stayed foregrounded without a transaction update.
                Task {
                    guard subscriptions.isPremium, !subscriptions.isPurchasing,
                          !subscriptions.isRestoring else { return }
                    await subscriptions.refreshEntitlements()
                }
            }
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
            AllergenPicker(
                selection: store.preferences.allergies,
                onToggle: { allergen in
                    store.setAllergy(allergen, enabled: !store.preferences.allergies.contains(allergen))
                }
            )
            .profileRow(separator: false)
        } header: {
            ProfileSectionHead(title: String(appLocalized: "Alerjilerim"), trailing: allergyCountText)
                .accessibilityIdentifier("profile_allergies_header")
        } footer: {
            ProfileFootnote(text: String(appLocalized: "Seçtiğin alerjenleri içeren tarifler önerilerde gösterilmez; aramada uyarı işaretiyle çıkar (misafirin için pişirebilirsin). Bu kontrol malzeme listesine göre yapılır; etiketleri yine de kontrol et. Alerji seçimin sağlık bilgisi sayılabilir; yalnızca tarifleri filtrelemek için kullanılır, giriş yaptıysan hesabınla eşitlenir ve istediğin an kaldırabilirsin. Seçim yaparak bu kullanıma açık rıza vermiş olursun."))
        }
    }

    private var dislikedSection: some View {
        Section {
            ForEach(store.preferences.dislikedIngredients, id: \.self) { name in
                Text(verbatim: IngredientNames.display(name))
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
        } header: {
            ProfileSectionHead(title: String(appLocalized: "Sevmediğim malzemeler"))
        } footer: {
            ProfileFootnote(text: String(appLocalized: "Tarifler ekranındaki filtreden \"Sevmediklerimi çıkar\" seçeneğiyle gizleyebilirsin."))
        }
    }

    // MARK: Links

    private var librarySection: some View {
        Section {
            NavigationLink {
                FavoritesView()
            } label: {
                ProfileLinkText(title: String(appLocalized: "Favorilerim ve koleksiyonlar"))
            }
            .accessibilityIdentifier("profile_library")
            .profileRow()
            NavigationLink {
                CookHistoryView()
            } label: {
                ProfileLinkText(title: String(appLocalized: "Pişirdiklerim"))
            }
            .accessibilityIdentifier("profile_cook_history")
            .profileRow()
            NavigationLink {
                RecipeImportView()
            } label: {
                ProfileLinkText(title: String(appLocalized: "Linkten tarif ekle"))
            }
            .accessibilityIdentifier("profile_recipe_import")
            .profileRow()
            NavigationLink {
                DishAnalysisView(history: DishAnalysisHistory.makeDefault(ownerID: ai.historyOwner))
                    .id(ai.historyOwner)
            } label: {
                ProfileLinkText(title: String(appLocalized: "Tabağımı analiz et"))
            }
            .accessibilityIdentifier("profile_dish_analysis")
            .profileRow()
            NavigationLink {
                KitchenGuideHub(remoteJSON: flags.curatedCollectionsJSON)
            } label: {
                ProfileLinkText(title: String(appLocalized: "Mutfak rehberi"))
            }
            .accessibilityIdentifier("profile_kitchen_guide")
            .profileRow()
        } header: {
            ProfileSectionHead(title: String(appLocalized: "Tarif defterim"))
        }
    }

    private var homeSection: some View {
        Section {
            NavigationLink {
                HouseholdView()
            } label: {
                ProfileLinkText(title: String(appLocalized: "Evim"))
            }
            .accessibilityIdentifier("profile_household")
            .profileRow()
            NavigationLink {
                ReminderSettingsView()
            } label: {
                ProfileLinkText(title: String(appLocalized: "Bildirimler"))
            }
            .accessibilityIdentifier("profile_reminders")
            .profileRow()
            EngagementNotificationToggle()
                .profileRow()
        } header: {
            ProfileSectionHead(title: String(appLocalized: "Evim"))
        }
    }

    // MARK: Language

    private var languageSection: some View {
        Section {
            LanguagePicker()
                .profileRow(separator: false)
        } header: {
            ProfileSectionHead(title: "Dil / Language")
        }
    }

    // MARK: Privacy, about

    @ViewBuilder private var privacySection: some View {
        if account.signedInUID != nil || ai.service is MockAIService {
            Section {
                ProfileFootnote(text: String(appLocalized: "Bulut AI özellikleri yalnızca 18 yaşını doldurduğu doğrulanan hesaplar içindir. İzin verirsen kullandığın özelliğe göre fotoğraflar, fişler, tarif metni, sohbet, dolap içeriği, alerjiler ve beslenme tercihleri sunucumuz üzerinden OpenAI’a gönderilebilir. Kişisel bilgileri fotoğraflardan ve metinlerden çıkar. İznini burada geri alabilirsin. Diğer özellikler için izin gerekmez."))
                    .profileRow()
                FolioToggleRow(
                    String(appLocalized: "OpenAI ile paylaşıma izin ver"),
                    isOn: Binding(get: { ai.sharingAllowed }, set: { ai.sharingAllowed = $0 })
                )
                .accessibilityIdentifier("profile_ai_consent")
                .profileRow(separator: false)
            } header: {
                ProfileSectionHead(title: String(appLocalized: "Gizlilik"))
            }
        }
        Section {
            FolioToggleRow(
                String(appLocalized: "Anonim kullanım verileri ve çökme raporları"),
                isOn: Binding(
                    get: { settings.analyticsEnabled },
                    set: { settings.analyticsEnabled = $0 }
                )
            )
            .accessibilityIdentifier("profile_analytics_toggle")
            .profileRow(separator: false)
        } header: {
            ProfileSectionHead(title: String(appLocalized: "Gizlilik"))
        } footer: {
            ProfileFootnote(text: String(appLocalized: "Uygulamayı iyileştirmek için anonim kullanım istatistikleri ve çökme raporları toplarız. Kişisel bilgi, dolap içeriği veya alerji bilgisi gönderilmez. Kapatırsan kullanım istatistikleri hemen, çökme raporları en geç bir sonraki açılışta durur."))
        }
    }

    /// Footnote links and version (profile.md ⑦).
    private var aboutSection: some View {
        Section {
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
        } header: {
            ProfileSectionHead(title: String(appLocalized: "Hakkında"))
        }
    }

    @ViewBuilder
    private var legalLinks: some View {
        Link("Destek al", destination: PremiumConfig.supportURL)
            .buttonStyle(TextButtonStyle())
            .accessibilityIdentifier("profile_support")
        Link("Gizlilik Politikası", destination: PremiumConfig.privacyURL)
            .buttonStyle(TextButtonStyle())
        Link("Kullanım Koşulları", destination: PremiumConfig.termsURL)
            .buttonStyle(TextButtonStyle())
    }

    private var allergyCountText: String {
        let count = store.preferences.allergies.count
        return count == 0
            ? String(appLocalized: "Seçilmedi")
            : String(appLocalized: "\(count) / \(Allergen.allCases.count) seçili")
    }

    private func addDisliked() {
        store.addDisliked(newDisliked)
        newDisliked = ""
    }
}

// MARK: - Ruled list pieces (shared with AccountSection)

extension View {
    /// Row of a grouped card (v3): `raised` surface, inner insets, `rule` separator (or none).
    /// `plain` rows sit on the paper itself (screen intros), so their section shows no card.
    func profileRow(separator: Bool = true, plain: Bool = false) -> some View {
        listRowBackground(plain ? Color.paper : Color.raised)
            .listRowInsets(EdgeInsets(
                top: 0,
                leading: plain ? 0 : Space.s4,
                bottom: 0,
                trailing: plain ? 0 : Space.s4
            ))
            .listRowSeparator(separator ? .visible : .hidden)
            .listRowSeparatorTint(Color.rule)
    }
}

/// Section header above a grouped card: kicker, optional trailing meta (count).
struct ProfileSectionHead: View {
    let title: String
    var trailing: String? = nil

    var body: some View {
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
        .textCase(nil)
        .padding(.top, Space.s4)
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

/// Allergens as capsules grouped under small kickers (profile.md ③, v3). Selected ones fill with
/// the accent and carry a check (word + mark, not colour alone). Wraps; one word per line at AX sizes.
/// Selection lives in `KitchenStore`; this view only reports taps.
private struct AllergenPicker: View {
    let selection: Set<Allergen>
    let onToggle: (Allergen) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            ForEach(AllergenGroup.allCases, id: \.self) { group in
                VStack(alignment: .leading, spacing: Space.s2) {
                    Kicker(group.title)
                        .accessibilityAddTraits(.isHeader)
                    ChefFlowLayout(spacing: Space.s2) {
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

    var body: some View {
        SelectableChip(title: allergen.displayName.localizedKey, isSelected: isSelected, action: action)
            .fixedSize()
            .accessibilityHint(Text(verbatim: allergen.hint))
            .accessibilityIdentifier("allergy_\(allergen.rawValue)")
    }
}

private enum AllergenGroup: CaseIterable {
    case common, nutsAndSeeds, seafood, other

    var title: String {
        switch self {
        case .common: return String(appLocalized: "TEMEL")
        case .nutsAndSeeds: return String(appLocalized: "KURUYEMİŞ VE TOHUMLAR")
        case .seafood: return String(appLocalized: "DENİZ ÜRÜNLERİ")
        case .other: return String(appLocalized: "DİĞER")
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
        case .gluten: return String(appLocalized: "Buğday, arpa, çavdar, yulaf; un, ekmek, makarna")
        case .sut: return String(appLocalized: "Süt, yoğurt, peynir, tereyağı, krema")
        case .yumurta: return String(appLocalized: "Yumurta, mayonez")
        case .soya: return String(appLocalized: "Soya sosu, tofu, edamame")
        case .yerfistigi: return String(appLocalized: "Yer fıstığı, fıstık ezmesi, fıstık yağı")
        case .kuruyemis: return String(appLocalized: "Fındık, ceviz, badem, antep fıstığı; yer fıstığı da")
        case .susam: return String(appLocalized: "Susam, tahin, simit")
        case .hardal: return String(appLocalized: "Hardal, hardal tohumu, mayonez")
        case .acibakla: return String(appLocalized: "Acı bakla (termiye), lupin unu")
        case .balik: return String(appLocalized: "Somon, hamsi, ton balığı ve diğer balıklar")
        case .kabuklu: return String(appLocalized: "Karides, yengeç, ıstakoz; midye, kalamar da")
        case .yumusakca: return String(appLocalized: "Midye, kalamar, ahtapot, istiridye")
        case .kereviz: return String(appLocalized: "Kereviz sapı ve kökü, bulyon")
        case .sulfit: return String(appLocalized: "Şarap, sirke, kuru kayısı, limon sosu")
        }
    }
}
