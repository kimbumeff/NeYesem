import NeYesemCore
import SwiftUI

/// "Şefe sor": a short cooking conversation with the AI chef. Uses the pantry, allergies,
/// dislikes and onboarding diets as context. Must be shown inside a NavigationStack
/// (ChefView pushes it); wrap it in one when presenting it as a sheet.
struct ChefChatView: View {
    @Environment(AIClient.self) private var ai
    @Environment(KitchenStore.self) private var store
    /// Optional so the view still works where no monitor is injected (previews).
    @Environment(NetworkMonitor.self) private var network: NetworkMonitor?
    @AppStorage("preferences.dietTags") private var onboardingDietTagsRaw = ""

    @State private var messages: [ChefChatMessage] = []
    @State private var draft = ""
    @State private var isSending = false
    @State private var failure: AIServiceError?
    @State private var sendTask: Task<Void, Never>?
    @State private var showsPaywall = false
    @FocusState private var isInputFocused: Bool

    static let suggestions = [
        String(localized: "Bu akşam ne pişirsem?"),
        String(localized: "Yumurtanın yerine ne kullanırım?"),
        String(localized: "Pirinç nasıl tane tane olur?")
    ]
    private static let maxDraftLength = ChefChatPrompts.maxMessageLength
    private static let bottomAnchor = "chef_chat_bottom"

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    welcomeCard
                    ForEach(messages) { message in
                        ChefChatBubble(message: message)
                            .transition(.asymmetric(
                                insertion: .move(edge: .bottom).combined(with: .opacity),
                                removal: .opacity
                            ))
                    }
                    if isSending {
                        ChefTypingIndicator()
                            .transition(.opacity)
                    }
                    if let failure {
                        errorCard(failure)
                    } else if !isOnline {
                        OfflineNoticeCard()
                    }
                    Color.clear.frame(height: 1).id(Self.bottomAnchor)
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 8)
                .animation(.spring(response: 0.4, dampingFraction: 0.85), value: messages)
                .animation(.easeOut(duration: 0.2), value: isSending)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: messages.count) { _, _ in scrollToBottom(proxy) }
            .onChange(of: isSending) { _, _ in scrollToBottom(proxy) }
        }
        .readableContentWidth()
        .paperBackground()
        .safeAreaInset(edge: .bottom, spacing: 0) { composer }
        .navigationTitle("Şefe sor")
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { sendTask?.cancel() }
        .sheet(isPresented: $showsPaywall) { PaywallView(source: "chef_chat") }
    }

    // MARK: Sections

    private var welcomeCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: "frying.pan.fill")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Color.white)
                    .frame(width: 46, height: 46)
                    .background(Circle().fill(LinearGradient(colors: [Color.plum, Color.tomato, Color.saffron],
                                                             startPoint: .topLeading, endPoint: .bottomTrailing)))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Merhaba, ben Şef!")
                        .font(.display(22))
                        .foregroundStyle(Color.ink)
                        .accessibilityAddTraits(.isHeader)
                    Text("Dolabını biliyorum. Ne pişireceğini, neyin yerine ne koyacağını sor.")
                        .font(.subheadline)
                        .foregroundStyle(Color.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if !allergyNames.isEmpty {
                Label("Alerjilerini hesaba katıyorum: \(allergyNames)", systemImage: "exclamationmark.shield.fill")
                    .font(.footnote)
                    .foregroundStyle(Color.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface(radius: 20)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("chef_chat_welcome")
    }

    @ViewBuilder
    private func errorCard(_ error: AIServiceError) -> some View {
        if error.isLikelyOffline(isOnline: isOnline) {
            OfflineNoticeCard()
        } else {
            onlineErrorCard(error)
        }
    }

    private func onlineErrorCard(_ error: AIServiceError) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(error.message, systemImage: "exclamationmark.triangle.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.tomato)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("chef_chat_error")
            if case .unavailable = error, isOnline, let code = AIDiagnostics.lastFailure {
                Text("Kod: \(code)")
                    .font(.caption2.monospaced())
                    .foregroundStyle(Color.inkSoft)
                    .textSelection(.enabled)
            }
            if case .quotaExceeded = error {
                Button("Planlara göz at") { showsPaywall = true }
                    .buttonStyle(SecondaryButtonStyle())
            } else if messages.last?.role == .user, isOnline {
                Button("Tekrar dene", action: resend)
                    .buttonStyle(SecondaryButtonStyle())
                    .accessibilityIdentifier("chef_chat_retry")
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.tomato.opacity(0.1), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var composer: some View {
        VStack(spacing: 10) {
            if messages.count < 2 { suggestionChips }
            HStack(alignment: .bottom, spacing: 10) {
                TextField("Şefe bir şey sor…", text: $draft, axis: .vertical)
                    .lineLimit(1...4)
                    .focused($isInputFocused)
                    .foregroundStyle(Color.ink)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                    .background(Color.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.rule, lineWidth: 1))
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
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(Color.onTomato)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(Theme.tomatoGradient))
                        .opacity(canSend ? 1 : 0.4)
                }
                .disabled(!canSend)
                .accessibilityLabel("Gönder")
                .accessibilityIdentifier("chef_chat_send")
            }
            HStack(spacing: 6) {
                Text(remainingText)
                    .monospacedDigit()
                    .accessibilityIdentifier("chef_chat_remaining")
                Text("·")
                Text("Alerjen içeriğini her zaman kontrol et.")
            }
            .font(.caption2)
            .foregroundStyle(Color.inkSoft)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .readableContentWidth()
        .background(
            LinearGradient(colors: [Color.paper.opacity(0), Color.paper.opacity(0.95), Color.paper],
                           startPoint: .top, endPoint: .init(x: 0.5, y: 0.25))
                .ignoresSafeArea()
        )
    }

    private var suggestionChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(Self.suggestions.enumerated()), id: \.offset) { index, suggestion in
                    Button {
                        send(suggestion)
                    } label: {
                        Label(suggestion, systemImage: "sparkle")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.plum)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 38)
                            .background(Color.plum.opacity(0.1), in: Capsule())
                            .overlay(Capsule().strokeBorder(Color.plum.opacity(0.25), lineWidth: 1))
                    }
                    .buttonStyle(PressableCardStyle())
                    .disabled(isSending || !isOnline)
                    .accessibilityIdentifier("chef_chat_suggestion_\(index)")
                }
            }
            .padding(.vertical, 2)
        }
    }

    // MARK: Derived state

    private var trimmedDraft: String {
        draft.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canSend: Bool {
        isOnline && !isSending && !trimmedDraft.isEmpty
    }

    /// Treated as online when no monitor is injected.
    private var isOnline: Bool { network?.isOnline ?? true }

    private var allergyNames: String {
        store.preferences.allergies.map(\.displayName.localizedKey).sorted().joined(separator: ", ")
    }

    private var remainingText: String {
        guard let remaining: Int = ai.remainingUses(.chefChat) else { return String(localized: "Sınırsız soru hakkın var") }
        if remaining <= 0 { return String(localized: "Bu ayki soru hakkın doldu") }
        return String(localized: "Bu ay \(remaining) soru hakkın kaldı")
    }

    /// Pantry names (items going off first), allergies, dislikes and onboarding diets.
    private var context: ChefChatContext {
        let now = Date()
        let pantry = store.inventory
            .sorted {
                (ShelfLife.estimatedExpiry(for: $0, calendar: .current) ?? .distantFuture)
                    < (ShelfLife.estimatedExpiry(for: $1, calendar: .current) ?? .distantFuture)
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

    private func send(_ text: String) {
        let question = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.maxDraftLength))
        guard !question.isEmpty, !isSending else { return }
        draft = ""
        messages.append(ChefChatMessage(role: .user, text: question))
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
        let history = messages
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
                if case .quotaExceeded = aiError { showsPaywall = true }
            }
            isSending = false
        }
    }

    private func scrollToBottom(_ proxy: ScrollViewProxy) {
        withAnimation(.easeOut(duration: 0.25)) {
            proxy.scrollTo(Self.bottomAnchor, anchor: .bottom)
        }
    }
}

// MARK: - Bubbles

private struct ChefChatBubble: View {
    let message: ChefChatMessage

    private var isUser: Bool { message.role == .user }

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            if isUser { Spacer(minLength: 48) } else { avatar }
            Text(message.text)
                .font(.body)
                .foregroundStyle(isUser ? Color.onTomato : Color.ink)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background {
                    if isUser {
                        UnevenRoundedRectangle(
                            topLeadingRadius: 18, bottomLeadingRadius: 18,
                            bottomTrailingRadius: 6, topTrailingRadius: 18, style: .continuous
                        )
                        .fill(Theme.tomatoGradient)
                    } else {
                        UnevenRoundedRectangle(
                            topLeadingRadius: 18, bottomLeadingRadius: 6,
                            bottomTrailingRadius: 18, topTrailingRadius: 18, style: .continuous
                        )
                        .fill(Color.card)
                        .shadow(color: Color.shadowTint.opacity(0.08), radius: 6, x: 0, y: 3)
                    }
                }
            if !isUser { Spacer(minLength: 32) }
        }
        .frame(maxWidth: .infinity, alignment: isUser ? .trailing : .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isUser ? String(localized: "Sen: \(message.text)") : String(localized: "Şef: \(message.text)"))
        .accessibilityIdentifier(isUser ? "chef_chat_message_user" : "chef_chat_message_chef")
    }

    private var avatar: some View {
        Image(systemName: "frying.pan.fill")
            .font(.system(size: 13, weight: .bold))
            .foregroundStyle(Color.white)
            .frame(width: 30, height: 30)
            .background(Circle().fill(LinearGradient(colors: [Color.plum, Color.tomato],
                                                     startPoint: .topLeading, endPoint: .bottomTrailing)))
            .accessibilityHidden(true)
    }
}

/// Three dots bouncing in turn while the chef "types". Static under Reduce Motion.
private struct ChefTypingIndicator: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 8) {
            TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { timeline in
                let time = timeline.date.timeIntervalSinceReferenceDate
                HStack(spacing: 5) {
                    ForEach(0..<3, id: \.self) { index in
                        Circle()
                            .fill(Color.plum.opacity(0.75))
                            .frame(width: 8, height: 8)
                            .offset(y: reduceMotion ? 0 : -4 * max(0, sin(time * 6 - Double(index) * 0.8)))
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(Color.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            Text("Şef düşünüyor…")
                .font(.caption)
                .foregroundStyle(Color.inkSoft)
        }
        .padding(.leading, 38)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Şef yazıyor")
        .accessibilityIdentifier("chef_chat_typing")
    }
}
