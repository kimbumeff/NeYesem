import Foundation

/// A kitchen swap: use `substitute` (made of `requires`) instead of `original`.
/// `ratio` is how much substitute replaces one unit of the original (1 tereyağı → 0,8 sıvı yağ).
/// Allergy safety is not judged here; `AllergyGuard` stays the single source for that.
public struct IngredientSubstitution: Hashable, Sendable {
    /// Canonical name of the ingredient being replaced.
    public let original: String
    /// Human-readable substitute ("süt + limon suyu").
    public let substitute: String
    /// Canonical names that must all be at hand for the swap.
    public let requires: [String]
    public let ratio: Double
    public let note: String

    public init(original: String, substitute: String, requires: [String]? = nil, ratio: Double, note: String) {
        self.original = TextNormalizer.normalizeIngredient(original)
        self.substitute = substitute
        self.requires = (requires ?? [substitute]).map(TextNormalizer.normalizeIngredient)
        self.ratio = ratio
        self.note = note
    }

    /// True when every required ingredient is in `pantry` (any spelling, varieties count).
    public func isAvailable(in pantry: Set<String>) -> Bool {
        let owned = Set(pantry.map(TextNormalizer.normalizeIngredient).filter { !$0.isEmpty })
        return requires.allSatisfy { IngredientMatcher.isSatisfied($0, byAnyOf: owned) }
    }

    /// Amount of substitute for `quantity` of the original.
    public func substituteQuantity(for quantity: Double) -> Double {
        ServingScaler.cleaned(quantity * ratio)
    }
}

/// Common Turkish kitchen swaps.
public enum Substitutions {
    static func entry(
        _ original: String,
        _ substitute: String,
        requires: [String]? = nil,
        ratio: Double = 1,
        _ note: String
    ) -> IngredientSubstitution {
        IngredientSubstitution(original: original, substitute: substitute, requires: requires, ratio: ratio, note: note)
    }

    static let table: [IngredientSubstitution] = [
        entry("tereyağı", "sıvı yağ", ratio: 0.8, "Hamur işlerinde %20 daha az kullan."),
        entry("tereyağı", "zeytinyağı", ratio: 0.75, "Tuzlu yemeklerde uygun; tatlıda tadı belli olur."),
        entry("sıvı yağ", "tereyağı", ratio: 1.25, "Eritip kullan; yanmaması için ocağı kıs."),
        entry("sıvı yağ", "zeytinyağı", "Kızartma dışında birebir kullanılabilir."),
        entry("zeytinyağı", "sıvı yağ", "Birebir kullan; aroma biraz azalır."),
        entry("yoğurt", "süt + limon suyu", requires: ["süt", "limon"],
             "1 su bardağı süte 1 yemek kaşığı limon suyu ekle, 10 dakika beklet."),
        entry("süt", "yoğurt + su", requires: ["yoğurt"], "Yoğurdu yarı yarıya suyla incelt."),
        entry("kaşar peyniri", "beyaz peynir", "Daha az erir ve daha tuzludur; tuzu azalt."),
        entry("beyaz peynir", "kaşar peyniri", "Fırın yemeklerinde daha iyi erir."),
        entry("beyaz peynir", "lor", "Daha az tuzludur; biraz tuz ekle."),
        entry("krema", "süt + tereyağı", requires: ["süt", "tereyağı"],
             "3 ölçü süte 1 ölçü eritilmiş tereyağı karıştır."),
        entry("krema", "süzme yoğurt", "Ocaktan alınca ekle ki kesilmesin."),
        entry("domates salçası", "rendelenmiş domates", requires: ["domates"], ratio: 3,
             "1 kaşık salça yerine 3 kaşık rendelenmiş domates; biraz daha uzun pişir."),
        entry("domates salçası", "biber salçası", "Renk ve acılık değişir."),
        entry("biber salçası", "domates salçası", "Biraz pul biber ekleyerek tadı yakınlaştır."),
        entry("pirinç", "bulgur", "Su oranını 1'e 2 tut; pişme süresi kısalır."),
        entry("bulgur", "pirinç", "Pişme süresi biraz uzar."),
        entry("un", "mısır nişastası", ratio: 0.5, "Sos ve muhallebi koyulaştırmada yarısı kadar yeter."),
        entry("şeker", "bal", ratio: 0.75, "Tarifteki sıvıyı biraz azalt."),
        entry("şeker", "pekmez", ratio: 0.75, "Tarifteki sıvıyı biraz azalt; renk koyulaşır."),
        entry("kabartma tozu", "karbonat + limon suyu", requires: ["karbonat", "limon"], ratio: 0.25,
             "1 paket kabartma tozu yerine 1 çay kaşığı karbonat ve 1 yemek kaşığı limon suyu."),
        entry("limon", "sirke", "Salata sosunda iş görür; daha az ekleyip tat bak."),
        entry("nar ekşisi", "limon suyu + pekmez", requires: ["limon", "pekmez"],
             "2 ölçü limon suyuna 1 ölçü pekmez karıştır."),
        entry("maydanoz", "dereotu", "Aroma değişir; salata ve mücverde iyi gider."),
        entry("tavuk göğsü", "hindi", "Pişme süresi benzer."),
        entry("labne", "süzme yoğurt", "Biraz daha ekşidir.")
    ]

    /// Swaps for an ingredient in any spelling. Exact entries come first, then entries for a
    /// generic/specific variety ("kırmızı mercimek" ↔ "mercimek").
    public static func substitutes(for name: String) -> [IngredientSubstitution] {
        let canonical = TextNormalizer.normalizeIngredient(name)
        guard !canonical.isEmpty else { return [] }
        let exact = table.filter { $0.original == canonical }
        let related = table.filter {
            $0.original != canonical && IngredientMatcher.matchesNormalized($0.original, canonical)
        }
        // A swap that needs the ingredient itself (or a variety of it) is no swap at all.
        return (exact + related).filter { candidate in
            !candidate.requires.contains { IngredientMatcher.matchesNormalized($0, canonical) }
        }
    }

    /// Swaps for `name` that can be made from what is in `pantry`.
    public static func available(for name: String, in pantry: Set<String>) -> [IngredientSubstitution] {
        substitutes(for: name).filter { $0.isAvailable(in: pantry) }
    }
}
