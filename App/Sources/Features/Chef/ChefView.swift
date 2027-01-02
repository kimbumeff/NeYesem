import NeYesemCore
import SwiftUI

/// "AI Şef": the user picks pantry items and constraints, the AI writes a recipe.
/// Presented as a sheet; owns its own NavigationStack. Allergies and dislikes come from
/// preferences and are always sent — the user cannot switch them off here.
struct ChefView: View {
    @Environment(AIClient.self) private var ai
    @Environment(KitchenStore.self) private var store
    @Environment(AppAnalytics.self) private var analytics
    @Environment(RemoteFlags.self) private var flags
    @Environment(SubscriptionStore.self) private var subscriptions
    /// Optional so the view still works where no monitor is injected (previews).
    @Environment(NetworkMonitor.self) private var network: NetworkMonitor?
    @Environment(\.dismiss) private var dismiss
    /// Diets picked during onboarding (comma-separated `DietaryTag` raw values); preselected here.
    @AppStorage("preferences.dietTags") private var onboardingDietTagsRaw = ""

    @State private var modeOptions = ChefModeOptions()
    @State private var tasteProfile: TasteProfile = .empty
    @State private var selectedIds: Set<UUID> = []
    @State private var onlyWhatIHave = false
    @State private var time: ChefTimeOption = .any
    @State private var servings = 2
    @State private var dietTags: Set<DietaryTag> = []
    @State private var note = ""
    @State private var didPrepare = false

    @State private var phase: ChefPhase = .idle
    @State private var generationTask: Task<Void, Never>?
    @State private var lastRequest: ChefRequest?
    @State private var result: Recipe?
    @State private var showsPaywall = false
    @FocusState private var isNoteFocused: Bool

    private static let preselectLimit = 8
    private static let seasonalLimit = 8

    /// Opens with "Bozulacakları kullan" already on (Pantry's "Bunlarla ne pişer?").
    private let startsWithUseSoon: Bool

    init(startsWithUseSoon: Bool = false) {
        self.startsWithUseSoon = startsWithUseSoon
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.sectionGap) {
                    header
                    ingredientsSection
                    localRecipes
                    if ai.hasPremium {
                    ChefModeSection(
                        options: $modeOptions,
                        soonItems: soonItems,
                        seasonalNames: seasonalNames,
                        monthName: ChefModeOptions.monthName(currentMonth),
                        tasteSummary: tasteProfile.promptSummary
                    )
                    constraintsSection
                    if hasPreferenceNotes { preferencesNotice }
                    }
                }
                .screenMargin()
                .padding(.top, Space.s4)
                .padding(.bottom, Space.s6)
                .disabled(isLoading)
                .opacity(isLoading ? 0.5 : 1)
            }
            .readableContentWidth()
            .paperBackground()
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("AI Şef")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Kapat") { close() }
                        .foregroundStyle(Color.ink)
                        .accessibilityIdentifier("chef_close")
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) { bottomPanel.readableContentWidth() }
            .navigationDestination(item: $result) { recipe in
                ChefResultView(recipe: recipe, onRetry: retry, onClose: close)
            }
        }
        .onAppear(perform: prepareOnce)
        .onChange(of: modeOptions.useSoon) { _, isOn in
            // Using up what goes off first means cooking with it: select those items too.
            if isOn { selectedIds.formUnion(soonItems.map(\.id)) }
        }
        .onDisappear { generationTask?.cancel() }
        .sheet(isPresented: $showsPaywall) { PaywallView(source: "chef") }
        .onChange(of: subscriptions.isPremium) { _, isPremium in
            // A purchase lifts the limit: drop the stale "hakkın doldu" error.
            if isPremium, case .failed(.quotaExceeded) = phase { phase = .idle }
        }
    }

    // MARK: Sections

    /// Archivo headline, the Chef's line in cobalt (chef.md ①). No gradient hero.
    private var header: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            Text("Bugün sana ne pişireyim?")
                .typeStyle(.display)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text("Malzemeleri seç, gerisini birlikte düşünelim.")
                .typeStyle(.lede)
                .foregroundStyle(Color.cobalt)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var ingredientsSection: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            SectionHeader(String(appLocalized: "Malzemeler"), count: selectedNames.isEmpty ? nil : selectedNames.count)
            if pantryItems.isEmpty {
                Text("Dolabım")
                    .typeStyle(.reading)
                    .foregroundStyle(Color.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ChefIngredientShelf(
                    items: pantryItems,
                    selectedIds: selectedIds,
                    soonIds: Set(soonItems.map(\.id)),
                    daysLeft: { store.daysLeft($0) },
                    onToggle: toggle
                )
            }
            FolioToggleRow(
                String(appLocalized: "Sadece dolabımdakilerle"),
                detail: onlyWhatIHave
                    ? String(appLocalized: "Tuz, su gibi temel şeyler dışında eksik malzeme önermez.")
                    : String(appLocalized: "Gerekirse birkaç eksik malzeme önerebilir."),
                isOn: $onlyWhatIHave
            )
            .padding(.horizontal, Space.s3)
            .background(Color.raised, in: RoundedRectangle(cornerRadius: Radius.control, style: .continuous))
            .accessibilityIdentifier("chef_only_what_i_have")
        }
    }

    /// Süre / kişi / diyet / not as labelled word rows (chef.md ⑤).
    private var constraintsSection: some View {
        VStack(alignment: .leading, spacing: Space.s4) {
            Rule(.section)
            constraintRow(String(appLocalized: "Süre")) {
                ChefFlowLayout(spacing: Space.s5) {
                    ForEach(ChefTimeOption.allCases) { option in
                        FolioWord(option.title, isSelected: time == option) { time = option }
                    }
                }
            }
            constraintRow(String(appLocalized: "Kaç kişilik")) {
                QuantityStepper(
                    value: $servings,
                    in: 1...12,
                    label: String(appLocalized: "Kaç kişilik")
                )
                .accessibilityIdentifier("chef_servings")
            }
            constraintRow(String(appLocalized: "Diyet")) {
                ChefFlowLayout(spacing: Space.s5) {
                    ForEach(DietaryTag.allCases, id: \.self) { tag in
                        FolioWord(tag.displayName.localizedKey, isSelected: dietTags.contains(tag)) {
                            if dietTags.contains(tag) { dietTags.remove(tag) } else { dietTags.insert(tag) }
                        }
                    }
                }
            }
            noteField
        }
    }

    private func constraintRow<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: Space.s1) {
            SectionHeader(title, variant: .inline)
            content()
        }
    }

    private var noteField: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            HStack(alignment: .firstTextBaseline) {
                SectionHeader(String(appLocalized: "Not"), variant: .inline)
                Text(verbatim: "\(note.count)/\(ChefRequest.maxNoteLength)")
                    .typeStyle(.numeralS)
                    .foregroundStyle(Color.inkSoft)
                    .accessibilityHidden(true)
            }
            TextField("Örn. hafif bir akşam yemeği olsun", text: $note, axis: .vertical)
                .lineLimit(2...5)
                .typeStyle(.body)
                .foregroundStyle(Color.ink)
                .focused($isNoteFocused)
                .folioField(isFocused: isNoteFocused)
                .accessibilityIdentifier("chef_note")
                .onChange(of: note) { _, newValue in
                    if newValue.count > ChefRequest.maxNoteLength {
                        note = String(newValue.prefix(ChefRequest.maxNoteLength))
                    }
                }
        }
    }

    private var preferencesNotice: some View {
        VStack(alignment: .leading, spacing: Space.s1) {
            if !allergyNames.isEmpty {
                Text("Alerjilerin dikkate alınacak: \(allergyNames)")
            }
            if !dislikedNames.isEmpty {
                Text("Sevmediklerin kullanılmayacak: \(dislikedNames)")
            }
        }
        .typeStyle(.footnote)
        .foregroundStyle(Color.inkSoft)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("chef_preferences_notice")
    }

    // MARK: Bottom panel

    private var bottomPanel: some View {
        FolioBottomBar {
            if ai.hasPremium {
            switch phase {
            case .loading:
                workingLine
            case let .failed(error):
                errorBlock(error)
                if !isOnline, !error.isLikelyOffline(isOnline: isOnline) { OfflineNoticeCard() }
                remainingLine
                generateButton
            case .idle:
                if !isOnline { OfflineNoticeCard() }
                remainingLine
                generateButton
            }
            }
            if flags.isChefChatEnabled, !isLoading { chatLink }
        }
        .motion(.appear, value: isLoading)
    }

    private var remainingLine: some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.s2) {
            Image(systemName: "sparkles")
                .font(.footnote)
                .foregroundStyle(Color.cobalt)
                .accessibilityHidden(true)
            Text(remainingText)
                .typeStyle(.footnote)
                .monospacedDigit()
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("chef_remaining")
        }
    }

    private var localRecipes: some View {
        let selected = selectedNames
        let results = store.safeMatches.filter { match in
            (!self.onlyWhatIHave || match.tier == .canCookNow) && !match.recipe.isAiGenerated && (selected.isEmpty || match.recipe.ingredients.contains { item in
                selected.contains { IngredientMatcher.matches(pantry: $0, recipe: item.name) }
            })
        }.prefix(5)
        return VStack(alignment: .leading, spacing: Space.s3) {
            SectionHeader(String(appLocalized: "Cihazdaki tariflerden öneriler"))
            if results.isEmpty {
                Text(String(appLocalized: "Bu seçimle uygun tarif bulunamadı. Malzemeleri değiştirebilirsin."))
            }
            ForEach(Array(results)) { match in
                NavigationLink {
                    RecipeDetailView(recipe: match.recipe)
                } label: {
                    Text(match.recipe.displayTitle)
                }
                .accessibilityIdentifier("local_recipe_" + match.recipe.id)
            }
        }
    }

    private var generateButton: some View {
        Button {
            startGeneration(makeRequest())
        } label: {
            Text("Tarif oluştur")
        }
        .buttonStyle(PrimaryButtonStyle())
        .disabled(!canGenerate)
        .accessibilityIdentifier("chef_generate")
    }

    /// Secondary entry to "Şef'e sor": cobalt text in the bar (chef.md ⑧).
    private var chatLink: some View {
        NavigationLink {
            ChefChatView()
        } label: {
            HStack(spacing: Space.s1) {
                Text("Şef'e sor")
                Image(systemName: "arrow.right")
                    .font(.footnote.weight(.semibold))
                    .accessibilityHidden(true)
            }
        }
        .buttonStyle(TextButtonStyle())
        .accessibilityHint("Şef'le sohbet ekranını açar")
        .accessibilityIdentifier("chef_open_chat")
    }

    /// AIWorking (chef.md §Üretim): cobalt Chef line, note and "Vazgeç"; the form dims in place.
    private var workingLine: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            HStack(alignment: .top, spacing: Space.s3) {
                ProgressView()
                    .tint(Color.cobalt)
                VStack(alignment: .leading, spacing: Space.s1) {
                    Text("Dolabına bakıp tarifini yazıyorum…")
                        .typeStyle(.callout)
                        .foregroundStyle(Color.cobalt)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Bu birkaç saniye sürebilir.")
                        .typeStyle(.footnote)
                        .foregroundStyle(Color.inkSoft)
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)
            Button("Vazgeç", action: cancelGeneration)
                .buttonStyle(SecondaryButtonStyle())
                .accessibilityIdentifier("chef_cancel")
        }
    }

    @ViewBuilder
    private func errorBlock(_ error: AIServiceError) -> some View {
        if error.isLikelyOffline(isOnline: isOnline) {
            // Calm offline note instead of a red provider error; retry comes back with the connection.
            OfflineNoticeCard()
        } else {
            onlineErrorBlock(error)
        }
    }

    private func onlineErrorBlock(_ error: AIServiceError) -> some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            FolioErrorLine(message: error.message, code: diagnosticCode(for: error))
                .accessibilityIdentifier("chef_error")
            if ai.shouldOfferPremium(for: error) {
                Button("Planlara göz at") { showsPaywall = true }
                    .buttonStyle(TextButtonStyle())
            } else if let lastRequest {
                Button("Tekrar dene") { startGeneration(lastRequest) }
                    .buttonStyle(TextButtonStyle())
                    .accessibilityIdentifier("chef_retry")
            }
        }
    }

    private func diagnosticCode(for error: AIServiceError) -> String? {
        guard case .unavailable = error, isOnline else { return nil }
        return AIDiagnostics.lastFailure
    }

    // MARK: Derived state

    private var isLoading: Bool {
        if case .loading = phase { return true }
        return false
    }

    /// Treated as online when no monitor is injected.
    private var isOnline: Bool { network?.isOnline ?? true }

    /// Newest first, so what was just bought is easy to reach.
    private var pantryItems: [InventoryItem] {
        store.inventory.sorted { $0.createdAt > $1.createdAt }
    }

    /// Normalized names of selected pantry items, newest first, without duplicates.
    private var selectedNames: [String] {
        pantryItems
            .filter { selectedIds.contains($0.id) }
            .map(\.normalizedName)
            .reduce(into: [String]()) { names, name in
                if !names.contains(name) { names.append(name) }
            }
    }

    private var trimmedNote: String {
        note.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canGenerate: Bool {
        isOnline && !isLoading && (!selectedNames.isEmpty || !trimmedNote.isEmpty || !activeLeftovers.isEmpty)
    }

    private var activeLeftovers: [String] {
        modeOptions.leftoversEnabled ? modeOptions.leftovers : []
    }

    /// Pantry items going off today or within `ShelfLife.soonThresholdDays`, soonest first.
    /// Already expired items are left out on purpose: they should not be cooked.
    private var soonItems: [InventoryItem] {
        let now = Date()
        return store.inventory
            .filter { item in
                guard let freshness = ShelfLife.freshness(of: item, now: now, calendar: .current) else { return false }
                return freshness == .yakinda || freshness == .bugun
            }
            .sorted {
                (ShelfLife.displayedExpiry(for: $0, calendar: .current) ?? .distantFuture)
                    < (ShelfLife.displayedExpiry(for: $1, calendar: .current) ?? .distantFuture)
            }
    }

    private var currentMonth: Int {
        SeasonalProduce.month(of: Date(), in: .current)
    }

    /// In-season produce: what is in the pantry first, then general picks for this month.
    private var seasonalNames: [String] {
        let month = currentMonth
        let inPantry = store.inventory.map(\.normalizedName).filter { SeasonalProduce.isInSeason($0, month: month) }
        var result: [String] = []
        for name in inPantry + SeasonalProduce.seasonalPicks(month: month) where !result.contains(name) {
            result.append(name)
        }
        return Array(result.prefix(Self.seasonalLimit))
    }

    private var allergyNames: String {
        store.preferences.allergies.map(\.displayName.localizedKey).sorted().joined(separator: ", ")
    }

    private var dislikedNames: String {
        store.preferences.dislikedIngredients.map(TextNormalizer.capitalizedTurkish).joined(separator: ", ")
    }

    private var hasPreferenceNotes: Bool {
        !allergyNames.isEmpty || !dislikedNames.isEmpty
    }

    private var remainingText: String {
        ai.hasPremium ? String(appLocalized: "Premium bulut hakları ay başında yenilenir. Fotoğraf, fiş ve tabak aynı hakkı paylaşır.") : String(appLocalized: "Cihazda ücretsiz")
    }

    // MARK: Actions

    private func prepareOnce() {
        guard !didPrepare else { return }
        didPrepare = true
        servings = min(max(store.preferences.defaultServings, 1), 12)
        dietTags = Set(onboardingDietTagsRaw.split(separator: ",").compactMap {
            DietaryTag(rawValue: $0.trimmingCharacters(in: .whitespaces))
        })
        tasteProfile = TasteProfileBuilder.build(
            cookLog: store.cookLog,
            favoriteRecipeIds: store.preferences.favoriteRecipeIds,
            recipes: store.allRecipes,
            disliked: store.preferences.dislikedIngredients,
            now: Date(),
            calendar: .current
        )
        let recentPerishables = store.inventory
            .filter { KitchenStore.perishableCategories.contains($0.category) }
            .sorted { $0.createdAt > $1.createdAt }
            .prefix(Self.preselectLimit)
        selectedIds = Set(recentPerishables.map(\.id))
        if startsWithUseSoon, !soonItems.isEmpty {
            modeOptions.useSoon = true
            selectedIds.formUnion(soonItems.map(\.id))
        }
    }

    private func toggle(_ item: InventoryItem) {
        if selectedIds.contains(item.id) {
            selectedIds.remove(item.id)
        } else {
            selectedIds.insert(item.id)
        }
    }

    private func makeRequest() -> ChefRequest {
        ChefRequest(
            ingredients: selectedNames,
            note: trimmedNote,
            maxMinutes: time.minutes,
            servings: servings,
            dietaryTags: modeOptions.budgetFriendly ? dietTags.union([.ekonomik]) : dietTags,
            allergies: store.preferences.allergies,
            dislikedIngredients: store.preferences.dislikedIngredients,
            onlyWhatIHave: onlyWhatIHave,
            useSoon: modeOptions.useSoon ? soonItems.map(\.normalizedName) : [],
            leftovers: activeLeftovers,
            seasonalProduce: modeOptions.seasonal ? seasonalNames : [],
            budgetFriendly: modeOptions.budgetFriendly,
            forKids: modeOptions.forKids,
            region: modeOptions.region,
            tasteSummary: modeOptions.useTaste ? tasteProfile.promptSummary : ""
        )
    }

    private func startGeneration(_ request: ChefRequest) {
        generationTask?.cancel()
        lastRequest = request
        phase = .loading
        generationTask = Task { await generate(request) }
    }

    private func generate(_ request: ChefRequest) async {
        AIDiagnostics.lastFailure = nil
        analytics.log(.aiChefRequested)
        do {
            let recipe = try await ai.chefRecipe(for: request)
            guard !Task.isCancelled else { return }
            analytics.log(.aiChefSucceeded)
            phase = .idle
            result = recipe
        } catch {
            guard !Task.isCancelled else { return }
            let aiError = (error as? AIServiceError) ?? .unavailable
            analytics.log(.aiChefFailed(code: aiError.analyticsCode))
            phase = .failed(aiError)
            if ai.shouldOfferPremium(for: aiError) { showsPaywall = true }
        }
    }

    /// Non-sensitive failure code for analytics.
    private func cancelGeneration() {
        generationTask?.cancel()
        generationTask = nil
        phase = .idle
    }

    /// From the result screen: go back to the form and ask again with the same request.
    private func retry() {
        result = nil
        if let lastRequest { startGeneration(lastRequest) }
    }

    private func close() {
        generationTask?.cancel()
        dismiss()
    }
}

// MARK: - Supporting types

private enum ChefPhase {
    case idle
    case loading
    case failed(AIServiceError)
}

private enum ChefTimeOption: CaseIterable, Identifiable {
    case fifteen, thirty, fortyFive, any

    var id: Self { self }

    var minutes: Int? {
        switch self {
        case .fifteen: return 15
        case .thirty: return 30
        case .fortyFive: return 45
        case .any: return nil
        }
    }

    var title: String {
        switch self {
        case .fifteen: return String(appLocalized: "15 dk")
        case .thirty: return String(appLocalized: "30 dk")
        case .fortyFive: return String(appLocalized: "45 dk")
        case .any: return String(appLocalized: "Fark etmez")
        }
    }
}

/// Lays chips out left to right and wraps onto new lines.
struct ChefFlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        return arrange(subviews: subviews, maxWidth: maxWidth).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let arrangement = arrange(subviews: subviews, maxWidth: bounds.width)
        for (index, subview) in subviews.enumerated() {
            let origin = arrangement.origins[index]
            subview.place(
                at: CGPoint(x: bounds.minX + origin.x, y: bounds.minY + origin.y),
                proposal: ProposedViewSize(arrangement.sizes[index])
            )
        }
    }

    private func arrange(subviews: Subviews, maxWidth: CGFloat) -> (origins: [CGPoint], sizes: [CGSize], size: CGSize) {
        var origins: [CGPoint] = []
        var sizes: [CGSize] = []
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var usedWidth: CGFloat = 0

        for subview in subviews {
            let ideal = subview.sizeThatFits(.unspecified)
            let size = CGSize(width: min(ideal.width, maxWidth), height: ideal.height)
            if x > 0, x + size.width > maxWidth {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            origins.append(CGPoint(x: x, y: y))
            sizes.append(size)
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            usedWidth = max(usedWidth, x - spacing)
        }
        return (origins, sizes, CGSize(width: usedWidth, height: y + rowHeight))
    }
}

// MARK: - Ingredient shelf

/// Selectable counter shelf (chef.md ②, SYSTEM.md §5.20): ingredient plates on paper, no tiles.
/// Selected = 2pt `ink` ring + check; items going off soon show their days in `mustard`.
/// Horizontal on regular text sizes, a vertical list at accessibility sizes.
private struct ChefIngredientShelf: View {
    let items: [InventoryItem]
    let selectedIds: Set<UUID>
    let soonIds: Set<UUID>
    let daysLeft: (InventoryItem) -> Int?
    let onToggle: (InventoryItem) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(items) { item in
                    button(for: item) { ChefShelfListRow(item: item, isSelected: isSelected(item), dayText: dayText(item)) }
                    Rule(.hair)
                }
            }
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: Space.s5) {
                    ForEach(items) { item in
                        button(for: item) { ChefShelfItem(item: item, isSelected: isSelected(item), dayText: dayText(item)) }
                    }
                }
                .screenMargin()
                .padding(.vertical, Space.s1)
            }
            .padding(.horizontal, -Theme.screenMargin)
        }
    }

    private func button<RowLabel: View>(for item: InventoryItem, @ViewBuilder label: () -> RowLabel) -> some View {
        Button {
            onToggle(item)
        } label: {
            label()
        }
        .buttonStyle(PressableRowStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: spokenLabel(item)))
        .accessibilityAddTraits(isSelected(item) ? [.isButton, .isSelected] : .isButton)
        .sensoryFeedback(.selection, trigger: isSelected(item))
    }

    private func isSelected(_ item: InventoryItem) -> Bool { selectedIds.contains(item.id) }

    /// "yarın", "2 gün kaldı" — only for items going off soon.
    private func dayText(_ item: InventoryItem) -> String? {
        guard soonIds.contains(item.id), let left = daysLeft(item) else { return nil }
        if left <= 0 { return String(appLocalized: "Bugün") }
        if left == 1 { return String(appLocalized: "Yarın") }
        return String(appLocalized: "\(left) gün kaldı")
    }

    private func spokenLabel(_ item: InventoryItem) -> String {
        guard let day = dayText(item) else { return IngredientNames.displayStored(item.displayName) }
        return "\(IngredientNames.displayStored(item.displayName)), \(day)"
    }
}

/// Plate + name + days under it, for the horizontal shelf.
private struct ChefShelfItem: View {
    @ScaledMetric(relativeTo: .footnote) private var shelfWidth: CGFloat = 88
    let item: InventoryItem
    let isSelected: Bool
    let dayText: String?

    var body: some View {
        VStack(alignment: .center, spacing: Space.s1) {
            PlateImage(ingredient: item.normalizedName, size: .s)
                .padding(Space.s1)
                .overlay {
                    Circle()
                        .strokeBorder(isSelected ? Color.olive : Color.clear, lineWidth: Rule.heavyWidth)
                }
                .overlay(alignment: .topTrailing) {
                    if isSelected {
                        CheckCircle(isChecked: true)
                    }
                }
            Text(verbatim: IngredientNames.displayStored(item.displayName))
                .typeStyle(.meta)
                .foregroundStyle(isSelected ? Color.ink : Color.inkSoft)
                .lineLimit(2, reservesSpace: true)
                .multilineTextAlignment(.center)
            Text(verbatim: dayText ?? " ")
                .typeStyle(.footnote)
                .foregroundStyle(Color.mustard)
                .lineLimit(2)
                .multilineTextAlignment(.center)
        }
        .frame(width: max(Theme.minRowHeight, shelfWidth))
    }
}

/// Accessibility-size row of the shelf: check circle, name, days.
private struct ChefShelfListRow: View {
    let item: InventoryItem
    let isSelected: Bool
    let dayText: String?

    var body: some View {
        HStack(alignment: .center, spacing: Space.s3) {
            CheckCircle(isChecked: isSelected)
            VStack(alignment: .leading, spacing: Space.s1) {
                Text(verbatim: IngredientNames.displayStored(item.displayName))
                    .typeStyle(.body)
                    .foregroundStyle(Color.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let dayText {
                    Text(verbatim: dayText)
                        .typeStyle(.footnote)
                        .foregroundStyle(Color.mustard)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, Theme.rowPadding)
        .frame(minHeight: Theme.minRowHeight)
    }
}
