import NeYesemCore
import SwiftUI
import UIKit

/// "Barkodla Ekle": keep scanning packages; each one lands in the tray with its package size,
/// then "Dolaba ekle" saves everything at once. Unknown barcodes are named once and remembered.
/// Push it inside an existing `NavigationStack`.
///
/// - Parameter onDone: called after the tray was added to the pantry; pops this screen when `nil`.
struct BarcodeScanView: View {
    @Environment(KitchenStore.self) private var store
    @Environment(AppAnalytics.self) private var analytics
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let onDone: (() -> Void)?

    @State private var session = BarcodeScanSession.makeDefault()
    @State private var manualCode = ""
    @State private var manualError: String?
    @State private var didInjectMock = false
    @State private var confirmingLeave = false
    @State private var commitTick = 0
    @FocusState private var manualFocused: Bool

    init(onDone: (() -> Void)? = nil) {
        self.onDone = onDone
    }

    private var isLookingUp: Bool { !session.pendingCodes.isEmpty }

    private var cameraUsable: Bool { !PantryInputLaunchHooks.isUITesting && BarcodeCameraView.isUsable }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                scannerArea
                VStack(alignment: .leading, spacing: Space.s5) {
                    manualEntry
                    if !session.pendingCodes.isEmpty { pendingRow }
                    PantryTrayList(
                        tray: session.tray,
                        emptyHint: String(appLocalized: "Okuttuğun ürünler burada birikir. Miktarı − / + ile ayarla, sonra hepsini tek seferde ekle."),
                        onStep: { id, steps in session.step(id, by: steps) },
                        onRemove: { id in session.remove(id) }
                    )
                }
                .screenMargin()
                .padding(.vertical, Space.s5)
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .readableContentWidth()
        .background(Color.paper.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) {
            // Closed while a lookup runs, or the product being looked up would miss the commit.
            PantryTrayCommitBar(count: session.tray.count, action: commit)
                .disabled(isLookingUp)
                .readableContentWidth()
        }
        .navigationTitle("Barkodla Ekle")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(!session.tray.isEmpty)
        // Swiping the sheet down would drop the scanned tray without the "Kapat" question.
        .interactiveDismissDisabled(!session.tray.isEmpty || isLookingUp)
        .toolbar {
            if !session.tray.isEmpty {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") { confirmingLeave = true }
                        .accessibilityIdentifier("barcode_close")
                }
            }
        }
        .confirmationDialog("Okuttukların henüz dolabında değil", isPresented: $confirmingLeave, titleVisibility: .visible) {
            if !isLookingUp {
                Button("\(session.tray.count) ürünü ekle ve kapat", action: commit)
            }
            Button("Eklemeden kapat", role: .destructive, action: finish)
            Button("Vazgeç", role: .cancel) {}
        }
        .sheet(item: unknownBinding) { barcode in
            UnknownBarcodeSheet(
                barcode: barcode,
                onSave: { name, quantity, unit in session.name(barcode, as: name, quantity: quantity, unit: unit) },
                onSkip: { session.skipUnknown() }
            )
        }
        .sensoryFeedback(.success, trigger: session.addTick)
        .sensoryFeedback(.warning, trigger: session.warningTick)
        .sensoryFeedback(.success, trigger: commitTick)
        .task {
            guard !didInjectMock, let code = PantryInputLaunchHooks.mockBarcode else { return }
            didInjectMock = true
            session.handle(code, force: true)
        }
    }

    private var unknownBinding: Binding<UnknownBarcode?> {
        Binding(
            get: { session.unknown },
            set: { newValue in
                if newValue == nil, session.unknown != nil { session.skipUnknown() }
            }
        )
    }

    // MARK: Scanner

    /// Camera edge to edge (no corners) with a thin `ink` viewfinder frame; without a usable
    /// camera, a short explanation in its place.
    @ViewBuilder
    private var scannerArea: some View {
        if cameraUsable {
            BarcodeCameraView(isActive: session.unknown == nil && !confirmingLeave) { code in
                session.handle(code)
            }
            .frame(height: Self.cameraHeight)
            .frame(maxWidth: .infinity)
            .clipped()
            .overlay { viewfinder }
            .overlay(alignment: .bottom) { toast }
            .accessibilityLabel("Barkod kamerası")
            .accessibilityHint("Paketin barkodunu kameraya göster")
        } else {
            VStack(alignment: .leading, spacing: 0) {
                unavailableNote
                Rule(.hair)
            }
            .overlay(alignment: .bottom) { toast }
        }
    }

    private static let cameraHeight: CGFloat = 260

    private var viewfinder: some View {
        GeometryReader { proxy in
            Rectangle()
                .strokeBorder(Color.ink, lineWidth: Rule.heavyWidth)
                .frame(width: proxy.size.width * 0.7, height: proxy.size.height * 0.4)
                .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var unavailableNote: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            Text(BarcodeCameraView.isSupported ? "Kameraya ulaşamadık" : "Bu cihazda canlı barkod okuma yok")
                .typeStyle(.title2)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text(BarcodeCameraView.isSupported
                 ? String(appLocalized: "Kamera izni kapalı olabilir. Ayarlar > Ne Yesem? bölümünden izin verebilir ya da barkodu aşağıya yazabilirsin.")
                 : String(appLocalized: "Barkodun altındaki rakamları aşağıya yazman yeterli, gerisini biz hallederiz."))
                .typeStyle(.reading)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            if BarcodeCameraView.isSupported, let settings = URL(string: UIApplication.openSettingsURLString) {
                Button("Ayarları aç") { openURL(settings) }
                    .buttonStyle(TextButtonStyle())
                    .accessibilityIdentifier("barcode_open_settings")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .screenMargin()
        .padding(.vertical, Space.s5)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("barcode_unavailable")
    }

    @ViewBuilder
    private var toast: some View {
        if let name = session.lastAddedName {
            ShelfToast(message: String(appLocalized: "\(name) eklendi"))
                .padding(.horizontal, Space.s5)
                .padding(.bottom, Space.s3)
                .shelfToastTransition(reduceMotion: reduceMotion)
                .id(session.addTick)
                .task(id: session.addTick) {
                    try? await Task.sleep(nanoseconds: 1_800_000_000)
                    guard !Task.isCancelled else { return }
                    withAnimation(Motion.appear.animation(reduceMotion: reduceMotion)) { session.clearToast() }
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("barcode_toast")
        }
    }

    // MARK: Manual entry

    private var manualEntry: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            HStack(spacing: Space.s2) {
                TextField("Barkodu elle yaz", text: $manualCode)
                    .typeStyle(.body)
                    .keyboardType(.numberPad)
                    .focused($manualFocused)
                    .accessibilityIdentifier("barcode_manual_field")
                Button("Ekle", action: submitManual)
                    .buttonStyle(TextButtonStyle())
                    .disabled(manualCode.trimmingCharacters(in: .whitespaces).isEmpty)
                    .padding(.trailing, Space.s3)
                    .accessibilityIdentifier("barcode_manual_submit")
            }
            .shelfFieldSurface()
            if let manualError {
                Label(manualError, systemImage: "exclamationmark.circle")
                    .typeStyle(.footnote)
                    .foregroundStyle(Color.accent)
            }
        }
    }

    private var pendingRow: some View {
        LoadingLine(text: session.pendingCodes.count == 1
                    ? String(appLocalized: "Ürün aranıyor…")
                    : String(appLocalized: "\(session.pendingCodes.count) ürün aranıyor…"))
            .accessibilityIdentifier("barcode_pending")
    }

    // MARK: Actions

    private func submitManual() {
        if session.handle(manualCode, force: true) {
            manualCode = ""
            manualError = nil
            manualFocused = false
        } else {
            manualError = String(appLocalized: "Barkod 8, 12 ya da 13 rakamdan oluşur.")
        }
    }

    private func commit() {
        guard !session.tray.isEmpty, !isLookingUp else { return }
        let added = store.addInventoryBatch(session.tray.additions)
        analytics.log(.pantryItemAdded(count: added, source: "barcode"))
        session.clearTray()
        commitTick += 1
        finish()
    }

    private func finish() {
        if let onDone {
            onDone()
        } else {
            dismiss()
        }
    }
}
