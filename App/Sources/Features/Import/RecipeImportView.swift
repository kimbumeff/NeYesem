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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Shows "Kapat" in the toolbar; only for modal presentation (a pushed screen has "Geri").
    private let showsCloseButton: Bool

    init(initialText: String? = nil, showsCloseButton: Bool = false) {
        _input = State(initialValue: initialText ?? "")
        self.showsCloseButton = showsCloseButton
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.sectionGap) {
                ImportHeader()
                if let savedTitle { savedBanner(savedTitle) }
                inputCard
                sourcesCard
            }
            .screenMargin()
            .padding(.bottom, Space.s6)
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
        VStack(alignment: .leading, spacing: Space.s3) {
            SectionHeader(String(appLocalized: "Bağlantı ya da metin"))
            ZStack(alignment: .topLeading) {
                if input.isEmpty {
                    Text("https://… ya da tarifin kendisi: malzemeler ve yapılışı")
                        .typeStyle(.body)
                        .foregroundStyle(Color.inkSoft)
                        .padding(.horizontal, Space.s1)
                        .padding(.vertical, Space.s2)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                TextEditor(text: $input)
                    .typeStyle(.body)
                    .foregroundStyle(Color.ink)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: Self.editorMinHeight, maxHeight: Self.editorMaxHeight)
                    .focused($isEditorFocused)
                    .textInputAutocapitalization(.sentences)
                    .accessibilityLabel("Tarif bağlantısı ya da metni")
                    .accessibilityIdentifier("import_input")
            }
            .padding(Space.s3)
            .background(Color.raised, in: RoundedRectangle(cornerRadius: Radius.control, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                    .strokeBorder(isEditorFocused ? Color.cobalt : Color.ruleStrong, lineWidth: isEditorFocused ? Rule.heavyWidth : 1)
            )
            .disabled(isLoading)

            HStack(spacing: Space.s3) {
                PasteButton(payloadType: String.self) { strings in
                    guard let pasted = strings.first else { return }
                    Task { @MainActor in input = pasted }
                }
                .buttonBorderShape(.roundedRectangle(radius: Radius.control))
                .labelStyle(.titleAndIcon)
                .tint(Color.cobalt)
                .disabled(isLoading)
                .accessibilityIdentifier("import_paste")

                Spacer(minLength: 0)
                if !input.isEmpty && !isLoading {
                    Button("Temizle") {
                        input = ""
                        phase = .idle
                    }
                    .buttonStyle(TextButtonStyle())
                    .accessibilityIdentifier("import_clear")
                }
            }
        }
    }

    /// TextEditor height range (SYSTEM.md §5.13 field, multi-line).
    private static let editorMinHeight: CGFloat = 150
    private static let editorMaxHeight: CGFloat = 260

    private var sourcesCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader(String(appLocalized: "Neleri okuyabilirim?"))
                .padding(.bottom, Space.s1)
            ImportSourceRow(title: String(appLocalized: "Tarif siteleri"),
                            detail: String(appLocalized: "Bağlantıyı yapıştır; sayfadaki tarifi doğrudan okurum."))
            Rule(.hair)
            ImportSourceRow(title: String(appLocalized: "Instagram ve YouTube"),
                            detail: String(appLocalized: "Açıklamadaki tarifi kopyalayıp yapıştırman en iyisi."))
            Rule(.hair)
            ImportSourceRow(title: String(appLocalized: "Notların"),
                            detail: String(appLocalized: "Defterindeki ya da mesajdaki tarifi olduğu gibi yapıştır."))
            Rule(.hair)
            Text("Kaydetmeden önce her şeyi düzenleyebilirsin.")
                .typeStyle(.footnote)
                .foregroundStyle(Color.inkSoft)
                .padding(.top, Space.s3)
        }
    }

    /// "“Mercimek çorbası” tariflerine eklendi." in olive with a check glyph; no fill.
    private func savedBanner(_ title: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.s2) {
            Image(systemName: "checkmark")
                .foregroundStyle(Color.olive)
                .accessibilityHidden(true)
            Text("“\(title)” tariflerine eklendi.")
                .typeStyle(.callout)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, Space.s3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .bottom) { Rule(.hair) }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("import_saved_banner")
        .transition(.opacity)
    }

    // MARK: Bottom panel

    @ViewBuilder
    private var bottomPanel: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            switch phase {
            case let .loading(stage):
                loadingCard(stage)
            case let .failed(failure):
                errorCard(failure)
                if !isOnline, offlineMessage(for: failure) == nil { OfflineNoticeCard() }
                submitButton
            case .idle:
                if !isOnline && !localNoteAvailable { OfflineNoticeCard() }
                submitButton
            }
            Text(remainingText)
                .typeStyle(.footnote)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("import_remaining")
        }
        .motion(.appear, value: isLoading)
        .screenMargin()
        .padding(.vertical, Space.s4)
        .background(alignment: .top) {
            VStack(spacing: 0) {
                Rule(.hair)
                Color.paper
            }
            .ignoresSafeArea()
        }
    }

    private var submitButton: some View {
        Button("Tarifi getir", action: start)
            .buttonStyle(PrimaryButtonStyle())
            .disabled(!canSubmit)
            .accessibilityIdentifier("import_submit")
    }

    private func loadingCard(_ stage: RecipeImportStage) -> some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            VStack(alignment: .leading, spacing: Space.s1) {
                LoadingLine(text: stage.message)
                Text("Bu birkaç saniye sürebilir.")
                    .typeStyle(.caption)
                    .foregroundStyle(Color.inkSoft)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("import_loading")
            Button("Vazgeç", action: cancel)
                .buttonStyle(SecondaryButtonStyle())
                .accessibilityIdentifier("import_cancel")
        }
        .transition(.opacity)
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
        VStack(alignment: .leading, spacing: Space.s2) {
            Kicker(String(appLocalized: "Bir sorun oluştu"), color: .accent)
            Label(failure.message, systemImage: "exclamationmark.circle")
                .typeStyle(.callout)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("import_error")
            if case .ai(.unavailable) = failure, isOnline, let code = AIDiagnostics.lastFailure {
                Text("Kod: \(code)")
                    .font(.caption2.monospaced())
                    .foregroundStyle(Color.inkSoft)
                    .textSelection(.enabled)
            }
            if case let .ai(error) = failure, ai.shouldOfferPremium(for: error) {
                Button("Planlara göz at") { showsPaywall = true }
                    .buttonStyle(SecondaryButtonStyle())
            }
        }
        .padding(.leading, Space.s3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .leading) {
            Rectangle()
                .fill(Color.accent)
                .frame(width: Rule.heavyWidth)
                .accessibilityHidden(true)
        }
    }

    // MARK: State

    private var isLoading: Bool {
        if case .loading = phase { return true }
        return false
    }

    /// Treated as online when no monitor is injected.
    private var isOnline: Bool { network?.isOnline ?? true }

    private var localNoteAvailable: Bool {
        guard input.utf8.count <= 48_000, case let .text(text)? = RecipeImportInput.classify(input) else { return false }
        return ImportedRecipeData.fromNote(text) != nil
    }

    private var canSubmit: Bool {
        !isLoading && !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            (isOnline || localNoteAvailable)
    }

    private var remainingText: String {
        let base: String = String(appLocalized: "Cihazda okunan tarifler AI hakkından düşmez.")
        guard let remaining: Int = ai.remainingUses(.recipeImport) else { return base }
        if remaining <= 0 { return String(appLocalized: "Bu ayki ücretsiz AI düzenleme hakkın doldu. \(base)") }
        return String(appLocalized: "Bu ay \(remaining) ücretsiz AI düzenleme hakkın kaldı.")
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
            if case let .ai(error) = failure, ai.shouldOfferPremium(for: error) { showsPaywall = true }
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
        withAnimation(Motion.appear.animation(reduceMotion: reduceMotion)) { savedTitle = recipe.title }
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

/// Headline section (SYSTEM.md §5.7 `.headline`): heavy rule, Archivo title, meta subtitle.
private struct ImportHeader: View {
    var body: some View {
        SectionHeader(
            String(appLocalized: "Beğendiğin tarifi getir"),
            variant: .headline,
            subtitle: String(appLocalized: "Bir bağlantı ya da tarif metni yapıştır; düzenleyip tariflerine ekleyelim.")
        )
        .padding(.top, Space.s4)
    }
}

/// A source the importer understands: title + one-line explanation, hairline-separated.
private struct ImportSourceRow: View {
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s1) {
            Text(verbatim: title)
                .typeStyle(.rowTitle)
                .foregroundStyle(Color.ink)
            Text(verbatim: detail)
                .typeStyle(.meta)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, Theme.rowPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
