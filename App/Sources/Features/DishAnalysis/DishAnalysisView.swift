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
    @State private var showsSimilar = false
    @State private var showsPaywall = false
    @State private var notice: String?

    private static let isUITesting = ProcessInfo.processInfo.arguments.contains("-uiTesting")
    private static let logger = Logger(subsystem: "com.neyesem.app", category: "DishAnalysis")

    /// Shows "Kapat" in the toolbar; only for modal presentation (a pushed screen has "Geri").
    private let showsCloseButton: Bool

    init(history: DishAnalysisHistory? = nil, showsCloseButton: Bool = false) {
        _history = State(initialValue: history ?? DishAnalysisHistory.makeDefault())
        self.showsCloseButton = showsCloseButton
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                DishHeader()
                photoCard
                if let notice { noticeText(notice) }
                if let analysis {
                    DishNutritionCard(analysis: analysis)
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                    similarSection(for: analysis)
                }
                if !history.records.isEmpty { historySection }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
            .animation(.spring(response: 0.45, dampingFraction: 0.85), value: analysis)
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
        .safeAreaInset(edge: .bottom) { bottomPanel.readableContentWidth() }
        .onAppear { history.loadIfNeeded() }
        .onDisappear { cancelAnalysis() }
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

    private var photoCard: some View {
        VStack(spacing: 14) {
            ZStack {
                if let photo {
                    Color.well
                        .overlay {
                            Image(uiImage: photo)
                                .resizable()
                                .scaledToFill()
                        }
                        .accessibilityElement()
                        .accessibilityLabel("Seçilen tabak fotoğrafı")
                        .accessibilityIdentifier("dish_photo")
                } else {
                    placeholder
                }
            }
            .frame(height: 230)
            .frame(maxWidth: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))

            HStack(spacing: 10) {
                if cameraAvailable {
                    Button {
                        showsCamera = true
                    } label: {
                        Label("Fotoğraf çek", systemImage: "camera.fill")
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    .accessibilityIdentifier("dish_camera")
                }
                PhotosPicker(selection: $pickerItem, matching: .images, photoLibrary: .shared()) {
                    Label("Galeriden seç", systemImage: "photo.on.rectangle")
                        .font(.system(.headline, design: .rounded, weight: .semibold))
                        .foregroundStyle(Color.tomato)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(Color.tomato.opacity(0.11),
                                    in: RoundedRectangle(cornerRadius: Theme.buttonRadius, style: .continuous))
                }
                .buttonStyle(PressableCardStyle())
                .accessibilityIdentifier("dish_gallery")
            }
            .disabled(isLoading)

            if Self.isUITesting {
                // PhotosPicker and the camera cannot be driven in UI tests.
                Button("Örnek tabakla dene") { useSamplePhoto() }
                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                    .foregroundStyle(Color.plum)
                    .accessibilityIdentifier("dish_sample")
            }
        }
        .padding(14)
        .cardSurface()
    }

    private var placeholder: some View {
        ZStack {
            LinearGradient(colors: [Color.saffron.opacity(0.22), Color.tomato.opacity(0.14)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            VStack(spacing: 10) {
                ZStack {
                    Circle().fill(Color.card).frame(width: 84, height: 84).softShadow()
                    Image(systemName: "fork.knife.circle.fill")
                        .font(.system(size: 44, weight: .semibold))
                        .foregroundStyle(Color.tomato)
                }
                Text("Tabağını yukarıdan, aydınlık bir yerde çek.")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.inkSoft)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func noticeText(_ text: String) -> some View {
        Label(text, systemImage: "info.circle.fill")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Color.inkSoft)
            .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: Similar recipes

    @ViewBuilder
    private func similarSection(for analysis: DishAnalysis) -> some View {
        let similar = DishRecipeMatcher.similarRecipes(to: analysis, in: store.allRecipes)
        VStack(alignment: .leading, spacing: 12) {
            Button {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { showsSimilar.toggle() }
            } label: {
                HStack {
                    Label("Benzer tarifleri göster", systemImage: "book.fill")
                    Spacer()
                    Image(systemName: "chevron.down")
                        .rotationEffect(.degrees(showsSimilar ? 180 : 0))
                }
                .font(.system(.headline, design: .rounded, weight: .bold))
                .foregroundStyle(Color.ink)
                .padding(16)
                .cardSurface(radius: 16)
            }
            .buttonStyle(PressableCardStyle())
            .accessibilityIdentifier("dish_similar")
            .accessibilityValue(showsSimilar ? String(localized: "Açık") : String(localized: "Kapalı"))

            if showsSimilar {
                if similar.isEmpty {
                    Text("Katalogda buna benzeyen bir tarif bulamadık. Tarifler sekmesinde arayabilirsin.")
                        .font(.subheadline)
                        .foregroundStyle(Color.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 4)
                        .accessibilityIdentifier("dish_similar_empty")
                } else {
                    VStack(spacing: 0) {
                        ForEach(similar) { recipe in
                            NavigationLink {
                                RecipeDetailView(recipe: recipe, source: "dish_analysis")
                            } label: {
                                RecipeRow(match: store.match(for: recipe), thumbnailSize: 60)
                                    .padding(.horizontal, 14)
                            }
                            .buttonStyle(PressableCardStyle())
                            .accessibilityIdentifier("dish_similar_\(recipe.id)")
                            if recipe.id != similar.last?.id {
                                Divider().padding(.leading, 88)
                            }
                        }
                    }
                    .padding(.vertical, 6)
                    .cardSurface(radius: 16)
                }
            }
        }
    }

    // MARK: History

    private var historySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: String(localized: "Geçmiş analizler"), trailing: "\(history.records.count)",
                           symbol: "clock.arrow.circlepath", tint: .plum)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(history.records) { record in
                        DishHistoryTile(record: record, thumbnail: history.thumbnail(for: record)) {
                            show(record)
                        }
                        .contextMenu {
                            Button(role: .destructive) {
                                withAnimation { history.delete(record) }
                            } label: {
                                Label("Sil", systemImage: "trash")
                            }
                        }
                    }
                }
                .padding(.vertical, 6)
                .padding(.horizontal, 2)
            }
        }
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
                analyzeButton
            case .idle:
                if !isOnline { OfflineNoticeCard() }
                analyzeButton
            }
            Text(remainingText)
                .font(.footnote)
                .monospacedDigit()
                .foregroundStyle(Color.inkSoft)
                .accessibilityIdentifier("dish_remaining")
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

    private var analyzeButton: some View {
        Button(action: startAnalysis) {
            Label(analysis == nil ? "Analiz et" : "Yeniden analiz et", systemImage: "sparkles")
        }
        .buttonStyle(PrimaryButtonStyle(color: .tomato))
        .disabled(photo == nil || isLoading || !isOnline)
        .accessibilityIdentifier("dish_analyze")
    }

    private var loadingCard: some View {
        VStack(spacing: 14) {
            HStack(spacing: 14) {
                FoodHopAnimation(symbols: ["fork.knife", "flame.fill", "leaf.fill"], size: 18)
                    .frame(width: 92)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Tabağına bakıyorum…")
                        .font(.system(.subheadline, design: .rounded, weight: .bold))
                        .foregroundStyle(Color.ink)
                    Text("Yemeği ve porsiyonu tahmin ediyorum.")
                        .font(.caption)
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
        .padding(16)
        .cardSurface()
        .transition(.opacity.combined(with: .move(edge: .bottom)))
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
            Label(errorMessage(error), systemImage: "exclamationmark.triangle.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.tomato)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("dish_error")
            if case .unavailable = error, isOnline, let code = AIDiagnostics.lastFailure {
                Text("Kod: \(code)")
                    .font(.caption2.monospaced())
                    .foregroundStyle(Color.inkSoft)
                    .textSelection(.enabled)
            }
            if case .quotaExceeded = error {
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

    private func errorMessage(_ error: AIServiceError) -> String {
        if case .nothingFound = error {
            return String(localized: "Fotoğrafta bir yemek seçemedik. Tabağı yukarıdan ve daha aydınlık çekmeyi dene.")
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
        guard let remaining: Int = ai.remainingUses(.dishAnalysis) else { return String(localized: "Sınırsız analiz hakkın var.") }
        if remaining <= 0 { return String(localized: "Bu ayki ücretsiz analiz hakkın doldu.") }
        return String(localized: "Bu ay \(remaining) ücretsiz analiz hakkın kaldı.")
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
                notice = String(localized: "Bu fotoğraf açılamadı. Başka bir fotoğraf seçebilirsin.")
                return
            }
            setPhoto(image, data: data)
        } catch {
            Self.logger.error("Dish photo load failed: \(String(describing: error), privacy: .public)")
            notice = String(localized: "Fotoğraf yüklenemedi. Lütfen tekrar dene.")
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
            let result = try await ai.analyzeDish(jpeg: jpeg)
            guard !Task.isCancelled else { return }
            phase = .idle
            showsSimilar = false
            withAnimation { analysis = result }
            await history.add(result, photo: jpeg)
        } catch {
            guard !Task.isCancelled else { return }
            let aiError = (error as? AIServiceError) ?? .unavailable
            phase = .failed(aiError)
            if case .quotaExceeded = aiError { showsPaywall = true }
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
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: "camera.macro")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(Color.white)
                .accessibilityHidden(true)
            Text("Tabağında ne var?")
                .font(.display(28, weight: .bold))
                .foregroundStyle(Color.white)
                .accessibilityAddTraits(.isHeader)
            Text("Fotoğrafını çek; yemeği, porsiyonu ve besin değerlerini tahmin edelim.")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.white.opacity(0.92))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(LinearGradient(colors: [Color.saffron, Color.tomato, Color.plum],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(alignment: .topTrailing) {
                    Image(systemName: "chart.pie.fill")
                        .font(.system(size: 64, weight: .bold))
                        .foregroundStyle(Color.white.opacity(0.16))
                        .rotationEffect(.degrees(-12))
                        .offset(x: -14, y: 14)
                        .accessibilityHidden(true)
                }
                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        }
        .softShadow(strength: 1.4)
        .padding(.top, 8)
    }
}

private struct DishHistoryTile: View {
    let record: DishAnalysisRecord
    let thumbnail: UIImage?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                Group {
                    if let thumbnail {
                        Color.well.overlay {
                            Image(uiImage: thumbnail)
                                .resizable()
                                .scaledToFill()
                        }
                    } else {
                        LinearGradient(colors: [Color.saffron.opacity(0.35), Color.tomato.opacity(0.25)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing)
                            .overlay {
                                Image(systemName: "fork.knife")
                                    .font(.system(size: 22, weight: .semibold))
                                    .foregroundStyle(Color.white)
                            }
                    }
                }
                .frame(width: 112, height: 86)
                .clipShape(RoundedRectangle(cornerRadius: Theme.tileRadius, style: .continuous))

                Text(record.analysis.dishName)
                    .font(.system(.subheadline, design: .rounded, weight: .bold))
                    .foregroundStyle(Color.ink)
                    .lineLimit(1)
                Text("\(record.analysis.nutrition.kcal) kcal · \(record.createdAt.formatted(.dateTime.day().month(.abbreviated)))")
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(Color.inkSoft)
                    .lineLimit(1)
            }
            .frame(width: 112, alignment: .leading)
            .padding(8)
            .cardSurface(radius: 16)
        }
        .buttonStyle(PressableCardStyle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Analizi yeniden gösterir")
        .accessibilityIdentifier("dish_history_item")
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
