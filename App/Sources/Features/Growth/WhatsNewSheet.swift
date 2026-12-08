import Foundation
import SwiftUI

/// "Yenilikler": highlights of this version, shown once after an update.
struct WhatsNewSheet: View {
    @Environment(\.dismiss) private var dismiss

    struct Highlight: Identifiable {
        let symbol: String
        let tint: Color
        let title: String
        let text: String
        var id: String { title }
    }

    static let highlights: [Highlight] = [
        Highlight(symbol: "bolt.fill", tint: .saffron, title: String(localized: "Hızlı ekleme"),
                  text: String(localized: "Sık kullandıklarını tek dokunuşla dolabına ekle.")),
        Highlight(symbol: "calendar.badge.clock", tint: .tomato, title: String(localized: "Son kullanma takibi"),
                  text: String(localized: "Bozulmak üzere olanları zamanında hatırlatırız, israf azalır.")),
        Highlight(symbol: "barcode.viewfinder", tint: .plum, title: String(localized: "Barkod, fiş ve sesle ekleme"),
                  text: String(localized: "Barkodu okut, market fişini çek ya da söylemen yeter.")),
        Highlight(symbol: "sparkles", tint: .plum, title: String(localized: "AI Şef'e sor"),
                  text: String(localized: "Mutfakta aklına takılanı sor; dolabına göre cevap versin.")),
        Highlight(symbol: "calendar", tint: .olive, title: String(localized: "Haftalık menü"),
                  text: String(localized: "Haftanın yemeklerini birkaç dokunuşla planla.")),
        Highlight(symbol: "heart.fill", tint: .tomato, title: String(localized: "Favoriler ve koleksiyonlar"),
                  text: String(localized: "Sevdiğin tarifleri kaydet, kendi koleksiyonlarını oluştur.")),
        Highlight(symbol: "square.grid.2x2.fill", tint: .amber, title: String(localized: "Widget'lar"),
                  text: String(localized: "Ana ekrandan bugün ne pişirebileceğini gör.")),
        Highlight(symbol: "square.and.arrow.up", tint: .olive, title: String(localized: "Tarif paylaşma"),
                  text: String(localized: "Tarifleri şık bir kartla arkadaşlarına gönder.")),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    header
                    VStack(alignment: .leading, spacing: 18) {
                        ForEach(Array(Self.highlights.enumerated()), id: \.element.id) { index, item in
                            row(item)
                                .staggeredAppear(index)
                        }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
            .readableContentWidth()
            .paperBackground()
            .safeAreaInset(edge: .bottom) {
                Button("Hadi başlayalım") { dismiss() }
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .background(Color.paper.opacity(0.95))
                    .accessibilityIdentifier("whatsnew_continue")
                    .readableContentWidth()
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Kapat") { dismiss() }
                        .foregroundStyle(Color.ink)
                }
            }
        }
        .accessibilityIdentifier("whatsnew_sheet")
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            FoodHopAnimation(size: 24)
                .padding(.bottom, 6)
            Text("Mutfağında neler yeni?")
                .font(.display(32))
                .foregroundStyle(Color.ink)
                .accessibilityAddTraits(.isHeader)
            Text("Ne Yesem? \(WhatsNewOnUpdate.currentVersion ?? "") ile gelenler")
                .font(.subheadline)
                .foregroundStyle(Color.inkSoft)
        }
    }

    private func row(_ item: Highlight) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: item.symbol)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(item.tint)
                .frame(width: 46, height: 46)
                .background(item.tint.opacity(0.13), in: RoundedRectangle(cornerRadius: Theme.tileRadius, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                    .font(.headline)
                    .foregroundStyle(Color.ink)
                Text(item.text)
                    .font(.subheadline)
                    .foregroundStyle(Color.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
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
