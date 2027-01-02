import NeYesemCore
import os
import PhotosUI
import SwiftUI
import UIKit

/// "Tabağımı analiz et": photo of a cooked plate → AI estimate of the dish and its nutrition,
/// similar catalog recipes and a local history. Lives inside the caller's `NavigationStack`: push
/// it, or present it as `NavigationStack { DishAnalysisView(showsCloseButton: true) }`. It owns its
/// history store, so no app-level wiring is needed beyond the usual environment.
struct DishAnalysisView: View {
    @Environment(AIClient.self) private var ai
    @Environment(KitchenStore.self) private var store
    /// Optional so the view still works where no monitor is injected (previews).
    @Environment(NetworkMonitor.self) private var network: NetworkMonitor?
    @Environment(\.dismiss) private var dismiss

    @State private var history: DishAnalysisHistory
    @State private var photo: UIImage?
    /// Original image data for the history thumbnail.
    @State private var photoData: Data?
    @State private var pickerItem: PhotosPickerItem?
    @State private var showsCamera = false
    @State private var phase: DishPhase = .idle
    @State private var analysisTask: Task<Void, Never>?
    @State private var analysis: DishAnalysis?
    @State private var dishQuery = ""
    @State private var showsSimilar = false
    @State private var showsPaywall = false
    @State private var notice: String?
    @State private var hasLegacy = DishAnalysisHistory.hasLegacyHistory
    @State private var removeLegacy = false

    private static let isUITesting = ProcessInfo.processInfo.arguments.contains("-uiTesting")
    /// The photo plate: one and a half `Plate.l`.
    private static let photoDiameter: CGFloat = (Plate.l.diameter ?? Space.s16) * 1.5
    private static let logger = Logger(subsystem: "com.neyesem.app", category: "DishAnalysis")

    /// Shows "Kapat" in the toolbar; only for modal presentation (a pushed screen has "Geri").
    private let showsCloseButton: Bool

    init(history: DishAnalysisHistory? = nil, showsCloseButton: Bool = false) {
        _history = State(initialValue: history ?? DishAnalysisHistory.makeDefault())
        self.showsCloseButton = showsCloseButton
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.sectionGap) {
                deviceDish
                if ai.hasPremium {
                    DishHeader()
                    photoBlock
                }
                if let notice { noticeText(notice) }
                if let message = history.userMessage { noticeText(message) }
                if hasLegacy {
                    Button("Eski cihaz geçmişini sil", role: .destructive) { removeLegacy = true }
                        .confirmationDialog("Eski cihaz geçmişini sil", isPresented: $removeLegacy, titleVisibility: .visible) {
                            Button("Sil", role: .destructive) {
                                do {
                                    try DishAnalysisHistory.removeLegacyHistory()
                                    hasLegacy = false
                                } catch {
                                    notice = String(appLocalized: "Kayıt silinemedi. Tekrar dene.")
                                }
                            }
                            Button("Vazgeç", role: .cancel) {}
                        } message: {
                            Text("Önceki sürümde bu cihazda tutulan hesapla ilişkisiz tüm analizler ve küçük fotoğraflar silinir. Bu işlem geri alınamaz.")
                        }
                }
                if let analysis {
                    DishNutritionCard(analysis: analysis)
                        .transition(.opacity)
                    similarSection(for: analysis)
                }
                if !history.records.isEmpty { historySection }
            }
            .screenMargin()
            .padding(.top, Space.s4)
            .padding(.bottom, Space.s6)
            .motion(.appear, value: analysis)
        }
        .readableContentWidth()
        .paperBackground()
        .navigationTitle("Tabak analizi")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if showsCloseButton {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Kapat") { close() }
                        .foregroundStyle(Color.ink)
                        .accessibilityIdentifier("dish_close")
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { if ai.hasPremium { bottomPanel.readableContentWidth() } }
        .onAppear { history.loadIfNeeded() }
        .onDisappear { cancelAnalysis() }
        .onChange(of: ai.consentRevision) { _, _ in
            cancelAnalysis()
            photo = nil
            photoData = nil
            analysis = nil
            phase = .idle
        }
        .onChange(of: pickerItem) { _, item in
        guard let item else { return }
        pickerItem = nil
        Task { await loadPicked(item) }
        }
        .fullScreenCover(isPresented: $showsCamera) {
        DishCameraPicker { image in setPhoto(image, data: image.jpegData(compressionQuality: 0.9)) }
            .ignoresSafeArea()
        }
        .sheet(isPresented: $showsPaywall) { PaywallView(source: "dish_analysis") }
    }

    // MARK: Photo

    /// The photo sits in a plate circle (the only geometric device for food images).
    private var photoBlock: some View {
        VStack(alignment: .leading, spacing: Space.s4) {
            HStack {
                Spacer(minLength: 0)
                photoPlate
                Spacer(minLength: 0)
            }

            ViewThatFits(in: .horizontal) {
                HStack(spacing: Space.s2) { photoButtons }
                VStack(spacing: Space.s2) { photoButtons }
            }
            .disabled(isLoading)

            if Self.isUITesting {
                // PhotosPicker and the camera cannot be driven in UI tests.
                Button("Örnek tabakla dene") { useSamplePhoto() }
                    .buttonStyle(TextButtonStyle())
                    .accessibilityIdentifier("dish_sample")
            }
        }
    }

    @ViewBuilder
    private var photoPlate: some View {
        let diameter = Self.photoDiameter
        if let photo {
            Image(uiImage: photo)
                .resizable()
                .scaledToFill()
                .frame(width: diameter, height: diameter)
                .clipShape(Circle())
                .accessibilityElement()
                .accessibilityLabel("Seçilen tabak fotoğrafı")
                .accessibilityIdentifier("dish_photo")
        } else {
            VStack(spacing: Space.s3) {
                PlateImage(assetName: nil, title: "", size: .l)
                Text("Tabağını yukarıdan, aydınlık bir yerde çek.")
                    .typeStyle(.callout)
                    .foregroundStyle(Color.inkSoft)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
        }
    }

    @ViewBuilder
    private var photoButtons: some View {
        if cameraAvailable {
            Button {
                showsCamera = true
            } label: {
                Text("Fotoğraf çek")
            }
            .buttonStyle(SecondaryButtonStyle())
            .accessibilityIdentifier("dish_camera")
        }
        PhotosPicker(selection: $pickerItem, matching: .images, photoLibrary: .shared()) {
            Text("Galeriden seç")
        }
        .buttonStyle(SecondaryButtonStyle())
        .accessibilityIdentifier("dish_gallery")
    }

    private func noticeText(_ text: String) -> some View {
        Text(verbatim: text)
            .typeStyle(.footnote)
            .foregroundStyle(Color.inkSoft)
            .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: Similar recipes

    @ViewBuilder
    private func similarSection(for analysis: DishAnalysis) -> some View {
        let similar = DishRecipeMatcher.similarRecipes(to: analysis, in: store.allRecipes)
        VStack(alignment: .leading, spacing: 0) {
            Rule(.section)
            Button {
                showsSimilar.toggle()
            } label: {
                HStack(spacing: Space.s2) {
                    Text("Benzer tarifleri göster")
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.down")
                        .font(.footnote.weight(.semibold))
                        .rotationEffect(.degrees(showsSimilar ? 180 : 0))
                        .accessibilityHidden(true)
                }
            }
            .buttonStyle(TextButtonStyle())
            .accessibilityIdentifier("dish_similar")
            .accessibilityValue(showsSimilar ? String(appLocalized: "Açık") : String(appLocalized: "Kapalı"))

            if showsSimilar {
                if similar.isEmpty {
                    Text("Katalogda buna benzeyen bir tarif bulamadık. Tarifler sekmesinde arayabilirsin.")
                        .typeStyle(.callout)
                        .foregroundStyle(Color.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("dish_similar_empty")
                } else {
                    ForEach(similar) { recipe in
                        NavigationLink {
                            RecipeDetailView(recipe: recipe, source: "dish_analysis")
                        } label: {
                            RuledRecipeRow(match: store.match(for: recipe), detail: .missingCount)
                        }
                        .buttonStyle(PressableRowStyle())
                        .accessibilityIdentifier("dish_similar_\(recipe.id)")
                    }
                }
            }
        }
        .motion(.state, value: showsSimilar)
    }

    // MARK: History

    private var historySection: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            SectionHeader(String(appLocalized: "Geçmiş analizler"), count: history.records.count)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: Space.s5) {
                    ForEach(history.records) { record in
                        DishHistoryTile(record: record, thumbnail: history.thumbnail(for: record)) {
                            show(record)
                        }
                        .contextMenu {
                            Button(role: .destructive) {
                                history.delete(record)
                            } label: {
                                Label("Sil", systemImage: "trash")
                            }
                        }
                    }
                }
                .padding(.vertical, Space.s1)
            }
        }
    }

    // MARK: Bottom panel

    private var bottomPanel: some View {
        FolioBottomBar {
            switch phase {
            case .loading:
                workingLine
            case let .failed(error):
                errorBlock(error)
                if !isOnline, !error.isLikelyOffline(isOnline: isOnline) { OfflineNoticeCard() }
                remainingLine
                analyzeButton
            case .idle:
                if !isOnline { OfflineNoticeCard() }
                remainingLine
                analyzeButton
            }
        }
        .motion(.appear, value: isLoading)
    }

    private var remainingLine: some View {
        Text(remainingText)
            .typeStyle(.footnote)
            .monospacedDigit()
            .foregroundStyle(Color.inkSoft)
            .accessibilityIdentifier("dish_remaining")
    }

    private var analyzeButton: some View {
        Button(action: startAnalysis) {
            Text(analysis == nil ? LocalizedStringKey("Analiz et") : LocalizedStringKey("Yeniden analiz et"))
        }
        .buttonStyle(PrimaryButtonStyle())
        .disabled(photo == nil || isLoading || !isOnline)
        .accessibilityIdentifier("dish_analyze")
    }

    /// AIWorking line (chef.md §Üretim pattern): cobalt line, note, "Vazgeç".
    private var workingLine: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            HStack(alignment: .top, spacing: Space.s3) {
                ProgressView()
                    .tint(Color.cobalt)
                VStack(alignment: .leading, spacing: Space.s1) {
                    Text("Tabağına bakıyorum…")
                        .typeStyle(.callout)
                        .foregroundStyle(Color.cobalt)
                    Text("Yemeği ve porsiyonu tahmin ediyorum.")
                        .typeStyle(.footnote)
                        .foregroundStyle(Color.inkSoft)
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("dish_loading")
            Button("Vazgeç", action: cancelAnalysis)
                .buttonStyle(SecondaryButtonStyle())
                .accessibilityIdentifier("dish_cancel")
        }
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
            FolioErrorLine(message: errorMessage(error), code: diagnosticCode(for: error))
                .accessibilityIdentifier("dish_error")
            if ai.shouldOfferPremium(for: error) {
                Button("Planlara göz at") { showsPaywall = true }
                    .buttonStyle(TextButtonStyle())
            }
        }
    }

    private func diagnosticCode(for error: AIServiceError) -> String? {
        guard case .unavailable = error, isOnline else { return nil }
        return AIDiagnostics.lastFailure
    }

    private func errorMessage(_ error: AIServiceError) -> String {
        if case .nothingFound = error {
            return String(appLocalized: "Fotoğrafta bir yemek seçemedik. Tabağı yukarıdan ve daha aydınlık çekmeyi dene.")
        }
        return error.message
    }

    // MARK: State

    private var isLoading: Bool {
        if case .loading = phase { return true }
        return false
    }

    /// Treated as online when no monitor is injected.
    private var isOnline: Bool { network?.isOnline ?? true }

    private var cameraAvailable: Bool {
        UIImagePickerController.isSourceTypeAvailable(.camera)
    }

    private var remainingText: String {
        String(appLocalized: "Premium bulut hakları ay başında yenilenir. Fotoğraf, fiş ve tabak aynı hakkı paylaşır.")
    }

    private var deviceDish: some View {
        let query = dishQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        let options = store.safeMatches.map(\.recipe).filter {
            !$0.isAiGenerated && ($0.nutrition?.kcal ?? 0) > 0 &&
                (query.isEmpty || TextSearch.matches($0.displayTitle, query: query))
        }.prefix(6)
        return VStack(alignment: .leading, spacing: Space.s3) {
            SectionHeader(String(appLocalized: "Cihazda porsiyon hesabı"))
            Text(String(appLocalized: "Yemeği seç. Değerler tarifin bir porsiyonu için tahminidir. Fotoğraftan ölçüm yapılmaz."))
                .typeStyle(.footnote)
            TextField(String(appLocalized: "Yemek adı"), text: $dishQuery)
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("local_dish_search")
            if options.isEmpty { Text(String(appLocalized: "Besin bilgisi olan tarif bulunamadı.")) }
            ForEach(Array(options)) { recipe in
                NavigationLink {
                    RecipeDetailView(recipe: recipe)
                } label: {
                    Text(verbatim: "\(recipe.displayTitle) · \(recipe.nutrition?.kcal ?? 0) kcal")
                }
            }
        }
    }

    // MARK: Actions

    private func setPhoto(_ image: UIImage, data: Data?) {
        photo = image
        photoData = data
        notice = nil
        phase = .idle
        withAnimation { analysis = nil }
        showsSimilar = false
    }

    private func loadPicked(_ item: PhotosPickerItem) async {
        do {
            guard let data = try await item.loadTransferable(type: Data.self), let image = UIImage(data: data) else {
                notice = String(appLocalized: "Bu fotoğraf açılamadı. Başka bir fotoğraf seçebilirsin.")
                return
            }
            setPhoto(image, data: data)
        } catch {
            Self.logger.error("Dish photo load failed: \(String(describing: error), privacy: .private)")
            notice = String(appLocalized: "Fotoğraf yüklenemedi. Lütfen tekrar dene.")
        }
    }

    private func useSamplePhoto() {
        let image = Self.samplePhoto()
        setPhoto(image, data: image.jpegData(compressionQuality: 0.8))
    }

    private func startAnalysis() {
        guard let photo, !isLoading else { return }
        analysisTask?.cancel()
        AIDiagnostics.lastFailure = nil
        phase = .loading
        let original = photoData
        analysisTask = Task { await runAnalysis(photo, original: original) }
    }

    private func runAnalysis(_ image: UIImage, original: Data?) async {
        let compressed: [Data]
        if let original {
            compressed = await ImageCompressor.jpegData(fromImageData: [original])
        } else {
            compressed = await ImageCompressor.jpegData(from: [image])
        }
        guard !Task.isCancelled else { return }
        guard let jpeg = compressed.first else {
            phase = .failed(.nothingFound)
            return
        }
        do {
            let revision = ai.consentRevision
            let result = try await ai.analyzeDish(jpeg: jpeg)
            guard !Task.isCancelled else { return }
            phase = .idle
            showsSimilar = false
            withAnimation { analysis = result }
            await history.add(result, photo: jpeg) { ai.canComplete(revision) }
        } catch {
            guard !Task.isCancelled else { return }
            let aiError = (error as? AIServiceError) ?? .unavailable
            phase = .failed(aiError)
            if ai.shouldOfferPremium(for: aiError) { showsPaywall = true }
        }
        analysisTask = nil
    }

    private func cancelAnalysis() {
        analysisTask?.cancel()
        analysisTask = nil
        phase = .idle
    }

    private func show(_ record: DishAnalysisRecord) {
        analysisTask?.cancel()
        phase = .idle
        photo = history.thumbnail(for: record)
        photoData = nil
        notice = nil
        showsSimilar = false
        withAnimation { analysis = record.analysis }
    }

    private func close() {
        analysisTask?.cancel()
        dismiss()
    }

    /// A drawn plate for UI tests.
    private static func samplePhoto() -> UIImage {
        let size = CGSize(width: 800, height: 600)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            UIColor(red: 0.96, green: 0.93, blue: 0.88, alpha: 1).setFill()
            context.fill(CGRect(origin: .zero, size: size))
            UIColor.white.setFill()
            context.cgContext.fillEllipse(in: CGRect(x: 180, y: 80, width: 440, height: 440))
            UIColor(red: 0.85, green: 0.30, blue: 0.18, alpha: 1).setFill()
            context.cgContext.fillEllipse(in: CGRect(x: 260, y: 160, width: 280, height: 280))
            UIColor(red: 0.98, green: 0.78, blue: 0.20, alpha: 1).setFill()
            context.cgContext.fillEllipse(in: CGRect(x: 330, y: 230, width: 90, height: 90))
        }
    }
}

// MARK: - Supporting types

private enum DishPhase {
    case idle
    case loading
    case failed(AIServiceError)
}

private struct DishHeader: View {
    var body: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            Text("Tabağında ne var?")
                .typeStyle(.display)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text("Fotoğrafını çek; yemeği, porsiyonu ve besin değerlerini tahmin edelim.")
                .typeStyle(.lede)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Past analysis: photo on a plate, dish name, "480 kcal · 8 Ara".
private struct DishHistoryTile: View {
    let record: DishAnalysisRecord
    let thumbnail: UIImage?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: Space.s1) {
                plate
                Text(verbatim: record.analysis.dishName)
                    .typeStyle(.meta)
                    .foregroundStyle(Color.ink)
                    .lineLimit(1)
                Text("\(record.analysis.nutrition.kcal) kcal · \(record.createdAt.formatted(.dateTime.day().month(.abbreviated)))")
                    .typeStyle(.footnote)
                    .monospacedDigit()
                    .foregroundStyle(Color.inkSoft)
                    .lineLimit(1)
            }
            .frame(width: Self.width, alignment: .leading)
        }
        .buttonStyle(PressableRowStyle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Analizi yeniden gösterir")
        .accessibilityIdentifier("dish_history_item")
    }

    private static let width: CGFloat = (Plate.m.diameter ?? Space.s16) + Space.s10

    @ViewBuilder
    private var plate: some View {
        if let thumbnail {
            let diameter = Plate.m.diameter ?? Space.s16
            Image(uiImage: thumbnail)
                .resizable()
                .scaledToFill()
                .frame(width: diameter, height: diameter)
                .clipShape(Circle())
                .accessibilityHidden(true)
        } else {
            PlateImage(assetName: nil, title: record.analysis.dishName, size: .m)
        }
    }
}

// MARK: - Camera

/// Minimal camera capture; only offered when the device has a camera.
private struct DishCameraPicker: UIViewControllerRepresentable {
    let onCapture: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.allowsEditing = false
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onCapture: onCapture, onFinish: { dismiss() })
    }

    @MainActor
    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        private let onCapture: (UIImage) -> Void
        private let onFinish: () -> Void

        init(onCapture: @escaping (UIImage) -> Void, onFinish: @escaping () -> Void) {
            self.onCapture = onCapture
            self.onFinish = onFinish
        }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            if let image = info[.originalImage] as? UIImage {
                onCapture(image)
            }
            onFinish()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onFinish()
        }
    }
}
