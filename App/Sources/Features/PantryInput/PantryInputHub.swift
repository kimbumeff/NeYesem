import SwiftUI

/// "Dolaba ekle" hub: every effortless way in — photo, barcode, receipt, voice.
///
/// Sheet-ready: `PantryInputHub()` brings its own `NavigationStack` and a close button.
/// To push it into an existing stack use `PantryInputHub(embedded: true)`.
/// - Parameter onDone: called after something was added (the hub dismisses itself when `nil`).
struct PantryInputHub: View {
    @Environment(\.dismiss) private var dismiss
    private let embedded: Bool
    private let onDone: (() -> Void)?

    init(embedded: Bool = false, onDone: (() -> Void)? = nil) {
        self.embedded = embedded
        self.onDone = onDone
    }

    var body: some View {
        if embedded {
            PantryInputHubContent(showsClose: false, finish: finish)
        } else {
            NavigationStack {
                PantryInputHubContent(showsClose: true, finish: finish)
            }
        }
    }

    private func finish() {
        if let onDone {
            onDone()
        } else {
            dismiss()
        }
    }
}

private struct PantryInputHubContent: View {
    @Environment(RemoteFlags.self) private var flags
    @Environment(\.dismiss) private var dismiss
    let showsClose: Bool
    let finish: () -> Void

    private enum Mode: String, Identifiable, CaseIterable {
        case photo, barcode, receipt, voice

        var id: String { rawValue }

        var title: String {
            switch self {
            case .photo: return String(localized: "Fotoğraf")
            case .barcode: return String(localized: "Barkod")
            case .receipt: return String(localized: "Fiş")
            case .voice: return String(localized: "Sesle")
            }
        }

        var subtitle: String {
            switch self {
            case .photo: return String(localized: "Dolabın ya da tezgahın fotoğrafı")
            case .barcode: return String(localized: "Paketleri art arda okut")
            case .receipt: return String(localized: "Market fişini çek, hepsi gelsin")
            case .voice: return String(localized: "“İki kilo domates…” de, yeter")
            }
        }

        var symbol: String {
            switch self {
            case .photo: return "camera.fill"
            case .barcode: return "barcode.viewfinder"
            case .receipt: return "doc.text.viewfinder"
            case .voice: return "mic.fill"
            }
        }

        var tint: Color {
            switch self {
            case .photo: return .tomato
            case .barcode: return .olive
            case .receipt: return .plum
            case .voice: return .saffron
            }
        }

        var usesAI: Bool { self == .photo || self == .receipt }
    }

    private var modes: [Mode] {
        Mode.allCases.filter { mode in
            switch mode {
            case .barcode: return flags.isBarcodeEnabled
            case .receipt: return flags.isReceiptModeEnabled
            case .photo, .voice: return true
            }
        }
    }

    private let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                header
                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(Array(modes.enumerated()), id: \.element.id) { index, mode in
                        NavigationLink {
                            destination(for: mode)
                        } label: {
                            card(mode)
                        }
                        .buttonStyle(PressableCardStyle())
                        .accessibilityIdentifier("hub_\(mode.rawValue)")
                        .staggeredAppear(index)
                    }
                }
                Label("Hiçbir şey onayın olmadan dolabına girmez; eklemeden önce hep listeyi görürsün.", systemImage: "hand.thumbsup.fill")
                    .font(.footnote)
                    .foregroundStyle(Color.inkSoft)
            }
            .padding(20)
        }
        .readableContentWidth()
        .background(PaperBackdrop().ignoresSafeArea())
        .navigationTitle("Dolaba Ekle")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if showsClose {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") { dismiss() }
                        .accessibilityIdentifier("hub_close")
                }
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Nasıl eklemek istersin?")
                .font(.display(28))
                .foregroundStyle(Color.ink)
            Text("En kolayı hangisiyse. Birkaç saniyede dolabın güncel olsun, tarifler ona göre gelsin.")
                .font(.subheadline)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private func destination(for mode: Mode) -> some View {
        switch mode {
        case .photo: ScanFlowView(mode: .photo, onDone: finish)
        case .barcode: BarcodeScanView(onDone: finish)
        case .receipt: ReceiptScanView(onDone: finish)
        case .voice: VoiceAddView(onDone: finish)
        }
    }

    private func card(_ mode: Mode) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                Image(systemName: mode.symbol)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Color.white)
                    .frame(width: 46, height: 46)
                    .background(mode.tint.gradient, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .accessibilityHidden(true)
                Spacer(minLength: 0)
                if mode.usesAI {
                    Text("AI")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(Color.plum)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Color.plum.opacity(0.12), in: Capsule())
                        .accessibilityHidden(true)
                }
            }
            Text(mode.title)
                .font(.display(20))
                .foregroundStyle(Color.ink)
            Text(mode.subtitle)
                .font(.footnote)
                .foregroundStyle(Color.inkSoft)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
        .padding(16)
        .cardSurface()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(mode.title). \(mode.subtitle)")
    }
}
