import NeYesemCore
import SwiftUI

/// Extra wishes for the AI Chef beyond ingredients, time and servings.
struct ChefModeOptions: Equatable {
    var budgetFriendly = false
    var forKids = false
    var seasonal = false
    var useSoon = false
    var leftoversEnabled = false
    var leftovers: [String] = []
    var region: CuisineRegion?
    var useTaste = true

    static let maxLeftovers = 8
    static let maxLeftoverLength = 40
}

/// "Şef'in modu" (chef.md ④): a ruled list of selectable modes (several can be on), each opening
/// its detail under the row, then the cuisine word row and the learned taste toggle.
struct ChefModeSection: View {
    @Binding var options: ChefModeOptions
    /// Pantry items going off today or in the next days.
    let soonItems: [InventoryItem]
    /// In-season produce for this month (pantry matches first).
    let seasonalNames: [String]
    let monthName: String
    let tasteSummary: String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader(String(appLocalized: "Şef'in modu"))
                .padding(.bottom, Space.s2)
            VStack(alignment: .leading, spacing: 0) {
                useSoonRow
                leftoversRow
                ChefModeRow(
                    title: String(appLocalized: "Bütçe dostu"),
                    subtitle: String(appLocalized: "Ucuz, az alışveriş"),
                    isOn: $options.budgetFriendly
                )
                .accessibilityIdentifier("chef_mode_budget")
                ChefModeRow(
                    title: String(appLocalized: "Çocuklar için"),
                    subtitle: String(appLocalized: "Acısız, yumuşak, eğlenceli"),
                    isOn: $options.forKids
                )
                .accessibilityIdentifier("chef_mode_kids")
                seasonalRow
            }
            .padding(.horizontal, Space.s4)
            .cardSurface()
            regionPicker
                .padding(.top, Space.s4)
            if !tasteSummary.isEmpty {
                FolioToggleRow(String(appLocalized: "Zevkimi hesaba kat"), detail: tasteSummary, isOn: $options.useTaste)
                    .accessibilityIdentifier("chef_use_taste")
            }
        }
        .animation(Motion.appear.animation(reduceMotion: reduceMotion), value: options)
    }

    private var useSoonRow: some View {
        VStack(alignment: .leading, spacing: 0) {
            ChefModeRow(
                title: String(appLocalized: "Bozulacakları kullan"),
                subtitle: soonItems.isEmpty
                    ? String(appLocalized: "Şu an acil bir şey yok")
                    : String(appLocalized: "\(soonItems.count) ürün bekliyor"),
                isOn: $options.useSoon
            )
            .disabled(soonItems.isEmpty)
            .accessibilityIdentifier("chef_mode_use_soon")
            if options.useSoon, !soonItems.isEmpty {
                ChefModeDetail(text: String(appLocalized: "Önce bunlar: \(soonNames)"), tint: .mustard)
                    .accessibilityIdentifier("chef_use_soon_list")
            }
        }
    }

    private var leftoversRow: some View {
        VStack(alignment: .leading, spacing: 0) {
            ChefModeRow(
                title: String(appLocalized: "Artıkları değerlendir"),
                subtitle: options.leftovers.isEmpty
                    ? String(appLocalized: "Dünden kalanlar")
                    : String(appLocalized: "\(options.leftovers.count) artık"),
                isOn: $options.leftoversEnabled
            )
            .accessibilityIdentifier("chef_mode_leftovers")
            if options.leftoversEnabled {
                ChefLeftoversPanel(leftovers: $options.leftovers)
                    .padding(.leading, ChefModeRow.textInset)
                    .padding(.bottom, Space.s3)
                    .transition(.opacity)
            }
        }
    }

    private var seasonalRow: some View {
        VStack(alignment: .leading, spacing: 0) {
            ChefModeRow(
                title: String(appLocalized: "Mevsiminde"),
                subtitle: String(appLocalized: "\(monthName) ürünleri"),
                isOn: $options.seasonal,
                showsRule: false
            )
            .accessibilityIdentifier("chef_mode_seasonal")
            if options.seasonal, !seasonalNames.isEmpty {
                ChefModeDetail(text: String(appLocalized: "\(monthName) ayında mevsiminde: \(seasonalList)"), tint: .olive)
            }
        }
    }

    private var soonNames: String {
        soonItems.map(\.displayName).joined(separator: ", ")
    }

    private var seasonalList: String {
        seasonalNames.map(TextNormalizer.capitalizedTurkish).joined(separator: ", ")
    }

    /// "MUTFAK  Fark etmez  Ege  Karadeniz …" as an underlined word bar.
    private var regionPicker: some View {
        VStack(alignment: .leading, spacing: Space.s1) {
            SectionHeader(String(appLocalized: "Mutfak"), variant: .inline)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Space.s2) {
                    FolioWord(String(appLocalized: "Fark etmez"), isSelected: options.region == nil) { options.region = nil }
                    ForEach(CuisineRegion.allCases.filter { $0 != .genel }, id: \.self) { region in
                        FolioWord(region.displayName.localizedKey, isSelected: options.region == region) {
                            options.region = options.region == region ? nil : region
                        }
                    }
                }
            }
            .accessibilityIdentifier("chef_region_picker")
        }
    }
}

/// One mode inside the modes card: check circle, `rowTitle` + `meta` subtitle, hairline under
/// (not on the last one). Whole row toggles.
private struct ChefModeRow: View {
    let title: String
    let subtitle: String
    @Binding var isOn: Bool
    var showsRule: Bool = true
    @Environment(\.isEnabled) private var isEnabled

    /// Leading inset of the row text (circle + gap), for content opened under the row.
    static let textInset: CGFloat = CheckCircle.diameter + Space.s3

    var body: some View {
        Button {
            isOn.toggle()
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .center, spacing: Space.s3) {
                    CheckCircle(isChecked: isOn)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: title)
                            .typeStyle(.rowTitle)
                            .foregroundStyle(isEnabled ? Color.ink : Color.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(verbatim: subtitle)
                            .typeStyle(.meta)
                            .foregroundStyle(Color.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.vertical, Theme.rowPadding)
                .frame(minHeight: Theme.minRowHeight)
                if showsRule {
                    Rule(.hair)
                }
            }
        }
        .buttonStyle(PressableRowStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: title))
        .accessibilityValue(Text(verbatim: subtitle))
        .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
        .sensoryFeedback(.selection, trigger: isOn)
    }
}

/// Line of detail opened under a mode row: 2pt tinted leading rule + `callout` text.
private struct ChefModeDetail: View {
    let text: String
    let tint: Color

    var body: some View {
        HStack(alignment: .top, spacing: Space.s3) {
            Rectangle()
                .fill(tint)
                .frame(width: Rule.heavyWidth)
                .accessibilityHidden(true)
            Text(verbatim: text)
                .typeStyle(.callout)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.leading, ChefModeRow.textInset)
        .padding(.vertical, Space.s3)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: text))
    }
}

/// Pick common cooked leftovers (underlined words) or type your own.
private struct ChefLeftoversPanel: View {
    @Binding var leftovers: [String]
    @State private var draft = ""
    @FocusState private var isFocused: Bool

    private static let suggestions = [
        "pilav", "makarna", "haşlanmış tavuk", "köfte", "kuru fasulye",
        "patates püresi", "sebze yemeği", "bayat ekmek", "mercimek çorbası"
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            Text("Elinde hangi pişmiş yemekler var?")
                .typeStyle(.callout)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
            ChefFlowLayout(spacing: Space.s2) {
                ForEach(Self.suggestions, id: \.self) { name in
                    FolioWord(IngredientNames.display(name), isSelected: contains(name)) {
                        toggle(name)
                    }
                }
                ForEach(customLeftovers, id: \.self) { name in
                    FolioWord(IngredientNames.display(name), isSelected: true) {
                        toggle(name)
                    }
                }
            }
            HStack(spacing: Space.s2) {
                TextField("Başka bir artık yaz", text: $draft)
                    .textInputAutocapitalization(.never)
                    .submitLabel(.done)
                    .onSubmit(addDraft)
                    .focused($isFocused)
                    .typeStyle(.body)
                    .foregroundStyle(Color.ink)
                    .folioField(isFocused: isFocused)
                    .accessibilityIdentifier("chef_leftover_input")
                Button(action: addDraft) {
                    Image(systemName: "plus")
                }
                .buttonStyle(IconButtonStyle())
                .disabled(trimmedDraft.isEmpty)
                .accessibilityLabel("Artık ekle")
                .accessibilityIdentifier("chef_leftover_add")
            }
        }
    }

    private var trimmedDraft: String {
        String(draft.trimmingCharacters(in: .whitespacesAndNewlines).prefix(ChefModeOptions.maxLeftoverLength))
    }

    private var customLeftovers: [String] {
        leftovers.filter { name in !Self.suggestions.contains(TextNormalizer.normalize(name)) }
    }

    private func contains(_ name: String) -> Bool {
        leftovers.contains { TextNormalizer.normalize($0) == TextNormalizer.normalize(name) }
    }

    private func toggle(_ name: String) {
        if contains(name) {
            leftovers = leftovers.filter { TextNormalizer.normalize($0) != TextNormalizer.normalize(name) }
        } else if leftovers.count < ChefModeOptions.maxLeftovers {
            leftovers = leftovers + [name]
        }
    }

    private func addDraft() {
        let name = TextNormalizer.normalize(trimmedDraft)
        draft = ""
        guard !name.isEmpty, !contains(name), leftovers.count < ChefModeOptions.maxLeftovers else { return }
        leftovers = leftovers + [name]
    }
}

extension ChefModeOptions {
    /// Turkish month names, index 0 = Ocak.
    static let monthNames = [
        String(appLocalized: "Ocak"), String(appLocalized: "Şubat"), String(appLocalized: "Mart"),
        String(appLocalized: "Nisan"), String(appLocalized: "Mayıs"), String(appLocalized: "Haziran"),
        String(appLocalized: "Temmuz"), String(appLocalized: "Ağustos"), String(appLocalized: "Eylül"),
        String(appLocalized: "Ekim"), String(appLocalized: "Kasım"), String(appLocalized: "Aralık")
    ]

    static func monthName(_ month: Int) -> String {
        (1...12).contains(month) ? monthNames[month - 1] : ""
    }
}
