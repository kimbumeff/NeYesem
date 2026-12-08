import NeYesemCore
import SwiftUI

/// "Barkodla Ekle": keep scanning packages; each one lands in the tray with its package size,
/// then "Dolaba ekle" saves everything at once. Unknown barcodes are named once and remembered.
/// Push it inside an existing `NavigationStack`.
///
/// - Parameter onDone: called after the tray was added to the pantry; pops this screen when `nil`.
struct BarcodeScanView: View {
    @Environment(KitchenStore.self) private var store
    @Environment(AppAnalytics.self) private var analytics
    @Environment(\.dismiss) private var dismiss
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

    private var cameraUsable: Bool { !PantryInputLaunchHooks.isUITesting && BarcodeCameraView.isUsable }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                scannerArea
                manualEntry
                if !session.pendingCodes.isEmpty { pendingRow }
                PantryTrayList(
                    tray: session.tray,
                    emptyHint: String(localized: "Okuttuğun ürünler burada birikir. Miktarı − / + ile ayarla, sonra hepsini tek seferde ekle."),
                    onStep: { id, steps in session.step(id, by: steps) },
                    onRemove: { id in session.remove(id) }
                )
            }
            .padding(20)
        }
        .scrollDismissesKeyboard(.interactively)
        .readableContentWidth()
        .background(PaperBackdrop().ignoresSafeArea())
        .safeAreaInset(edge: .bottom) {
            PantryTrayCommitBar(count: session.tray.count, action: commit)
                .readableContentWidth()
        }
        .navigationTitle("Barkodla Ekle")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(!session.tray.isEmpty)
        .toolbar {
            if !session.tray.isEmpty {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") { confirmingLeave = true }
                        .accessibilityIdentifier("barcode_close")
                }
            }
        }
        .confirmationDialog("Okuttukların henüz dolabında değil", isPresented: $confirmingLeave, titleVisibility: .visible) {
            Button("\(session.tray.count) ürünü ekle ve kapat", action: commit)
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

    @ViewBuilder
    private var scannerArea: some View {
        if cameraUsable {
            BarcodeCameraView(isActive: session.unknown == nil && !confirmingLeave) { code in
                session.handle(code)
            }
            .frame(height: 260)
            .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
            .overlay(alignment: .bottom) { toast }
            .overlay(
                RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.5), lineWidth: 1)
            )
            .softShadow()
            .accessibilityLabel("Barkod kamerası")
            .accessibilityHint("Paketin barkodunu kameraya göster")
        } else {
            unavailableCard
                .overlay(alignment: .bottom) { toast }
        }
    }

    private var unavailableCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: "barcode.viewfinder")
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(Color.tomato)
                .accessibilityHidden(true)
            Text(BarcodeCameraView.isSupported ? "Kameraya ulaşamadık" : "Bu cihazda canlı barkod okuma yok")
                .font(.display(20))
                .foregroundStyle(Color.ink)
            Text(BarcodeCameraView.isSupported
                 ? String(localized: "Kamera izni kapalı olabilir. Ayarlar > Ne Yesem? bölümünden izin verebilir ya da barkodu aşağıya yazabilirsin.")
                 : String(localized: "Barkodun altındaki rakamları aşağıya yazman yeterli, gerisini biz hallederiz."))
                .font(.subheadline)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
        .padding(18)
        .cardSurface()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("barcode_unavailable")
    }

    @ViewBuilder
    private var toast: some View {
        if let name = session.lastAddedName {
            Label("\(name) eklendi", systemImage: "checkmark.circle.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.paper)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Color.olive, in: Capsule())
                .padding(.bottom, 12)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .id(session.addTick)
                .task(id: session.addTick) {
                    try? await Task.sleep(nanoseconds: 1_800_000_000)
                    guard !Task.isCancelled else { return }
                    withAnimation(.easeOut(duration: 0.2)) { session.clearToast() }
                }
                .accessibilityIdentifier("barcode_toast")
        }
    }

    // MARK: Manual entry

    private var manualEntry: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: "number")
                    .foregroundStyle(Color.inkSoft)
                    .accessibilityHidden(true)
                TextField("Barkodu elle yaz", text: $manualCode)
                    .keyboardType(.numberPad)
                    .focused($manualFocused)
                    .accessibilityIdentifier("barcode_manual_field")
                Button("Ekle", action: submitManual)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.tomato)
                    .disabled(manualCode.trimmingCharacters(in: .whitespaces).isEmpty)
                    .frame(minWidth: 44, minHeight: 44)
                    .accessibilityIdentifier("barcode_manual_submit")
            }
            .padding(.leading, 12)
            .padding(.trailing, 6)
            .background(Color.well, in: RoundedRectangle(cornerRadius: Theme.buttonRadius, style: .continuous))
            if let manualError {
                Text(manualError)
                    .font(.footnote)
                    .foregroundStyle(Color.tomato)
            }
        }
    }

    private var pendingRow: some View {
        HStack(spacing: 10) {
            ProgressView()
            Text(session.pendingCodes.count == 1 ? "Ürün aranıyor…" : "\(session.pendingCodes.count) ürün aranıyor…")
                .font(.subheadline)
                .foregroundStyle(Color.inkSoft)
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(Color.well, in: RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("barcode_pending")
    }

    // MARK: Actions

    private func submitManual() {
        if session.handle(manualCode, force: true) {
            manualCode = ""
            manualError = nil
            manualFocused = false
        } else {
            manualError = String(localized: "Barkod 8, 12 ya da 13 rakamdan oluşur.")
        }
    }

    private func commit() {
        guard !session.tray.isEmpty else { return }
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
