import AVFoundation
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
    @Environment(AppAnalytics.self) private var analytics
    /// Optional so the view still works where no monitor is injected (previews).
    @Environment(NetworkMonitor.self) private var network: NetworkMonitor?
    @Environment(\.openURL) private var openURL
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
    @State private var deviceOnly = false
    @State private var showReview = false
    @State private var showCamera = false
    @State private var showPaywall = false
    @State private var photoNotice: String?
    /// Camera permission was denied or restricted: explain and offer Settings (like barcode/voice).
    @State private var cameraDenied = false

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
            VStack(alignment: .leading, spacing: Space.s6) {
                intro
                if !photos.isEmpty { photoStrip }
                sourceButtons
                statusMessages
            }
            .screenMargin()
            .padding(.vertical, Space.s5)
        }
        .readableContentWidth()
        .background(Color.paper.ignoresSafeArea())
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
            ScanReviewView(items: scannedItems, source: mode, deviceOnly: deviceOnly, onDone: onDone)
        }
    }

    // MARK: Sections

    private var intro: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            Text(mode.headline)
                .typeStyle(.title1)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(mode.intro)
                .typeStyle(.reading)
                .foregroundStyle(Color.inkSoft)
                .frame(maxWidth: Theme.readingWidth, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Two large ruled actions (camera, gallery), then the sample link and the limit note.
    private var sourceButtons: some View {
        VStack(alignment: .leading, spacing: 0) {
            Rule(.hair)
            if cameraAvailable {
                Button(action: openCamera) {
                    ScanSourceRow(title: String(appLocalized: "Fotoğraf çek"), symbol: "camera")
                }
                .buttonStyle(PressableRowStyle())
                .disabled(isScanning || remainingSlots == 0)
                .accessibilityIdentifier("scan_camera")
                Rule(.hair)
            }

            PhotosPicker(
                selection: $pickerItems,
                maxSelectionCount: max(remainingSlots, 1),
                matching: .images
            ) {
                ScanSourceRow(title: String(appLocalized: "Galeriden seç"), symbol: "photo.on.rectangle")
            }
            .buttonStyle(PressableRowStyle())
            .disabled(isScanning || remainingSlots == 0)
            .accessibilityIdentifier("scan_gallery")
            Rule(.hair)

            if !photos.isEmpty && aiClient.hasPremium {
                Button {
                    startScan(with: photos.map(\.image), local: true)
                } label: {
                    ScanSourceRow(title: String(appLocalized: "Ürün adlarını cihazda oku"), symbol: "text.viewfinder")
                }
                .buttonStyle(PressableRowStyle())
                .disabled(isScanning)
                .accessibilityIdentifier("scan_local")
                Text("Fiş veya ambalajdaki tanıdık adları arar. Fotoğraf gönderilmez, AI hakkın eksilmez.")
                    .typeStyle(.footnote)
                    .foregroundStyle(Color.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if Self.isUITesting {
                Button("Örnek fotoğrafla dene", action: scanSample)
                    .buttonStyle(TextButtonStyle())
                    .disabled(isScanning)
                    .padding(.top, Space.s2)
                    .accessibilityIdentifier("scan_sample")
            }

            Text(mode.limitNote)
                .typeStyle(.footnote)
                .foregroundStyle(Color.inkSoft)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Space.s3)
        }
    }

    /// Picked photos, uncropped and unframed, in a horizontal strip.
    private var photoStrip: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            HStack(alignment: .firstTextBaseline) {
                Kicker(String(appLocalized: "Seçilen fotoğraflar"))
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: Space.s2)
                Text(verbatim: "\(photos.count)/\(maxPhotos)")
                    .typeStyle(.numeralS)
                    .foregroundStyle(Color.inkSoft)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: Space.s3) {
                    ForEach(photos) { photo in
                        thumbnail(photo)
                    }
                }
            }
        }
    }

    private static let thumbnailHeight: CGFloat = 96

    private func thumbnail(_ photo: PickedPhoto) -> some View {
        Image(uiImage: photo.image)
            .resizable()
            .scaledToFit()
            .frame(height: Self.thumbnailHeight)
            .overlay(alignment: .topTrailing) {
                if !isScanning {
                    Button {
                        removePhoto(photo.id)
                    } label: {
                        Image(systemName: "xmark")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Color.onInk)
                            .frame(width: Space.s6, height: Space.s6)
                            .background(Color.ink, in: Circle())
                            .frame(width: Theme.minHit, height: Theme.minHit)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PressableRowStyle())
                    .accessibilityLabel("Fotoğrafı kaldır")
                }
            }
            .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private var statusMessages: some View {
        if let photoNotice {
            noticeLine(photoNotice, symbol: "photo")
        }
        if cameraDenied {
            cameraDeniedNote
        }
        // Offline, a failed request shows the calm offline note below instead of a provider error.
        if case let .failed(error) = phase, !error.isLikelyOffline(isOnline: isOnline) {
            VStack(alignment: .leading, spacing: Space.s2) {
                noticeLine(error.message, symbol: "exclamationmark.circle")
                // Same short code the chef shows, so testers can tell us what failed.
                if error == .unavailable, let code = AIDiagnostics.lastFailure {
                    Text(verbatim: code)
                        .typeStyle(.footnote)
                        .foregroundStyle(Color.inkSoft)
                        .lineLimit(2)
                        .textSelection(.enabled)
                        .accessibilityIdentifier("scan_error_code")
                }
                if error == .signInRequired {
                    Text("Giriş yaptıktan sonra buraya dönüp taramaya devam edebilirsin.")
                        .typeStyle(.footnote)
                        .foregroundStyle(Color.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        if aiClient.hasPremium && (!isOnline || !aiClient.isAvailable) {
            noticeLine(String(appLocalized: "Bulut taraması kullanılamıyor. Ürün adlarını cihazda okuyabilirsin."), symbol: "text.viewfinder")
        }
    }

    private var cameraDeniedNote: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            noticeLine(
                String(appLocalized: "Kamera izni kapalı. Ayarlar > Ne Yesem? bölümünden izin verebilir ya da galeriden fotoğraf seçebilirsin."),
                symbol: "camera"
            )
            if let settings = URL(string: UIApplication.openSettingsURLString) {
                Button("Ayarları aç") { openURL(settings) }
                    .buttonStyle(TextButtonStyle())
                    .accessibilityIdentifier("scan_open_settings")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("scan_camera_denied")
    }

    /// Opens the system camera only with permission; a denied permission would show a black camera.
    private func openCamera() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            cameraDenied = false
            showCamera = true
        case .notDetermined:
            Task {
                let granted = await AVCaptureDevice.requestAccess(for: .video)
                cameraDenied = !granted
                showCamera = granted
            }
        default:
            cameraDenied = true
        }
    }

    /// Glyph + text, no container (the glyph keeps the message from being colour-only).
    private func noticeLine(_ text: String, symbol: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.s3) {
            Image(systemName: symbol)
                .foregroundStyle(Color.accent)
                .accessibilityHidden(true)
            Text(text)
                .typeStyle(.body)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    /// Bottom action bar: quota line + the screen's single coral "Tara"; while scanning, a
    /// loading line and "Vazgeç".
    private var bottomBar: some View {
        VStack(spacing: 0) {
            Rule(.hair)
            VStack(alignment: .leading, spacing: Space.s3) {
                if isScanning {
                    scanningState
                } else {
                    if aiClient.hasPremium {
                    Button {
                        startScan(with: photos.map(\.image))
                    } label: {
                        Text(photos.isEmpty ? mode.startTitle(photoCount: 0) : String(appLocalized: "AI ile tara"))
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(!canScan)
                    .accessibilityIdentifier("scan_start")
                    } else if photos.isEmpty {
                        Text(String(appLocalized: "Fotoğraf seçip cihazda oku. Yalnızca görünen ürün adlarını tanır."))
                            .typeStyle(.footnote)
                    } else {
                        Button {
                            startScan(with: photos.map(\.image), local: true)
                        } label: {
                            Text("Ürün adlarını cihazda oku")
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        .accessibilityIdentifier("scan_local")
                    }
                }
            }
            .padding(.horizontal, Theme.screenMargin)
            .padding(.vertical, Space.s4)
        }
        .background(Color.paper.ignoresSafeArea())
    }

    private var scanningState: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            LoadingLine(text: deviceOnly ? String(appLocalized: "Ürün adları cihazda okunuyor…") : mode.scanningText)
                .frame(minHeight: Theme.minHit)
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
                scanLogger.error("Photo load failed: \(String(describing: error), privacy: .private)")
                failures += 1
            }
        }
        photoNotice = failures > 0 ? String(appLocalized: "Bazı fotoğraflar açılamadı. Başka bir fotoğraf seçebilirsin.") : nil
        addPhotos(loaded)
    }

    // MARK: Scanning

    /// UI-test hook: scans one generated placeholder, since PhotosPicker cannot be driven in tests.
    private func scanSample() {
        if !aiClient.hasPremium || ProcessInfo.processInfo.arguments.contains("-printedFoodSample") {
            let image = UIGraphicsImageRenderer(size: CGSize(width: 640, height: 280)).image { ctx in
                UIColor.white.setFill()
                ctx.fill(CGRect(x: 0, y: 0, width: 640, height: 280))
                ("DOMATES" as NSString).draw(at: CGPoint(x: 45, y: 80), withAttributes:
                    [.font: UIFont.boldSystemFont(ofSize: 90), .foregroundColor: UIColor.black])
            }
            addPhotos([image])
            return
        }
        startScan(with: [Self.samplePhoto()])
    }

    private func startScan(with images: [UIImage], local: Bool = false) {
        guard !images.isEmpty, !isScanning else { return }
        AIDiagnostics.lastFailure = nil
        deviceOnly = local
        photoNotice = nil
        phase = .scanning
        if !local { analytics.log(.scanStarted) }
        scanTask = Task { await runScan(images) }
    }

    private func runScan(_ images: [UIImage]) async {
        let data = await ScanImageDownscaler.jpegData(from: images)
        guard !Task.isCancelled else { return }
        if deviceOnly {
            let items = await PrintedFoodReader().read(data, names: KnowledgeContent.productNames)
            guard !Task.isCancelled else { return }
            phase = .idle
            scanTask = nil
            if items.isEmpty {
                photoNotice = String(appLocalized: "Ürün adı okunamadı. Yazıya yaklaşarak tekrar dene.")
            } else {
                scannedItems = items
                showReview = true
            }
            return
        }
        guard !data.isEmpty else {
            phase = .failed(.nothingFound)
            return
        }
        do {
            let items = try await performScan(data)
            guard !Task.isCancelled else { return }
            scannedItems = items
            analytics.log(.scanSucceeded(count: items.count))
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
            scanLogger.error("Scan failed: \(String(describing: error), privacy: .private)")
            analytics.log(.scanFailed(code: AIServiceError.unavailable.analyticsCode))
            phase = .failed(.unavailable)
            return
        }
        analytics.log(.scanFailed(code: aiError.analyticsCode))
        phase = .failed(aiError)
        if aiClient.shouldOfferPremium(for: aiError) {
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

/// RuledRow action: word (`rowTitle`) left, monochrome symbol right, full-width hit area.
private struct ScanSourceRow: View {
    let title: String
    let symbol: String

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        HStack(spacing: Space.s3) {
            Text(title)
                .typeStyle(.rowTitle)
                .foregroundStyle(isEnabled ? Color.ink : Color.ruleStrong)
            Spacer(minLength: Space.s2)
            Image(systemName: symbol)
                .fontWeight(.medium)
                .foregroundStyle(isEnabled ? Color.ink : Color.ruleStrong)
                .accessibilityHidden(true)
        }
        .padding(.vertical, Space.s4)
        .frame(minHeight: Theme.minRowHeight)
        .contentShape(Rectangle())
    }
}
