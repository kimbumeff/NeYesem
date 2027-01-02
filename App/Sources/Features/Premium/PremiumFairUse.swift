import NeYesemCore

struct PremiumFairUse {
    let limits: UsageLimits
    var paywallText: String {
        let visual = limits.limit(for: .photoScan, tier: .premium)
        let recipes = limits.limit(for: .chef, tier: .premium)
        let imports = limits.limit(for: .recipeImport, tier: .premium)
        let menus = limits.limit(for: .mealPlan, tier: .premium)
        let chats = limits.limit(for: .chefChat, tier: .premium)
        let total = visual + recipes + imports + menus + chats
        return String(appLocalized: "Ayda \(total) bulut işlemi. Fotoğraf, fiş ve tabak için toplam \(visual), tarif oluşturma \(recipes), tarif aktarma \(imports), menü \(menus), sohbet \(chats). Cihazda kullanım ücretsiz.")
    }
    var activeText: String { paywallText }
    var footerText: String { paywallText }
}
