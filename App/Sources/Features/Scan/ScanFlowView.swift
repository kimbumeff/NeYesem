import NeYesemCore
import os
import PhotosUI
import SwiftUI
import UIKit

private let scanLogger = Logger(subsystem: "com.neyesem.app", category: "Scan")

/// "Fotoğrafla Tara" / "Fişten Ekle": the user picks or takes photos (shelves or a grocery receipt,
/// see `ScanMode`), we send them to the vision model and show the results on `ScanReviewView`.
/// Nothing is written to the pantry from here.
struct ScanFlowView: View {
    @Environment(AIClient.self) private var aiClient
    /// Optional so the view still works where no monitor is injected (previews).
    @Environment(NetworkMonitor.self) private var network: NetworkMonitor?
    let mode: ScanMode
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

    init(mode: ScanMode = .photo, onDone: @escaping () -> Void) {
        self.mode = mode
        self.onDone = onDone
    }

    private var maxPhotos: Int { mode.maxPhotos }
    private var isScanning: Bool { phase == .scanning }
    private var remainingSlots: Int { max(maxPhotos - photos.count, 0) }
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
        .readableContentWidth()
        .background(PaperBackdrop().ignoresSafeArea())
        .safeAreaInset(edge: .bottom) { bottomBar.readableContentWidth() }
        .navigationTitle(mode.navigationTitle)
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(isScanning)
        .onChange(of: pickerItems) { handlePickerSelection() }
        .onDisappear { if isScanning { cancelScan() } }
        .fullScreenCover(isPresented: $showCamera) {
            ScanCameraPicker { image in addPhotos([image]) }
                .ignoresSafeArea()
        }
        .sheet(isPresented: $showPaywall) { PaywallView(source: "scan") }
        .navigationDestination(isPresented: $showReview) {
            ScanReviewView(items: scannedItems, source: mode, onDone: onDone)
        }
    }

    // MARK: Sections

    private var intro: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: -10) {
                ForEach(Array(mode.emojis.enumerated()), id: \.offset) { _, emoji in
                    Text(emoji)
                        .font(.system(size: 24))
                        .frame(width: 46, height: 46)
                        .background(Circle().fill(Color.card))
                        .overlay(Circle().strokeBorder(Color.rule, lineWidth: 1))
                        .softShadow()
                }
                Image(systemName: mode.symbol)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(Color.white)
                    .frame(width: 46, height: 46)
                    .background(Circle().fill(Theme.tomatoGradient))
                    .padding(.leading, 18)
            }
            .accessibilityHidden(true)
            .padding(.bottom, 4)
            Text(mode.headline)
                .font(.display(28))
                .foregroundStyle(Color.ink)
            Text(mode.intro)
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

            Text(mode.limitNote)
                .font(.footnote)
                .foregroundStyle(Color.inkSoft)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var photoStrip: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeading(title: String(localized: "Seçilen fotoğraflar"), trailing: "\(photos.count) / \(maxPhotos)",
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
        // Offline, a failed request shows the calm offline card below instead of a provider error.
        if case let .failed(error) = phase, !error.isLikelyOffline(isOnline: isOnline) {
            VStack(alignment: .leading, spacing: 6) {
                noticeCard(error.message, symbol: "exclamationmark.circle")
                if error == .signInRequired {
                    Text("Giriş yaptıktan sonra buraya dönüp taramaya devam edebilirsin.")
                        .font(.footnote)
                        .foregroundStyle(Color.inkSoft)
                }
            }
        }
        if !isOnline {
            OfflineNoticeCard()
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
                if let remaining: Int = aiClient.remainingUses(mode.feature) {
                    Text(mode == .receipt
                         ? String(localized: "Bu dönem \(remaining) ücretsiz fiş okuma hakkın var.")
                         : String(localized: "Bu dönem \(remaining) ücretsiz tarama hakkın var."))
                        .font(.footnote)
                        .foregroundStyle(Color.inkSoft)
                }
                Button {
                    startScan(with: photos.map(\.image))
                } label: {
                    Text(mode.startTitle(photoCount: photos.count))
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
                Text(mode.scanningText)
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
        !photos.isEmpty && !isScanning && aiClient.isAvailable && isOnline
    }

    /// Treated as online when no monitor is injected.
    private var isOnline: Bool { network?.isOnline ?? true }

    // MARK: Photos

    private func addPhotos(_ images: [UIImage]) {
        let added = images.map { PickedPhoto(image: $0) }
        photos = Array((photos + added).prefix(maxPhotos))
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
        photoNotice = failures > 0 ? String(localized: "Bazı fotoğraflar açılamadı. Başka bir fotoğraf seçebilirsin.") : nil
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
            let items = try await performScan(data)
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

    private func performScan(_ data: [Data]) async throws(AIServiceError) -> [ScannedItem] {
        switch mode {
        case .photo: return try await aiClient.scan(images: data)
        case .receipt: return try await aiClient.scanReceipt(images: data)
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
