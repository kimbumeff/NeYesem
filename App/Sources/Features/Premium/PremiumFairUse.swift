import NeYesemCore

/// Read the same limits the usage gate enforces, including active Remote Config reductions.
struct PremiumFairUse {
    let limits: UsageLimits
    private var vision: Int { limits.limit(for: .photoScan, tier: .premium) }
    private var chef: Int { limits.limit(for: .chef, tier: .premium) }

    /// Paywall row "Ay sonunu bekleme".
    var paywallText: String {
        let photos: Int = vision
        let recipes: Int = chef
        return String(appLocalized: "Aylık ücretsiz haklar yerine çok daha fazlası: ayda \(photos) fotoğraf analizi (tarama, fiş, tabak) ve \(recipes) AI Şef tarifi. Haklar her ayın başında yenilenir.")
    }

    /// "Premium açık" card.
    var activeText: String {
        let photos: Int = vision
        let recipes: Int = chef
        return String(appLocalized: "Tarama, AI Şef, fiş okuma, haftalık menü ve diğer AI özelliklerini rahatça kullanabilirsin. Adil kullanım için aylık üst sınırlar var (ör. \(photos) fotoğraf analizi, \(recipes) AI Şef tarifi); ay başında yenilenir.")
    }

    /// Profile footer for subscribers.
    var footerText: String {
        let photos: Int = vision
        let recipes: Int = chef
        return String(appLocalized: "Fotoğraf, fiş ve tabak analizi için ayda toplam \(photos) hak ve ayrıca \(recipes) AI Şef tarifi var.")
    }
}
