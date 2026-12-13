import NeYesemCore

/// The premium fair-use numbers in words, from `UsageLimits.standard` so the copy always matches
/// what the app enforces.
enum PremiumFairUse {
    private static var vision: Int { UsageLimits.standard.limit(for: .photoScan, tier: .premium) }
    private static var chef: Int { UsageLimits.standard.limit(for: .chef, tier: .premium) }

    /// Paywall row "Ay sonunu bekleme".
    static var paywallText: String {
        let photos: Int = vision
        let recipes: Int = chef
        return String(appLocalized: "Aylık ücretsiz haklar yerine çok daha fazlası: ayda \(photos) fotoğraf analizi (tarama, fiş, tabak) ve \(recipes) AI Şef tarifi. Haklar her ayın başında yenilenir.")
    }

    /// "Premium açık" card.
    static var activeText: String {
        let photos: Int = vision
        let recipes: Int = chef
        return String(appLocalized: "Tarama, AI Şef, fiş okuma, haftalık menü ve diğer AI özelliklerini rahatça kullanabilirsin. Adil kullanım için aylık üst sınırlar var (ör. \(photos) fotoğraf analizi, \(recipes) AI Şef tarifi); ay başında yenilenir.")
    }

    /// Profile footer for subscribers.
    static var footerText: String {
        let photos: Int = vision
        let recipes: Int = chef
        return String(appLocalized: "Adil kullanım: ayda \(photos) fotoğraf analizi, \(recipes) AI Şef tarifi.")
    }
}
