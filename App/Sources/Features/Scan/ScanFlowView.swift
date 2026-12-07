import NeYesemCore
import os
import PhotosUI
import SwiftUI
import UIKit

private let scanLogger = Logger(subsystem: "com.neyesem.app", category: "Scan")

/// "Fotoğrafla Tara": the user picks or takes up to five photos, we send them to the vision model
/// and show the results on `ScanReviewView`. Nothing is written to the pantry from here.
struct ScanFlowView: View {
    @Environment(AIClient.self) private var aiClient
    let onDone: () -> Void

    private enum Phase: Equatable {
        case idle
        case scanning
        case failed(AIServiceError)
    }

    private struct PickedPhoto: Identifiable {
        let id = UUID()
        let image: UIImage
    }

    private static let maxPhotos = 5
    private static let isUITesting = ProcessInfo.processInfo.arguments.contains("-uiTesting")

    @State private var photos: [PickedPhoto] = []
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var phase: Phase = .idle
    @State private var scanTask: Task<Void, Never>?
    @State private var scannedItems: [ScannedItem] = []
    @State private var showReview = false
    @State private var showCamera = false
    @State private var showPaywall = false
    @State private var photoNotice: String?

    init(onDone: @escaping () -> Void) {
        self.onDone = onDone
    }

    private var isScanning: Bool { phase == .scanning }
    private var remainingSlots: Int { max(Self.maxPhotos - photos.count, 0) }
    private var cameraAvailable: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                intro
                sourceButtons
                if !photos.isEmpty { photoStrip }
                statusMessages
            }
            .padding(20)
        }
        .background(PaperBackdrop().ignoresSafeArea())
        .safeAreaInset(edge: .bottom) { bottomBar }
        .navigationTitle("Fotoğrafla Tara")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(isScanning)
        .onChange(of: pickerItems) { handlePickerSelection() }
        .onDisappear { if isScanning { cancelScan() } }
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker { image in addPhotos([image]) }
                .ignoresSafeArea()
        }
        .sheet(isPresented: $showPaywall) { PaywallView() }
        .navigationDestination(isPresented: $showReview) {
            ScanReviewView(items: scannedItems, onDone: onDone)
        }
    }

    // MARK: Sections

    private var intro: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: -10) {
                ForEach(Array(["🥛", "🍅", "🥚", "🧀"].enumerated()), id: \.offset) { _, emoji in
                    Text(emoji)
                        .font(.system(size: 24))
                        .frame(width: 46, height: 46)
                        .background(Circle().fill(Color.card))
                        .overlay(Circle().strokeBorder(Color.rule, lineWidth: 1))
                        .softShadow()
                }
                Image(systemName: "camera.viewfinder")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(Color.white)
                    .frame(width: 46, height: 46)
                    .background(Circle().fill(Theme.tomatoGradient))
                    .padding(.leading, 18)
            }
            .accessibilityHidden(true)
            .padding(.bottom, 4)
            Text("Fotoğraftan ekle")
                .font(.display(28))
                .foregroundStyle(Color.ink)
            Text("Dolabının, buzdolabının ya da market poşetinin fotoğrafını çek. Ürünleri biz bulalım, eklemeden önce sen kontrol et.")
                .font(.subheadline)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var sourceButtons: some View {
        VStack(spacing: 12) {
            if cameraAvailable {
                Button {
                    showCamera = true
                } label: {
                    Label("Fotoğraf çek", systemImage: "camera")
                }
                .buttonStyle(SecondaryButtonStyle())
                .disabled(isScanning || remainingSlots == 0)
                .accessibilityIdentifier("scan_camera")
            }

            PhotosPicker(
                selection: $pickerItems,
                maxSelectionCount: max(remainingSlots, 1),
                matching: .images
            ) {
                Label("Galeriden seç", systemImage: "photo.on.rectangle")
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(isScanning || remainingSlots == 0)
            .accessibilityIdentifier("scan_gallery")

            if Self.isUITesting {
                Button("Örnek fotoğrafla dene", action: scanSample)
                    .buttonStyle(SecondaryButtonStyle())
                    .disabled(isScanning)
                    .accessibilityIdentifier("scan_sample")
            }

            Text("En fazla \(Self.maxPhotos) fotoğraf. Etiketler okunur olursa miktarları da doldururuz.")
                .font(.footnote)
                .foregroundStyle(Color.inkSoft)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var photoStrip: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeading(title: "Seçilen fotoğraflar", trailing: "\(photos.count) / \(Self.maxPhotos)",
                           symbol: "photo.stack.fill", tint: .saffron)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(photos) { photo in
                        thumbnail(photo)
                    }
                }
                .padding(.vertical, 4)
            }
        }
    }

    private func thumbnail(_ photo: PickedPhoto) -> some View {
        Image(uiImage: photo.image)
            .resizable()
            .scaledToFill()
            .frame(width: 96, height: 96)
            .clipShape(RoundedRectangle(cornerRadius: Theme.tileRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.tileRadius, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.6), lineWidth: 2)
            )
            .softShadow()
            .overlay(alignment: .topTrailing) {
                if !isScanning {
                    Button {
                        removePhoto(photo.id)
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Color.paper)
                            .frame(width: 24, height: 24)
                            .background(Color.tomato, in: Circle())
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .offset(x: 10, y: -10)
                    .accessibilityLabel("Fotoğrafı kaldır")
                }
            }
            .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private var statusMessages: some View {
        if let photoNotice {
            noticeCard(photoNotice, symbol: "photo")
        }
        if case let .failed(error) = phase {
            VStack(alignment: .leading, spacing: 6) {
                noticeCard(error.message, symbol: "exclamationmark.circle")
                if error == .signInRequired {
                    Text("Giriş yaptıktan sonra buraya dönüp taramaya devam edebilirsin.")
                        .font(.footnote)
                        .foregroundStyle(Color.inkSoft)
                }
            }
        }
        if !aiClient.isAvailable {
            noticeCard(AIServiceError.notConfigured.message, symbol: "info.circle")
        }
    }

    private func noticeCard(_ text: String, symbol: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .foregroundStyle(Color.tomato)
                .accessibilityHidden(true)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(16)
        .cardSurface()
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var bottomBar: some View {
        VStack(spacing: 10) {
            if isScanning {
                scanningState
            } else {
                if let remaining = aiClient.remainingUses(.photoScan) {
                    Text("Bu dönem \(remaining) ücretsiz tarama hakkın var.")
                        .font(.footnote)
                        .foregroundStyle(Color.inkSoft)
                }
                Button {
                    startScan(with: photos.map(\.image))
                } label: {
                    Text(photos.isEmpty ? "Tara" : "\(photos.count) fotoğrafı tara")
                }
                .buttonStyle(PrimaryButtonStyle(color: canScan ? .tomato : .inkSoft))
                .disabled(!canScan)
                .accessibilityIdentifier("scan_start")
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(Color.paper.ignoresSafeArea())
    }

    private var scanningState: some View {
        VStack(spacing: 12) {
            HStack(spacing: 14) {
                FoodHopAnimation(symbols: ["camera.fill", "carrot.fill", "drop.fill"], size: 18)
                Text("Fotoğraflar inceleniyor…")
                    .font(.display(18))
                    .foregroundStyle(Color.ink)
            }
            .frame(maxWidth: .infinity, minHeight: 52)
            .accessibilityElement(children: .combine)
            Button("Vazgeç", action: cancelScan)
                .buttonStyle(SecondaryButtonStyle())
                .accessibilityIdentifier("scan_cancel")
        }
    }

    private var canScan: Bool {
        !photos.isEmpty && !isScanning && aiClient.isAvailable
    }

    // MARK: Photos

    private func addPhotos(_ images: [UIImage]) {
        let added = images.map { PickedPhoto(image: $0) }
        photos = Array((photos + added).prefix(Self.maxPhotos))
        if phase != .scanning { phase = .idle }
    }

    private func removePhoto(_ id: UUID) {
        photos = photos.filter { $0.id != id }
    }

    private func handlePickerSelection() {
        let selection = pickerItems
        guard !selection.isEmpty else { return }
        pickerItems = []
        Task { await loadPicked(selection) }
    }

    private func loadPicked(_ selection: [PhotosPickerItem]) async {
        var loaded: [UIImage] = []
        var failures = 0
        for item in selection {
            do {
                if let data = try await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                    loaded.append(image)
                } else {
                    failures += 1
                }
            } catch {
                scanLogger.error("Photo load failed: \(String(describing: error), privacy: .public)")
                failures += 1
            }
        }
        photoNotice = failures > 0 ? "Bazı fotoğraflar açılamadı. Başka bir fotoğraf seçebilirsin." : nil
        addPhotos(loaded)
    }

    // MARK: Scanning

    /// UI-test hook: scans one generated placeholder, since PhotosPicker cannot be driven in tests.
    private func scanSample() {
        startScan(with: [Self.samplePhoto()])
    }

    private func startScan(with images: [UIImage]) {
        guard !images.isEmpty, !isScanning else { return }
        phase = .scanning
        scanTask = Task { await runScan(images) }
    }

    private func runScan(_ images: [UIImage]) async {
        let data = await ScanImageDownscaler.jpegData(from: images)
        guard !Task.isCancelled else { return }
        guard !data.isEmpty else {
            phase = .failed(.nothingFound)
            return
        }
        do {
            let items = try await aiClient.scan(images: data)
            guard !Task.isCancelled else { return }
            scannedItems = items
            phase = .idle
            scanTask = nil
            showReview = true
        } catch {
            guard !Task.isCancelled else { return }
            handle(error)
        }
    }

    private func handle(_ error: Error) {
        scanTask = nil
        guard let aiError = error as? AIServiceError else {
            scanLogger.error("Scan failed: \(String(describing: error), privacy: .public)")
            phase = .failed(.unavailable)
            return
        }
        phase = .failed(aiError)
        if case .quotaExceeded = aiError {
            showPaywall = true
        }
    }

    private func cancelScan() {
        scanTask?.cancel()
        scanTask = nil
        phase = .idle
    }

    private static func samplePhoto() -> UIImage {
        let size = CGSize(width: 800, height: 600)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            UIColor(hex: 0xF5EFE4).setFill()
            context.fill(CGRect(origin: .zero, size: size))
            UIColor(hex: 0xC2412B).setFill()
            context.fill(CGRect(x: 120, y: 180, width: 160, height: 260))
            UIColor(hex: 0x5B6B33).setFill()
            context.fill(CGRect(x: 340, y: 260, width: 300, height: 180))
        }
    }
}

// MARK: - Image preparation

/// Downscales photos before upload (max 1600 px on the long edge, JPEG quality 0.7, AI_SPEC §18).
private enum ScanImageDownscaler {
    static let maxDimension: CGFloat = 1600
    static let quality: CGFloat = 0.7

    static func jpegData(from images: [UIImage]) async -> [Data] {
        await Task.detached(priority: .userInitiated) {
            images.compactMap { ScanImageDownscaler.jpeg($0) }
        }.value
    }

    static func jpeg(_ image: UIImage) -> Data? {
        let width = image.size.width * image.scale
        let height = image.size.height * image.scale
        let longest = max(width, height)
        guard longest > 0 else { return nil }
        let factor = min(1, maxDimension / longest)
        let target = CGSize(width: (width * factor).rounded(), height: (height * factor).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: target, format: format)
        return renderer.jpegData(withCompressionQuality: quality) { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
    }
}

// MARK: - Camera

/// Minimal camera capture. Only shown when the device has a camera.
private struct CameraPicker: UIViewControllerRepresentable {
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
