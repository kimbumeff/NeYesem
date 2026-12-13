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

/// "Diğer yollar" (pantry-input.md B): an Archivo question, then large ruled rows — word,
/// one-line note, a cobalt "AI" mark where the path uses AI — and the trust line.
private struct PantryInputHubContent: View {
    @Environment(RemoteFlags.self) private var flags
    /// Optional so the hub still works where no monitor is injected (previews).
    @Environment(NetworkMonitor.self) private var network: NetworkMonitor?
    @Environment(\.dismiss) private var dismiss
    let showsClose: Bool
    let finish: () -> Void

    private enum Mode: String, Identifiable, CaseIterable {
        case barcode, receipt, voice, photo

        var id: String { rawValue }

        var title: String {
            switch self {
            case .photo: return String(appLocalized: "Fotoğraf")
            case .barcode: return String(appLocalized: "Barkod")
            case .receipt: return String(appLocalized: "Fiş")
            case .voice: return String(appLocalized: "Sesle")
            }
        }

        var subtitle: String {
            switch self {
            case .photo: return String(appLocalized: "Dolabın ya da tezgahın fotoğrafı")
            case .barcode: return String(appLocalized: "Paketleri art arda okut")
            case .receipt: return String(appLocalized: "Market fişini çek, hepsi gelsin")
            case .voice: return String(appLocalized: "“İki kilo domates…” de, yeter")
            }
        }

        var usesAI: Bool { self == .photo || self == .receipt }

        var symbol: String {
            switch self {
            case .photo: return "camera"
            case .barcode: return "barcode.viewfinder"
            case .receipt: return "doc.text.viewfinder"
            case .voice: return "mic"
            }
        }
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

    /// Treated as online when no monitor is injected.
    private var isOnline: Bool { network?.isOnline ?? true }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.s6) {
                header
                VStack(alignment: .leading, spacing: Space.s2) {
                    ForEach(modes) { mode in
                        modeLink(mode)
                    }
                }
                Text("Hiçbir şey onayın olmadan dolabına girmez; eklemeden önce hep listeyi görürsün.")
                    .typeStyle(.footnote)
                    .foregroundStyle(Color.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .screenMargin()
            .padding(.vertical, Space.s5)
        }
        .readableContentWidth()
        .background(Color.paper.ignoresSafeArea())
        .navigationTitle("Diğer yollar")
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
        VStack(alignment: .leading, spacing: Space.s2) {
            Text("Nasıl eklemek istersin?")
                .typeStyle(.title1)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text("En kolayı hangisiyse. Birkaç saniyede dolabın güncel olsun, tarifler ona göre gelsin.")
                .typeStyle(.reading)
                .foregroundStyle(Color.inkSoft)
                .frame(maxWidth: Theme.readingWidth, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func modeLink(_ mode: Mode) -> some View {
        let isOfflineBlocked = mode.usesAI && !isOnline
        return NavigationLink {
            destination(for: mode)
        } label: {
            HubModeRow(
                symbol: mode.symbol,
                title: mode.title,
                note: isOfflineBlocked ? String(appLocalized: "İnternet gelince") : mode.subtitle,
                usesAI: mode.usesAI,
                isEnabled: !isOfflineBlocked
            )
        }
        .buttonStyle(PressableRowStyle())
        .disabled(isOfflineBlocked)
        .accessibilityIdentifier("hub_\(mode.rawValue)")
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
}

/// RuledRow.large: word (`rowTitle`) over a note (`meta`), optional cobalt "AI", trailing arrow.
private struct HubModeRow: View {
    let symbol: String
    let title: String
    let note: String
    let usesAI: Bool
    let isEnabled: Bool

    private static let iconDisc: CGFloat = 44

    var body: some View {
        HStack(alignment: .center, spacing: Space.s3) {
            Image(systemName: symbol)
                .imageScale(.large)
                .fontWeight(.semibold)
                .foregroundStyle(isEnabled ? Color.accent : Color.inkSoft)
                .frame(width: Self.iconDisc, height: Self.iconDisc)
                .background(Circle().fill((isEnabled ? Color.accent : Color.inkSoft).opacity(0.12)))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Space.s1) {
                Text(title)
                    .typeStyle(.rowTitle)
                    .foregroundStyle(isEnabled ? Color.ink : Color.inkSoft)
                Text(note)
                    .typeStyle(.meta)
                    .foregroundStyle(Color.inkSoft)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: Space.s2)
            if usesAI {
                Text("AI")
                    .typeStyle(.footnote)
                    .fontWeight(.semibold)
                    .foregroundStyle(isEnabled ? Color.cobalt : Color.ruleStrong)
                    .padding(.horizontal, Space.s2)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color.paper))
                    .accessibilityHidden(true)
            }
            Image(systemName: "arrow.right")
                .imageScale(.small)
                .foregroundStyle(isEnabled ? Color.ink : Color.ruleStrong)
                .accessibilityHidden(true)
        }
        .padding(.vertical, Space.s4)
        .padding(.horizontal, Space.s4)
        .frame(minHeight: Theme.minRowHeight)
        .cardSurface()
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(verbatim: "\(title). \(note)"))
    }
}
