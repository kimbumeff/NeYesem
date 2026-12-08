import Foundation
import SwiftUI

/// "Yenilikler": highlights of this version, shown once after an update. Kicker + Archivo
/// title, then numbered ruled rows (no icon tiles), one coral primary in the bottom bar.
struct WhatsNewSheet: View {
    @Environment(\.dismiss) private var dismiss

    struct Highlight: Identifiable {
        let title: String
        let text: String
        var id: String { title }
    }

    static let highlights: [Highlight] = [
        Highlight(title: String(localized: "Hızlı ekleme"),
                  text: String(localized: "Sık kullandıklarını tek dokunuşla dolabına ekle.")),
        Highlight(title: String(localized: "Son kullanma takibi"),
                  text: String(localized: "Bozulmak üzere olanları zamanında hatırlatırız, israf azalır.")),
        Highlight(title: String(localized: "Barkod, fiş ve sesle ekleme"),
                  text: String(localized: "Barkodu okut, market fişini çek ya da söylemen yeter.")),
        Highlight(title: String(localized: "AI Şef'e sor"),
                  text: String(localized: "Mutfakta aklına takılanı sor; dolabına göre cevap versin.")),
        Highlight(title: String(localized: "Haftalık menü"),
                  text: String(localized: "Haftanın yemeklerini birkaç dokunuşla planla.")),
        Highlight(title: String(localized: "Favoriler ve koleksiyonlar"),
                  text: String(localized: "Sevdiğin tarifleri kaydet, kendi koleksiyonlarını oluştur.")),
        Highlight(title: String(localized: "Widget'lar"),
                  text: String(localized: "Ana ekrandan bugün ne pişirebileceğini gör.")),
        Highlight(title: String(localized: "Tarif paylaşma"),
                  text: String(localized: "Tarifleri şık bir kartla arkadaşlarına gönder.")),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.s6) {
                    header
                    VStack(alignment: .leading, spacing: 0) {
                        Rule(.heavy)
                        ForEach(Array(Self.highlights.enumerated()), id: \.element.id) { index, item in
                            row(item, number: index + 1)
                            Rule(.hair)
                        }
                    }
                }
                .screenMargin()
                .padding(.top, Space.s3)
                .padding(.bottom, Space.s6)
            }
            .readableContentWidth()
            .paperBackground()
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 0) {
                    Rule(.hair)
                    Button("Hadi başlayalım") { dismiss() }
                        .buttonStyle(PrimaryButtonStyle())
                        .accessibilityIdentifier("whatsnew_continue")
                        .screenMargin()
                        .padding(.vertical, Space.s4)
                }
                .background(Color.paper)
                .readableContentWidth()
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Kapat") { dismiss() }
                        .buttonStyle(TextButtonStyle())
                }
            }
        }
        .accessibilityIdentifier("whatsnew_sheet")
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            Kicker(String(localized: "Ne Yesem? \(WhatsNewOnUpdate.currentVersion ?? "") ile gelenler"))
            Text("Mutfağında neler yeni?")
                .typeStyle(.display)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
        }
    }

    private func row(_ item: Highlight, number: Int) -> some View {
        AdaptiveStack(verticalAlignment: .firstTextBaseline, spacing: Space.s3) {
            Text(verbatim: number < 10 ? "0\(number)" : "\(number)")
                .typeStyle(.numeralM)
                .foregroundStyle(Color.inkSoft)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Space.s1) {
                Text(item.title)
                    .typeStyle(.rowTitle)
                    .foregroundStyle(Color.ink)
                Text(item.text)
                    .typeStyle(.meta)
                    .foregroundStyle(Color.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, Theme.rowPadding)
        .accessibilityElement(children: .combine)
    }
}

/// Shows `WhatsNewSheet` once per app version (CFBundleShortVersionString). Never on a fresh
/// install (onboarding covers that: the version is marked as seen), never under `-uiTesting`.
struct WhatsNewOnUpdate: ViewModifier {
    static let lastSeenKey = "growth.whatsNew.lastSeenVersion"

    static var currentVersion: String? {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
    }

    @AppStorage(OnboardingGate.completedKey) private var onboardingCompleted = false
    @State private var isPresented = false

    /// Pure decision, exposed for clarity and future tests.
    static func shouldShow(currentVersion: String?, lastSeen: String?, onboardingCompleted: Bool, isUITesting: Bool) -> Bool {
        guard !isUITesting, onboardingCompleted, let currentVersion else { return false }
        return lastSeen != currentVersion
    }

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $isPresented) {
                WhatsNewSheet()
                    .presentationDetents([.large])
            }
            .task { await evaluate() }
    }

    private func evaluate() async {
        let defaults = UserDefaults.standard
        let isUITesting = ProcessInfo.processInfo.arguments.contains("-uiTesting")
        guard !isUITesting, let version = Self.currentVersion else { return }
        let lastSeen = defaults.string(forKey: Self.lastSeenKey)
        guard Self.shouldShow(currentVersion: version, lastSeen: lastSeen, onboardingCompleted: onboardingCompleted, isUITesting: isUITesting) else {
            // Fresh install (onboarding not done yet): this version's news is already "seen".
            if !onboardingCompleted { defaults.set(version, forKey: Self.lastSeenKey) }
            return
        }
        defaults.set(version, forKey: Self.lastSeenKey)
        try? await Task.sleep(for: .milliseconds(800))
        isPresented = true
    }
}

extension View {
    /// Apply on the root view (after `.onboardingGate()`).
    func whatsNewOnUpdate() -> some View {
        modifier(WhatsNewOnUpdate())
    }
}
