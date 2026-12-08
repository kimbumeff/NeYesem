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

/// "Şefin modu": tiles for budget, kids, seasonal, use-it-up and leftovers, plus cuisine region
/// and the learned taste hint.
struct ChefModeSection: View {
    @Binding var options: ChefModeOptions
    /// Pantry items going off today or in the next days.
    let soonItems: [InventoryItem]
    /// In-season produce for this month (pantry matches first).
    let seasonalNames: [String]
    let monthName: String
    let tasteSummary: String
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Two columns; one at accessibility text sizes so the tile titles stay readable.
    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 10), count: dynamicTypeSize.isAccessibilitySize ? 1 : 2)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: String(localized: "Şefin modu"), symbol: "sparkles", tint: .plum)
            LazyVGrid(columns: columns, spacing: 10) {
                ChefModeTile(
                    title: String(localized: "Bozulacakları kullan"),
                    subtitle: soonItems.isEmpty
                        ? String(localized: "Şu an acil bir şey yok")
                        : String(localized: "\(soonItems.count) ürün bekliyor"),
                    symbol: "hourglass",
                    tint: .tomato,
                    isOn: $options.useSoon
                )
                .disabled(soonItems.isEmpty)
                .accessibilityIdentifier("chef_mode_use_soon")
                ChefModeTile(
                    title: String(localized: "Artıkları değerlendir"),
                    subtitle: options.leftovers.isEmpty
                        ? String(localized: "Dünden kalanlar")
                        : String(localized: "\(options.leftovers.count) artık"),
                    symbol: "takeoutbag.and.cup.and.straw.fill",
                    tint: .amber,
                    isOn: $options.leftoversEnabled
                )
                .accessibilityIdentifier("chef_mode_leftovers")
                ChefModeTile(
                    title: String(localized: "Bütçe dostu"),
                    subtitle: String(localized: "Ucuz, az alışveriş"),
                    symbol: "turkishlirasign.circle.fill",
                    tint: .olive,
                    isOn: $options.budgetFriendly
                )
                .accessibilityIdentifier("chef_mode_budget")
                ChefModeTile(
                    title: String(localized: "Çocuklar için"),
                    subtitle: String(localized: "Acısız, yumuşak, eğlenceli"),
                    symbol: "figure.and.child.holdinghands",
                    tint: .saffron,
                    isOn: $options.forKids
                )
                .accessibilityIdentifier("chef_mode_kids")
                ChefModeTile(
                    title: String(localized: "Mevsiminde"),
                    subtitle: String(localized: "\(monthName) ürünleri"),
                    symbol: "leaf.circle.fill",
                    tint: .olive,
                    isOn: $options.seasonal
                )
                .accessibilityIdentifier("chef_mode_seasonal")
            }

            if options.useSoon, !soonItems.isEmpty {
                ChefInfoStrip(
                    symbol: "clock.fill",
                    tint: .tomato,
                    text: String(localized: "Önce bunlar: \(soonNames)")
                )
                .accessibilityIdentifier("chef_use_soon_list")
            }
            if options.seasonal, !seasonalNames.isEmpty {
                ChefInfoStrip(
                    symbol: "leaf.fill",
                    tint: .olive,
                    text: String(localized: "\(monthName) ayında mevsiminde: \(seasonalList)")
                )
            }
            if options.leftoversEnabled {
                ChefLeftoversPanel(leftovers: $options.leftovers)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }

            regionPicker
            if !tasteSummary.isEmpty { tasteCard }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: options)
    }

    private var soonNames: String {
        soonItems.map(\.displayName).joined(separator: ", ")
    }

    private var seasonalList: String {
        seasonalNames.map(TextNormalizer.capitalizedTurkish).joined(separator: ", ")
    }

    private var regionPicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Mutfak")
                .font(.system(.subheadline, design: .rounded, weight: .bold))
                .foregroundStyle(Color.inkSoft)
                .padding(.top, 4)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ChefChip(title: String(localized: "Fark etmez"), isSelected: options.region == nil) { options.region = nil }
                    ForEach(CuisineRegion.allCases.filter { $0 != .genel }, id: \.self) { region in
                        ChefChip(title: "\(region.emoji) \(region.displayName.localizedKey)", isSelected: options.region == region) {
                            options.region = options.region == region ? nil : region
                        }
                    }
                }
                .padding(.vertical, 2)
            }
            .accessibilityIdentifier("chef_region_picker")
        }
    }

    private var tasteCard: some View {
        Toggle(isOn: $options.useTaste) {
            VStack(alignment: .leading, spacing: 3) {
                Label("Zevkimi hesaba kat", systemImage: "heart.text.square.fill")
                    .font(.system(.subheadline, design: .rounded, weight: .bold))
                    .foregroundStyle(Color.ink)
                Text(tasteSummary)
                    .font(.caption)
                    .foregroundStyle(Color.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .tint(Color.plum)
        .padding(14)
        .cardSurface(radius: 14)
        .accessibilityIdentifier("chef_use_taste")
    }
}

/// A square-ish toggle tile: tinted gradient when on, card when off.
private struct ChefModeTile: View {
    let title: String
    let subtitle: String
    let symbol: String
    let tint: Color
    @Binding var isOn: Bool
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button {
            isOn.toggle()
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: symbol)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(isOn ? Color.white : tint)
                    Spacer(minLength: 0)
                    Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(isOn ? Color.white : Color.rule)
                }
                Text(title)
                    .font(.system(.subheadline, design: .rounded, weight: .bold))
                    .foregroundStyle(isOn ? Color.white : Color.ink)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(isOn ? Color.white.opacity(0.9) : Color.inkSoft)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, minHeight: 96, alignment: .topLeading)
            .padding(12)
            .background {
                let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
                if isOn {
                    shape.fill(LinearGradient(colors: [tint, tint.opacity(0.75)],
                                              startPoint: .topLeading, endPoint: .bottomTrailing))
                } else {
                    shape.fill(Color.card)
                        .overlay(shape.strokeBorder(Color.rule, lineWidth: 1))
                }
            }
            .shadow(color: tint.opacity(isOn ? 0.3 : 0), radius: 8, x: 0, y: 4)
            .opacity(isEnabled ? 1 : 0.5)
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(PressableCardStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(subtitle)
        .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
        .sensoryFeedback(.selection, trigger: isOn)
    }
}

/// A small tinted line of extra information under the mode tiles.
private struct ChefInfoStrip: View {
    let symbol: String
    let tint: Color
    let text: String

    var body: some View {
        Label {
            Text(text).fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: symbol).foregroundStyle(tint).accessibilityHidden(true)
        }
        .font(.footnote.weight(.medium))
        .foregroundStyle(Color.ink)
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.opacity(0.1), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
    }
}

/// Pick common cooked leftovers or type your own.
private struct ChefLeftoversPanel: View {
    @Binding var leftovers: [String]
    @State private var draft = ""

    private static let suggestions = [
        "pilav", "makarna", "haşlanmış tavuk", "köfte", "kuru fasulye",
        "patates püresi", "sebze yemeği", "bayat ekmek", "mercimek çorbası"
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Elinde hangi pişmiş yemekler var?")
                .font(.system(.subheadline, design: .rounded, weight: .bold))
                .foregroundStyle(Color.ink)
            ChefFlowLayout(spacing: 8) {
                ForEach(Self.suggestions, id: \.self) { name in
                    ChefChip(title: TextNormalizer.capitalizedTurkish(name), isSelected: contains(name)) {
                        toggle(name)
                    }
                }
                ForEach(customLeftovers, id: \.self) { name in
                    ChefChip(title: TextNormalizer.capitalizedTurkish(name), isSelected: true) {
                        toggle(name)
                    }
                }
            }
            HStack(spacing: 8) {
                TextField("Başka bir artık yaz", text: $draft)
                    .textInputAutocapitalization(.never)
                    .submitLabel(.done)
                    .onSubmit(addDraft)
                    .foregroundStyle(Color.ink)
                    .accessibilityIdentifier("chef_leftover_input")
                Button(action: addDraft) {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(Color.tomato)
                        .expandedHitArea(10)
                }
                .disabled(trimmedDraft.isEmpty)
                .accessibilityLabel("Artık ekle")
                .accessibilityIdentifier("chef_leftover_add")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color.well, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .padding(14)
        .cardSurface(radius: 16)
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
        String(localized: "Ocak"), String(localized: "Şubat"), String(localized: "Mart"),
        String(localized: "Nisan"), String(localized: "Mayıs"), String(localized: "Haziran"),
        String(localized: "Temmuz"), String(localized: "Ağustos"), String(localized: "Eylül"),
        String(localized: "Ekim"), String(localized: "Kasım"), String(localized: "Aralık")
    ]

    static func monthName(_ month: Int) -> String {
        (1...12).contains(month) ? monthNames[month - 1] : ""
    }
}
