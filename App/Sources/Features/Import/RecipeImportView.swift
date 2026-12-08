import NeYesemCore
import SwiftUI

/// "Tarif içe aktar": paste a link (recipe sites, Instagram/YouTube) or recipe text; we read the
/// page's structured data or let the AI tidy it up, then show an editable preview that saves
/// into "Tariflerim". Lives inside the caller's `NavigationStack`: push it, or present it as
/// `NavigationStack { RecipeImportView(showsCloseButton: true) }`.
///
/// `initialText` pre-fills the field (e.g. text or a link handed over from a share sheet).
struct RecipeImportView: View {
    @Environment(AIClient.self) private var ai
    /// Optional so the view still works where no monitor is injected (previews).
    @Environment(NetworkMonitor.self) private var network: NetworkMonitor?
    @Environment(\.dismiss) private var dismiss

    @State private var input: String
    @State private var phase: ImportPhase = .idle
    @State private var importTask: Task<Void, Never>?
    @State private var result: ImportedRecipe?
    @State private var savedTitle: String?
    @State private var showsPaywall = false
    @FocusState private var isEditorFocused: Bool

    /// Shows "Kapat" in the toolbar; only for modal presentation (a pushed screen has "Geri").
    private let showsCloseButton: Bool

    init(initialText: String? = nil, showsCloseButton: Bool = false) {
        _input = State(initialValue: initialText ?? "")
        self.showsCloseButton = showsCloseButton
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                ImportHeader()
                if let savedTitle { savedBanner(savedTitle) }
                inputCard
                sourcesCard
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .readableContentWidth()
        .paperBackground()
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("Tarif içe aktar")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if showsCloseButton {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Kapat") { close() }
                        .foregroundStyle(Color.ink)
                        .accessibilityIdentifier("import_close")
                }
            }
        }
        .safeAreaInset(edge: .bottom) { bottomPanel.readableContentWidth() }
        .navigationDestination(item: $result) { imported in
            RecipeImportPreviewView(imported: imported) { recipe in
                didSave(recipe)
            }
        }
        .sheet(isPresented: $showsPaywall) { PaywallView(source: "import") }
        .onDisappear {
            // Leaving the screen (back / close) stops a running import; pushing the preview
            // happens only after the import finished.
            if result == nil { cancel() }
        }
    }

    // MARK: Sections

    private var inputCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: String(localized: "Bağlantı ya da metin"), symbol: "link", tint: .olive)
            ZStack(alignment: .topLeading) {
                if input.isEmpty {
                    Text("https://… ya da tarifin kendisi: malzemeler ve yapılışı")
                        .font(.body)
                        .foregroundStyle(Color.inkSoft.opacity(0.8))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 8)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                TextEditor(text: $input)
                    .font(.body)
                    .foregroundStyle(Color.ink)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 150, maxHeight: 260)
                    .focused($isEditorFocused)
                    .textInputAutocapitalization(.sentences)
                    .accessibilityLabel("Tarif bağlantısı ya da metni")
                    .accessibilityIdentifier("import_input")
            }
            .padding(10)
            .background(Color.well, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .disabled(isLoading)

            HStack(spacing: 10) {
                PasteButton(payloadType: String.self) { strings in
                    guard let pasted = strings.first else { return }
                    Task { @MainActor in input = pasted }
                }
                .buttonBorderShape(.capsule)
                .labelStyle(.titleAndIcon)
                .tint(Color.olive)
                .disabled(isLoading)
                .accessibilityIdentifier("import_paste")

                Spacer(minLength: 0)
                if !input.isEmpty && !isLoading {
                    Button("Temizle") {
                        input = ""
                        phase = .idle
                    }
                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                    .foregroundStyle(Color.inkSoft)
                    .accessibilityIdentifier("import_clear")
                }
            }
        }
        .padding(16)
        .cardSurface()
    }

    private var sourcesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: String(localized: "Neleri okuyabilirim?"), symbol: "sparkles", tint: .saffron)
            ImportSourceRow(symbol: "globe", tint: .olive, title: String(localized: "Tarif siteleri"),
                            detail: String(localized: "Bağlantıyı yapıştır; sayfadaki tarifi doğrudan okurum."))
            ImportSourceRow(symbol: "play.rectangle.fill", tint: .tomato, title: String(localized: "Instagram ve YouTube"),
                            detail: String(localized: "Açıklamadaki tarifi kopyalayıp yapıştırman en iyisi."))
            ImportSourceRow(symbol: "note.text", tint: .plum, title: String(localized: "Notların"),
                            detail: String(localized: "Defterindeki ya da mesajdaki tarifi olduğu gibi yapıştır."))
            Text("Kaydetmeden önce her şeyi düzenleyebilirsin.")
                .font(.footnote)
                .foregroundStyle(Color.inkSoft)
        }
        .padding(16)
        .cardSurface()
    }

    private func savedBanner(_ title: String) -> some View {
        Label {
            Text("“\(title)” Tariflerine eklendi.")
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "checkmark.seal.fill")
        }
        .font(.system(.subheadline, design: .rounded, weight: .bold))
        .foregroundStyle(Color.olive)
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.olive.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("import_saved_banner")
        .transition(.move(edge: .top).combined(with: .opacity))
    }

    // MARK: Bottom panel

    @ViewBuilder
    private var bottomPanel: some View {
        VStack(spacing: 10) {
            switch phase {
            case let .loading(stage):
                loadingCard(stage)
            case let .failed(failure):
                errorCard(failure)
                if !isOnline, offlineMessage(for: failure) == nil { OfflineNoticeCard() }
                submitButton
            case .idle:
                if !isOnline { OfflineNoticeCard() }
                submitButton
            }
            Text(remainingText)
                .font(.footnote)
                .monospacedDigit()
                .foregroundStyle(Color.inkSoft)
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("import_remaining")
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

    private var submitButton: some View {
        Button(action: start) {
            Label("Tarifi getir", systemImage: "arrow.down.doc.fill")
        }
        .buttonStyle(PrimaryButtonStyle(color: .tomato))
        .disabled(!canSubmit)
        .accessibilityIdentifier("import_submit")
    }

    private func loadingCard(_ stage: RecipeImportStage) -> some View {
        VStack(spacing: 14) {
            HStack(spacing: 14) {
                FoodHopAnimation(symbols: ["book.fill", "carrot.fill", "frying.pan.fill"], size: 18)
                    .frame(width: 92)
                VStack(alignment: .leading, spacing: 2) {
                    Text(stage.message)
                        .font(.system(.subheadline, design: .rounded, weight: .bold))
                        .foregroundStyle(Color.ink)
                    Text("Bu birkaç saniye sürebilir.")
                        .font(.caption)
                        .foregroundStyle(Color.inkSoft)
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("import_loading")
            Button("Vazgeç", action: cancel)
                .buttonStyle(SecondaryButtonStyle())
                .accessibilityIdentifier("import_cancel")
        }
        .padding(16)
        .cardSurface()
        .transition(.opacity.combined(with: .move(edge: .bottom)))
    }

    @ViewBuilder
    private func errorCard(_ failure: RecipeImportFailure) -> some View {
        if let offlineText = offlineMessage(for: failure) {
            OfflineNoticeCard(message: offlineText)
        } else {
            onlineErrorCard(failure)
        }
    }

    /// Calm offline text when the failure is most likely just the missing connection, else nil.
    private func offlineMessage(for failure: RecipeImportFailure) -> String? {
        guard !isOnline else { return nil }
        switch failure {
        case .fetchFailed:
            return OfflineCopy.recipeImport
        case let .ai(error) where error.isLikelyOffline(isOnline: isOnline):
            return OfflineCopy.ai
        default:
            return nil
        }
    }

    private func onlineErrorCard(_ failure: RecipeImportFailure) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(failure.message, systemImage: "exclamationmark.triangle.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.tomato)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("import_error")
            if case .ai(.unavailable) = failure, isOnline, let code = AIDiagnostics.lastFailure {
                Text("Kod: \(code)")
                    .font(.caption2.monospaced())
                    .foregroundStyle(Color.inkSoft)
                    .textSelection(.enabled)
            }
            if case .ai(.quotaExceeded) = failure {
                Button("Planlara göz at") { showsPaywall = true }
                    .buttonStyle(SecondaryButtonStyle())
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

    // MARK: State

    private var isLoading: Bool {
        if case .loading = phase { return true }
        return false
    }

    /// Treated as online when no monitor is injected.
    private var isOnline: Bool { network?.isOnline ?? true }

    private var canSubmit: Bool {
        isOnline && !isLoading && !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var remainingText: String {
        let base: String = String(localized: "Tarif sitelerindeki bağlantılar hakkından düşmez.")
        guard let remaining: Int = ai.remainingUses(.recipeImport) else { return base }
        if remaining <= 0 { return String(localized: "Bu ayki ücretsiz AI düzenleme hakkın doldu. \(base)") }
        return String(localized: "Bu ay \(remaining) ücretsiz AI düzenleme hakkın kaldı.")
    }

    // MARK: Actions

    private func start() {
        guard let classified = RecipeImportInput.classify(input) else { return }
        isEditorFocused = false
        importTask?.cancel()
        AIDiagnostics.lastFailure = nil
        withAnimation { savedTitle = nil }
        phase = .loading(.readingPage)
        if case .text = classified { phase = .loading(.writingRecipe) }
        importTask = Task { await runImport(classified) }
    }

    private func runImport(_ classified: RecipeImportInput) async {
        let importer = RecipeImporter(ai: ai)
        do {
            let imported = try await importer.run(classified) { stage in
                if !Task.isCancelled { phase = .loading(stage) }
            }
            guard !Task.isCancelled else { return }
            phase = .idle
            result = imported
        } catch {
            guard !Task.isCancelled else { return }
            let failure = (error as? RecipeImportFailure) ?? .ai(.unavailable)
            phase = .failed(failure)
            if case .ai(.quotaExceeded) = failure { showsPaywall = true }
        }
        importTask = nil
    }

    private func cancel() {
        importTask?.cancel()
        importTask = nil
        phase = .idle
    }

    /// Pops the preview (clearing the destination item is the only pop) and shows the banner.
    private func didSave(_ recipe: Recipe) {
        result = nil
        input = ""
        withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { savedTitle = recipe.title }
    }

    private func close() {
        importTask?.cancel()
        dismiss()
    }
}

// MARK: - Supporting views

private enum ImportPhase {
    case idle
    case loading(RecipeImportStage)
    case failed(RecipeImportFailure)
}

private struct ImportHeader: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: "square.and.arrow.down.on.square.fill")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(Color.white)
                .accessibilityHidden(true)
            Text("Beğendiğin tarifi getir")
                .font(.display(28, weight: .bold))
                .foregroundStyle(Color.white)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text("Bir bağlantı ya da tarif metni yapıştır; düzenleyip Tariflerine ekleyelim.")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.white.opacity(0.92))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(LinearGradient(colors: [Color.olive, Color.saffron],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(alignment: .bottomTrailing) {
                    Image(systemName: "book.pages.fill")
                        .font(.system(size: 70, weight: .bold))
                        .foregroundStyle(Color.white.opacity(0.15))
                        .rotationEffect(.degrees(-10))
                        .offset(x: -12, y: -8)
                        .accessibilityHidden(true)
                }
                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        }
        .softShadow(strength: 1.4)
        .padding(.top, 8)
    }
}

private struct ImportSourceRow: View {
    let symbol: String
    let tint: Color
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 34, height: 34)
                .background(tint.opacity(0.13), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(.subheadline, design: .rounded, weight: .bold))
                    .foregroundStyle(Color.ink)
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(Color.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}
