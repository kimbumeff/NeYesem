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
    @State private var showsAllIngredients = false
    @State private var didPrepare = false

    @State private var phase: ChefPhase = .idle
    @State private var generationTask: Task<Void, Never>?
    @State private var lastRequest: ChefRequest?
    @State private var result: Recipe?
    @State private var showsPaywall = false

    private static let preselectLimit = 8
    private static let collapsedChipLimit = 18
    private static let seasonalLimit = 8

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    header
                    if flags.isChefChatEnabled { chatLink }
                    ingredientsSection
                    ChefModeSection(
                        options: $modeOptions,
                        soonItems: soonItems,
                        seasonalNames: seasonalNames,
                        monthName: ChefModeOptions.monthName(currentMonth),
                        tasteSummary: tasteProfile.promptSummary
                    )
                    constraintsSection
                    dietSection
                    noteSection
                    if hasPreferenceNotes { preferencesNotice }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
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
            .safeAreaInset(edge: .bottom) { bottomPanel.readableContentWidth() }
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
    }

    // MARK: Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            FoodHopAnimation(size: 20)
                .padding(.bottom, 2)
            Text("Bugün sana ne pişireyim?")
                .font(.display(30, weight: .bold))
                .foregroundStyle(Color.white)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text("Malzemeleri seç, gerisini birlikte düşünelim.")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.white.opacity(0.9))
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(LinearGradient(colors: [Color.plum, Color.tomato, Color.saffron],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(alignment: .topTrailing) {
                    Image(systemName: "wand.and.stars")
                        .font(.system(size: 64, weight: .bold))
                        .foregroundStyle(Color.white.opacity(0.16))
                        .rotationEffect(.degrees(-12))
                        .offset(x: -14, y: 14)
                        .accessibilityHidden(true)
                }
        }
        .softShadow(strength: 1.4)
        .padding(.top, 8)
    }

    /// Entry to the conversational chef ("Şefe sor").
    private var chatLink: some View {
        NavigationLink {
            ChefChatView()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "bubble.left.and.text.bubble.right.fill")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Color.white)
                    .frame(width: 42, height: 42)
                    .background(Circle().fill(LinearGradient(colors: [Color.plum, Color.tomato],
                                                             startPoint: .topLeading, endPoint: .bottomTrailing)))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Şefe sor")
                        .font(.system(.headline, design: .rounded, weight: .bold))
                        .foregroundStyle(Color.ink)
                    Text("Ne pişsem, yerine ne koysam… sohbet ederek sor.")
                        .font(.caption)
                        .foregroundStyle(Color.inkSoft)
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Color.inkSoft)
            }
            .padding(14)
            .cardSurface(radius: 18)
        }
        .buttonStyle(PressableCardStyle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Şefle sohbet ekranını açar")
        .accessibilityIdentifier("chef_open_chat")
    }

    @ViewBuilder
    private var ingredientsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(
                title: String(localized: "Malzemeler"),
                trailing: selectedIds.isEmpty ? nil : String(localized: "\(selectedNames.count) seçili"),
                symbol: "basket.fill",
                tint: .olive
            )
            if pantryItems.isEmpty {
                Text("Dolabın şu an boş. Ne istediğini aşağıdaki nota yazabilirsin.")
                    .font(.subheadline)
                    .foregroundStyle(Color.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ChefFlowLayout(spacing: 8) {
                    ForEach(visiblePantryItems) { item in
                        ChefChip(title: item.displayName, isSelected: selectedIds.contains(item.id)) {
                            toggle(item)
                        }
                    }
                }
                if pantryItems.count > Self.collapsedChipLimit {
                    Button(showsAllIngredients ? "Daha az göster" : "Tümünü göster (\(pantryItems.count))") {
                        withAnimation(.easeOut(duration: 0.2)) { showsAllIngredients.toggle() }
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.tomato)
                }
            }
            Toggle(isOn: $onlyWhatIHave) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Sadece dolabımdakilerle")
                        .foregroundStyle(Color.ink)
                    Text(onlyWhatIHave
                         ? String(localized: "Tuz, su gibi temel şeyler dışında eksik malzeme önermez.")
                         : String(localized: "Gerekirse birkaç eksik malzeme önerebilir."))
                        .font(.caption)
                        .foregroundStyle(Color.inkSoft)
                }
            }
            .tint(Color.olive)
            .padding(14)
            .cardSurface(radius: 14)
            .accessibilityIdentifier("chef_only_what_i_have")
        }
    }

    private var constraintsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: String(localized: "Süre"), symbol: "clock.fill", tint: .saffron)
            ChefFlowLayout(spacing: 8) {
                ForEach(ChefTimeOption.allCases) { option in
                    ChefChip(title: option.title, isSelected: time == option) { time = option }
                }
            }
            SectionHeading(title: String(localized: "Kaç kişilik"), symbol: "person.2.fill", tint: .olive)
                .padding(.top, 6)
            Stepper(value: $servings, in: 1...12) {
                Text("\(servings) kişilik")
                    .font(.display(18))
                    .monospacedDigit()
                    .foregroundStyle(Color.ink)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .cardSurface(radius: 14)
            .accessibilityIdentifier("chef_servings")
        }
    }

    private var dietSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: String(localized: "Diyet"), symbol: "leaf.fill", tint: .olive)
            ChefFlowLayout(spacing: 8) {
                ForEach(DietaryTag.allCases, id: \.self) { tag in
                    ChefChip(title: tag.displayName.localizedKey, isSelected: dietTags.contains(tag)) {
                        if dietTags.contains(tag) { dietTags.remove(tag) } else { dietTags.insert(tag) }
                    }
                }
            }
        }
    }

    private var noteSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: String(localized: "Not"), trailing: "\(note.count)/\(ChefRequest.maxNoteLength)",
                           symbol: "text.bubble.fill", tint: .plum)
            TextField("Örn. hafif bir akşam yemeği olsun", text: $note, axis: .vertical)
                .lineLimit(2...5)
                .foregroundStyle(Color.ink)
                .padding(14)
                .cardSurface(radius: 14)
                .accessibilityIdentifier("chef_note")
                .onChange(of: note) { _, newValue in
                    if newValue.count > ChefRequest.maxNoteLength {
                        note = String(newValue.prefix(ChefRequest.maxNoteLength))
                    }
                }
        }
    }

    private var preferencesNotice: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !allergyNames.isEmpty {
                Label("Alerjilerin dikkate alınacak: \(allergyNames)", systemImage: "exclamationmark.shield")
            }
            if !dislikedNames.isEmpty {
                Label("Sevmediklerin kullanılmayacak: \(dislikedNames)", systemImage: "hand.thumbsdown")
            }
        }
        .font(.footnote)
        .foregroundStyle(Color.inkSoft)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("chef_preferences_notice")
    }

    // MARK: Bottom panel

    @ViewBuilder
    private var bottomPanel: some View {
        VStack(spacing: 10) {
            switch phase {
            case .loading:
                loadingCard
            case let .failed(error):
                errorCard(error)
                if !isOnline, !error.isLikelyOffline(isOnline: isOnline) { OfflineNoticeCard() }
                generateButton
            case .idle:
                if !isOnline { OfflineNoticeCard() }
                generateButton
            }
            Text(remainingText)
                .font(.footnote)
                .monospacedDigit()
                .foregroundStyle(Color.inkSoft)
                .accessibilityIdentifier("chef_remaining")
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: isLoading)
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(
            LinearGradient(colors: [Color.paper.opacity(0), Color.paper.opacity(0.95), Color.paper],
                           startPoint: .top, endPoint: .init(x: 0.5, y: 0.3))
                .ignoresSafeArea()
        )
    }

    private var generateButton: some View {
        Button {
            startGeneration(makeRequest())
        } label: {
            Label("Tarif oluştur", systemImage: "wand.and.stars")
        }
        .buttonStyle(PrimaryButtonStyle(color: .tomato))
        .disabled(!canGenerate)
        .opacity(canGenerate ? 1 : 0.45)
        .accessibilityIdentifier("chef_generate")
    }

    private var loadingCard: some View {
        VStack(spacing: 14) {
            HStack(spacing: 14) {
                FoodHopAnimation(symbols: ["carrot.fill", "leaf.fill", "flame.fill"], size: 18)
                    .frame(width: 92)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Dolabına bakıp tarifini yazıyorum…")
                        .font(.system(.subheadline, design: .rounded, weight: .bold))
                        .foregroundStyle(Color.ink)
                    Text("Bu birkaç saniye sürebilir.")
                        .font(.caption)
                        .foregroundStyle(Color.inkSoft)
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)
            RecipeSkeleton()
            Button("Vazgeç", action: cancelGeneration)
                .buttonStyle(SecondaryButtonStyle())
                .accessibilityIdentifier("chef_cancel")
        }
        .padding(16)
        .cardSurface()
        .transition(.opacity.combined(with: .move(edge: .bottom)))
    }

    @ViewBuilder
    private func errorCard(_ error: AIServiceError) -> some View {
        if error.isLikelyOffline(isOnline: isOnline) {
            // Calm offline note instead of a red provider error; retry comes back with the connection.
            OfflineNoticeCard()
        } else {
            onlineErrorCard(error)
        }
    }

    private func onlineErrorCard(_ error: AIServiceError) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(error.message, systemImage: "exclamationmark.triangle.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.tomato)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("chef_error")
            if case .unavailable = error, isOnline, let code = AIDiagnostics.lastFailure {
                Text("Kod: \(code)")
                    .font(.caption2.monospaced())
                    .foregroundStyle(Color.inkSoft)
                    .textSelection(.enabled)
            }
            if case .quotaExceeded = error {
                Button("Planlara göz at") { showsPaywall = true }
                    .buttonStyle(SecondaryButtonStyle())
            } else if let lastRequest {
                Button("Tekrar dene") { startGeneration(lastRequest) }
                    .buttonStyle(SecondaryButtonStyle())
                    .accessibilityIdentifier("chef_retry")
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.tomato.opacity(0.1), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.tomato.opacity(0.25), lineWidth: 1)
        )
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

    private var visiblePantryItems: [InventoryItem] {
        guard !showsAllIngredients, pantryItems.count > Self.collapsedChipLimit else { return pantryItems }
        let head = Array(pantryItems.prefix(Self.collapsedChipLimit))
        // Keep selected chips visible even when the list is collapsed.
        let hiddenSelected = pantryItems.dropFirst(Self.collapsedChipLimit).filter { selectedIds.contains($0.id) }
        return head + hiddenSelected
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
                (ShelfLife.estimatedExpiry(for: $0, calendar: .current) ?? .distantFuture)
                    < (ShelfLife.estimatedExpiry(for: $1, calendar: .current) ?? .distantFuture)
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
        guard let remaining: Int = ai.remainingUses(.chef) else { return String(localized: "Sınırsız tarif hakkın var.") }
        if remaining <= 0 { return String(localized: "Bu ayki ücretsiz tarif hakkın doldu.") }
        return String(localized: "Bu ay \(remaining) ücretsiz tarif hakkın kaldı.")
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
            analytics.log(.aiChefFailed(code: Self.analyticsCode(aiError)))
            phase = .failed(aiError)
            if case .quotaExceeded = aiError { showsPaywall = true }
        }
    }

    /// Non-sensitive failure code for analytics.
    private static func analyticsCode(_ error: AIServiceError) -> String {
        switch error {
        case .notConfigured: return "not_configured"
        case .signInRequired: return "sign_in_required"
        case .quotaExceeded: return "quota_exceeded"
        case .unsafeRecipe: return "unsafe_recipe"
        case .unavailable: return "unavailable"
        default: return "other"
        }
    }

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
        case .fifteen: return String(localized: "15 dk")
        case .thirty: return String(localized: "30 dk")
        case .fortyFive: return String(localized: "45 dk")
        case .any: return String(localized: "Fark etmez")
        }
    }
}

/// Toggleable capsule: tomato gradient when selected, card with a hairline otherwise.
struct ChefChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.caption.weight(.bold))
                }
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(isSelected ? Color.white : Color.ink)
            .padding(.horizontal, 14)
            .frame(minHeight: 40)
            .background {
                if isSelected {
                    Capsule().fill(Theme.tomatoGradient)
                } else {
                    Capsule().fill(Color.card)
                }
            }
            .overlay(Capsule().strokeBorder(isSelected ? Color.clear : Color.rule, lineWidth: 1))
            .shadow(color: Color.tomato.opacity(isSelected ? 0.25 : 0), radius: 6, x: 0, y: 3)
            .contentShape(Capsule())
        }
        .buttonStyle(PressableCardStyle())
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isSelected)
    }
}

/// Placeholder recipe card with a moving shimmer while the AI writes.
private struct RecipeSkeleton: View {
    var body: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(LinearGradient(colors: [Color.saffron.opacity(0.35), Color.tomato.opacity(0.25)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 56, height: 56)
            VStack(alignment: .leading, spacing: 8) {
                Capsule().fill(Color.well).frame(height: 12)
                Capsule().fill(Color.well).frame(width: 140, height: 10)
                Capsule().fill(Color.well).frame(width: 90, height: 10)
            }
            Spacer(minLength: 0)
        }
        .shimmering()
        .accessibilityHidden(true)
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
