import NeYesemCore
import SwiftUI

/// "Şef'e sor": a short cooking conversation with the AI chef. Uses the pantry, allergies,
/// dislikes and onboarding diets as context. Must be shown inside a NavigationStack
/// (ChefView pushes it); wrap it in one when presenting it as a sheet.
/// Opened from a recipe ("Şef'e sor" on the detail), the composer starts with a question
/// naming that recipe; nothing is sent until the user taps send.
struct ChefChatView: View {
    @Environment(AIClient.self) private var ai
    @Environment(KitchenStore.self) private var store
    @Environment(SubscriptionStore.self) private var subscriptions
    /// Optional so the view still works where no monitor is injected (previews).
    @Environment(NetworkMonitor.self) private var network: NetworkMonitor?
    @AppStorage("preferences.dietTags") private var onboardingDietTagsRaw = ""

    @State private var messages: [ChefChatMessage] = []
    @State private var draft = ""
    @State private var isSending = false
    @State private var failure: AIServiceError?
    @State private var sendTask: Task<Void, Never>?
    @State private var showsPaywall = false
    @State private var didPrefill = false
    @FocusState private var isInputFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let suggestions = [
        String(appLocalized: "Bu akşam ne pişirsem?"),
        String(appLocalized: "Yumurtanın yerine ne kullanırım?"),
        String(appLocalized: "Pirinç nasıl tane tane olur?")
    ]

    /// Suggested questions about the recipe the chat was opened from (TestFlight feedback: the
    /// general ones felt unrelated to the dish).
    static func recipeSuggestions(for recipeTitle: String) -> [String] {
        let title: String = recipeTitle
        return [
            String(appLocalized: "\(title) için malzemeler ve gramajları neler?"),
            String(appLocalized: "\(title) nasıl daha lezzetli olur?"),
            String(appLocalized: "\(title) için eksik malzemenin yerine ne kullanırım?")
        ]
    }

    /// Recipe-specific questions when opened from a recipe, the general ones otherwise.
    private var suggestions: [String] {
        if ai.hasPremium { return recipeTitle.map(Self.recipeSuggestions(for:)) ?? Self.suggestions }
        var local = [String(appLocalized: "Domates nasıl saklanır?"), String(appLocalized: "2 su bardağı kaç ml?"), String(appLocalized: "Elma nasıl seçilir?")]
        if let recipeTitle { local[0] = Self.recipeSuggestions(for: recipeTitle)[0] }
        return local
    }
    private static let maxDraftLength = ChefChatPrompts.maxMessageLength
    private static let bottomAnchor = "chef_chat_bottom"

    /// Title of the recipe the chat was opened from, if any.
    private let recipe: Recipe?
    private var recipeTitle: String? { recipe?.displayTitle }
    @State private var localTurns: Set<UUID> = []

    init(recipe: Recipe? = nil) {
        self.recipe = recipe
    }

    /// Prefilled first question when the chat is opened from a recipe.
    static func recipeQuestion(for recipeTitle: String) -> String {
        let title: String = recipeTitle
        return String(appLocalized: "“\(title)” tarifi hakkında: ")
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    welcome
                    if messages.isEmpty { suggestionRows }
                    ForEach(messages) { message in
                        ChefChatEntry(message: message)
                            .transition(.opacity.combined(with: .offset(y: reduceMotion ? 0 : Motion.appearRise)))
                    }
                    if isSending {
                        typingLine.transition(.opacity)
                    }
                    if let failure {
                        errorBlock(failure)
                            .padding(.top, Space.s3)
                    } else if ai.hasPremium && !isOnline {
                        OfflineNoticeCard()
                            .padding(.top, Space.s3)
                    } else if !isSending, messages.last?.role == .user {
                        // The reply was cancelled (the screen was left mid-request): offer to ask again.
                        Button("Tekrar dene", action: resend)
                            .buttonStyle(TextButtonStyle())
                            .accessibilityIdentifier("chef_chat_retry")
                            .padding(.top, Space.s3)
                    }
                    Color.clear.frame(height: 1).id(Self.bottomAnchor)
                }
                .screenMargin()
                .padding(.top, Space.s4)
                .padding(.bottom, Space.s2)
                .motion(.appear, value: messages)
                .motion(.appear, value: isSending)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: messages.count) { _, _ in scrollToBottom(proxy) }
            .onChange(of: isSending) { _, _ in scrollToBottom(proxy) }
        }
        .readableContentWidth()
        .paperBackground()
        .safeAreaInset(edge: .bottom, spacing: 0) { composer.readableContentWidth() }
        .navigationTitle("Şef'e sor")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: prefillRecipeQuestion)
        .onDisappear(perform: cancelPendingReply)
        .onChange(of: ai.consentRevision) { _, _ in
            cancelPendingReply()
            messages.removeAll()
            localTurns.removeAll()
            draft = ""
            failure = nil
        }
        .onChange(of: messages.count) { _, _ in announceLatestReply() }
        .sheet(isPresented: $showsPaywall) { PaywallView(source: "chef_chat") }
        .onChange(of: subscriptions.isPremium) { _, isPremium in
            // A purchase lifts the limit: drop the stale error so "Tekrar dene" shows for the question.
            if isPremium, case .quotaExceeded? = failure { failure = nil }
        }
    }

    // MARK: Sections

    /// Greeting (chef.md B①): Archivo line, the Chef's sentence in cobalt, allergies in `inkSoft`.
    private var welcome: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            Text("Merhaba, ben Şef!")
                .typeStyle(.title1)
                .foregroundStyle(Color.ink)
                .accessibilityAddTraits(.isHeader)
            Text(ai.hasPremium ? String(appLocalized: "Dolabını biliyorum. Ne pişireceğini, neyin yerine ne koyacağını sor.") : String(appLocalized: "Ölçüleri, ürün seçimini ve saklamayı sor. Diğer sorular için Premium gerekir."))
                .typeStyle(.lede)
                .foregroundStyle(Color.cobalt)
                .fixedSize(horizontal: false, vertical: true)
            if !allergyNames.isEmpty {
                Text("Alerjilerini hesaba katıyorum: \(allergyNames)")
                    .typeStyle(.footnote)
                    .foregroundStyle(Color.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, Space.s4)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("chef_chat_welcome")
    }

    /// Before the first message the suggested questions are big ruled rows under the greeting.
    private var suggestionRows: some View {
        VStack(alignment: .leading, spacing: 0) {
            Rule(.section)
            ForEach(Array(suggestions.enumerated()), id: \.offset) { index, suggestion in
                Button {
                    send(suggestion)
                } label: {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(alignment: .firstTextBaseline, spacing: Space.s2) {
                            Text(verbatim: suggestion)
                                .typeStyle(.lede)
                                .foregroundStyle(Color.ink)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: Space.s2)
                            Image(systemName: "arrow.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Color.cobalt)
                                .accessibilityHidden(true)
                        }
                        .padding(.vertical, Theme.rowPadding)
                        .frame(minHeight: Theme.minRowHeight)
                        Rule(.hair)
                    }
                }
                .buttonStyle(PressableRowStyle())
                .disabled(isSending || (!isOnline && localAnswer(suggestion) == nil))
                .accessibilityIdentifier("chef_chat_suggestion_\(index)")
            }
        }
    }

    /// "ŞEF YAZIYOR" with three breathing tomato dots, on the Chef's side.
    private var typingLine: some View {
        HStack(spacing: Space.s2) {
            ChefTypingDots()
            Kicker(String(appLocalized: "Şef yazıyor"), color: .accent)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Space.s4)
        .padding(.vertical, Space.s3)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Şef yazıyor")
        .accessibilityIdentifier("chef_chat_typing")
    }

    @ViewBuilder
    private func errorBlock(_ error: AIServiceError) -> some View {
        if error.isLikelyOffline(isOnline: isOnline) {
            OfflineNoticeCard()
        } else {
            onlineErrorBlock(error)
        }
    }

    private func onlineErrorBlock(_ error: AIServiceError) -> some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            FolioErrorLine(message: error.message, code: diagnosticCode(for: error))
                .accessibilityIdentifier("chef_chat_error")
            if ai.shouldOfferPremium(for: error) {
                Button("Planlara göz at") { showsPaywall = true }
                    .buttonStyle(TextButtonStyle())
            } else if error != .foodSafety, messages.last?.role == .user, isOnline {
                Button("Tekrar dene", action: resend)
                    .buttonStyle(TextButtonStyle())
                    .accessibilityIdentifier("chef_chat_retry")
            }
        }
    }

    private func diagnosticCode(for error: AIServiceError) -> String? {
        guard case .unavailable = error, isOnline else { return nil }
        return AIDiagnostics.lastFailure
    }

    private var composer: some View {
        FolioBottomBar {
            if !messages.isEmpty { suggestionWords }
            HStack(alignment: .bottom, spacing: Space.s2) {
                TextField("Şef'e bir şey sor…", text: $draft, axis: .vertical)
                    .lineLimit(1...4)
                    .focused($isInputFocused)
                    .typeStyle(.body)
                    .foregroundStyle(Color.ink)
                    .folioField(isFocused: isInputFocused)
                    .accessibilityIdentifier("chef_chat_input")
                    .onChange(of: draft) { _, newValue in
                        if newValue.count > Self.maxDraftLength {
                            draft = String(newValue.prefix(Self.maxDraftLength))
                        }
                    }
                Button {
                    send(draft)
                } label: {
                    Image(systemName: "arrow.up")
                        .fontWeight(.bold)
                        .foregroundStyle(canSend ? Color.onAccent : Color.inkSoft)
                        .frame(width: Theme.minHit, height: Theme.minHit)
                        .background(Circle().fill(canSend ? Color.accent : Color.rule))
                        .contentShape(Circle())
                }
                .buttonStyle(PressableRowStyle())
                .disabled(!canSend)
                .accessibilityLabel("Gönder")
                .accessibilityIdentifier("chef_chat_send")
            }
            footnote
        }
    }

    /// After the first message the suggestions stay as a horizontal word row above the field.
    private var suggestionWords: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Space.s2) {
                ForEach(Array(suggestions.enumerated()), id: \.offset) { index, suggestion in
                    FolioWord(suggestion, isSelected: false) { send(suggestion) }
                        .disabled(isSending || (!isOnline && localAnswer(suggestion) == nil))
                        .accessibilityIdentifier("chef_chat_suggestion_\(index)")
                }
            }
        }
    }

    private var footnote: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Space.s1) {
                remainingLabel
                Text(verbatim: "·").accessibilityHidden(true)
                Text("Alerjen içeriğini her zaman kontrol et.")
            }
            VStack(alignment: .leading, spacing: 2) {
                remainingLabel
                Text("Alerjen içeriğini her zaman kontrol et.")
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .typeStyle(.footnote)
        .foregroundStyle(Color.inkSoft)
    }

    private var remainingLabel: some View {
        Text(remainingText)
            .monospacedDigit()
            .accessibilityIdentifier("chef_chat_remaining")
    }

    // MARK: Derived state

    private var trimmedDraft: String {
        draft.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canSend: Bool {
        !isSending && !trimmedDraft.isEmpty && (isOnline || localAnswer(trimmedDraft) != nil)
    }

    /// Treated as online when no monitor is injected.
    private var isOnline: Bool { network?.isOnline ?? true }

    private var allergyNames: String {
        store.preferences.allergies.map(\.displayName.localizedKey).sorted().joined(separator: ", ")
    }

    private var remainingText: String {
        ai.hasPremium ? String(appLocalized: "Premium bulut hakları ay başında yenilenir. Fotoğraf, fiş ve tabak aynı hakkı paylaşır.") : String(appLocalized: "Cihazda ücretsiz")
    }

    /// Pantry names (items going off first), allergies, dislikes and onboarding diets.
    private var context: ChefChatContext {
        let now = Date()
        let pantry = store.inventory
            .sorted {
                (ShelfLife.displayedExpiry(for: $0, calendar: .current) ?? .distantFuture)
                    < (ShelfLife.displayedExpiry(for: $1, calendar: .current) ?? .distantFuture)
            }
            .filter { ShelfLife.freshness(of: $0, now: now, calendar: .current) != .gecti }
            .map(\.displayName)
        let diets = Set(onboardingDietTagsRaw.split(separator: ",").compactMap {
            DietaryTag(rawValue: $0.trimmingCharacters(in: .whitespaces))
        })
        return ChefChatContext(
            pantry: pantry,
            allergies: store.preferences.allergies,
            disliked: store.preferences.dislikedIngredients,
            dietTags: diets
        )
    }

    // MARK: Actions

    /// Starts the composer with a question naming the recipe (once, only while nothing was asked).
    private func prefillRecipeQuestion() {
        guard !didPrefill else { return }
        didPrefill = true
        guard ai.hasPremium, let recipeTitle, messages.isEmpty, draft.isEmpty else { return }
        draft = String(Self.recipeQuestion(for: recipeTitle).prefix(Self.maxDraftLength))
    }

    private func localAnswer(_ text: String) -> String? {
        if let volume = KitchenMeasure.localVolume(text) { return volume }
        let tip = KnowledgeContent.foodTip(text)
        guard tip != nil || (recipe != nil && text == suggestions.first) else { return nil }
        if FoodReplyGuard.requiresReview(text) { return AIServiceError.foodSafety.message }
        let avoided = FoodReplyGuard.restrictions(store.preferences.allergies,
            questions: messages.filter { $0.role == .user }.map(\.text) + [text])
        if let tip {
            if FoodReplyGuard.requiresReview(tip) { return AIServiceError.foodSafety.message }
            let conflicts = AllergyGuard.allergens(inText: text + " " + tip).intersection(avoided)
            return conflicts.isEmpty ? tip : AIServiceError.unsafeRecipe(Array(conflicts)).message
        }
        guard let recipe, !recipe.ingredients.isEmpty else { return nil }
        let conflicts = AllergyGuard.allergens(in: recipe).intersection(avoided)
        if !conflicts.isEmpty { return AIServiceError.unsafeRecipe(Array(conflicts)).message }
        let persons = recipe.servings
        let heading = String(appLocalized: "\(persons) kişilik")
        let rows = recipe.ingredients.map { item in
            let amount = LocalizedQuantity.format(item.quantity, item.unit)
            let optional = item.isOptional ? String(appLocalized: "İsteğe bağlı") : nil
            return "• " + [amount, IngredientNames.display(item.name), item.displayNote, optional]
                .compactMap { $0 }.joined(separator: " ")
        }
        let reply = ([heading] + rows).joined(separator: "\n")
        if FoodReplyGuard.requiresReview(reply) { return AIServiceError.foodSafety.message }
        let extra = AllergyGuard.allergens(inText: reply).intersection(avoided)
        return extra.isEmpty ? reply : AIServiceError.unsafeRecipe(Array(extra)).message
    }

    private func send(_ text: String) {
        let question = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.maxDraftLength))
        guard !question.isEmpty, !isSending else { return }
        draft = ""
        let turn = ChefChatMessage(role: .user, text: question)
        if let answer = localAnswer(question) {
            failure = nil
            let response = ChefChatMessage(role: .chef, text: answer)
            localTurns.formUnion([turn.id, response.id])
            messages.append(contentsOf: [turn, response])
            return
        }
        if FoodReplyGuard.requiresReview(question) {
            failure = .foodSafety
            return
        }
        guard ai.hasPremium else { draft = question; showsPaywall = true; return }
        messages.append(turn)
        requestReply()
    }

    /// Asks again for the last unanswered question.
    private func resend() {
        guard messages.last?.role == .user else { return }
        requestReply()
    }

    private func requestReply() {
        failure = nil
        isSending = true
        let history = messages.filter { !localTurns.contains($0.id) }
        let context = self.context
        sendTask?.cancel()
        sendTask = Task {
            do {
                let reply = try await ai.chefChatReply(history: history, context: context)
                guard !Task.isCancelled else { return }
                messages.append(ChefChatMessage(role: .chef, text: reply))
            } catch {
                guard !Task.isCancelled else { return }
                let aiError = (error as? AIServiceError) ?? .unavailable
                failure = aiError
                if ai.shouldOfferPremium(for: aiError) { showsPaywall = true }
            }
            isSending = false
        }
    }

    /// Leaving the screen cancels the request; the cancelled task returns before it can clear
    /// `isSending`, so clear it here or the composer stays locked when the user comes back.
    private func cancelPendingReply() {
        sendTask?.cancel()
        sendTask = nil
        isSending = false
    }

    private func scrollToBottom(_ proxy: ScrollViewProxy) {
        withAnimation(Motion.appear.animation(reduceMotion: reduceMotion)) {
            proxy.scrollTo(Self.bottomAnchor, anchor: .bottom)
        }
    }

    /// VoiceOver reads a new Chef answer once (chef.md, Erişilebilirlik).
    private func announceLatestReply() {
        guard let last = messages.last, last.role == .chef else { return }
        AccessibilityNotification.Announcement(String(appLocalized: "Şef: \(last.text)")).post()
    }
}

// MARK: - Interview entries

/// One message (v3): the user's on the trailing side in a soft tomato bubble (SF `body`); the
/// Chef's on the leading side on a `raised` card in New York `reading` under a small ŞEF kicker.
private struct ChefChatEntry: View {
    let message: ChefChatMessage

    private var isUser: Bool { message.role == .user }

    /// Bubbles never span the whole width, so the speaker reads from the side alone.
    private static let sideInset: CGFloat = Space.s12

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            if isUser { Spacer(minLength: Self.sideInset) }
            VStack(alignment: .leading, spacing: Space.s1) {
                if !isUser {
                    Kicker(String(appLocalized: "Şef"), color: .accent)
                }
                Text(verbatim: message.text)
                    .typeStyle(isUser ? .body : .reading)
                    .foregroundStyle(Color.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                    .frame(maxWidth: Theme.readingWidth, alignment: .leading)
            }
            .padding(.horizontal, Space.s4)
            .padding(.vertical, Space.s3)
            .background {
                if isUser {
                    RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                        .fill(Color.accent.opacity(0.12))
                } else {
                    RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                        .fill(Color.raised)
                        .objectShadow(0.4)
                }
            }
            if !isUser { Spacer(minLength: Self.sideInset) }
        }
        .padding(.vertical, Space.s2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isUser ? String(appLocalized: "Sen: \(message.text)") : String(appLocalized: "Şef: \(message.text)"))
        .accessibilityIdentifier(isUser ? "chef_chat_message_user" : "chef_chat_message_chef")
    }
}

/// Three tomato dots that breathe in turn while the Chef writes; still under Reduce Motion.
private struct ChefTypingDots: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let dot: CGFloat = 7
    private static let period: Double = 1.2

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            HStack(spacing: Space.s1) {
                ForEach(0..<3, id: \.self) { index in
                    Circle()
                        .fill(Color.accent)
                        .frame(width: Self.dot, height: Self.dot)
                        .opacity(reduceMotion ? 0.8 : opacity(at: time, index: index))
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func opacity(at time: TimeInterval, index: Int) -> Double {
        let phase = (time / Self.period - Double(index) / 3).truncatingRemainder(dividingBy: 1)
        return 0.3 + 0.7 * (0.5 + 0.5 * sin(phase * 2 * .pi))
    }
}
