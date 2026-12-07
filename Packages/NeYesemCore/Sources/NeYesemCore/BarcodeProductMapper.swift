import Foundation

/// Product data for one barcode, as returned by Open Food Facts (only the fields the app asks for).
public struct BarcodeProduct: Equatable, Sendable {
    public let code: String
    public let name: String?
    public let turkishName: String?
    public let brands: String?
    /// Free text such as "1 l", "500 g", "6 x 200 ml".
    public let quantity: String?
    /// Open Food Facts taxonomy tags, e.g. "en:milks".
    public let categoryTags: [String]

    public init(
        code: String,
        name: String?,
        turkishName: String? = nil,
        brands: String? = nil,
        quantity: String? = nil,
        categoryTags: [String] = []
    ) {
        self.code = code
        self.name = name
        self.turkishName = turkishName
        self.brands = brands
        self.quantity = quantity
        self.categoryTags = categoryTags
    }
}

/// What a scanned package means for the pantry: "Pınar Süt 1L" → süt, 1 L.
public struct BarcodePantryMatch: Equatable, Sendable {
    /// Canonical ingredient name, lowercase ("süt").
    public let name: String
    public let quantity: Double?
    public let unit: MeasureUnit?
    public let category: FoodCategory
    public let brand: String?

    public init(name: String, quantity: Double?, unit: MeasureUnit?, category: FoodCategory, brand: String?) {
        self.name = name
        self.quantity = quantity
        self.unit = quantity == nil ? nil : unit
        self.category = category
        self.brand = brand
    }

    public var displayName: String { TextNormalizer.capitalizedTurkish(name) }
}

/// Maps barcode database products to canonical pantry ingredients. Pure and deterministic.
public enum BarcodeProductMapper {
    // MARK: Codes

    /// Digits only, EAN-8, UPC-A or EAN-13. UPC-A (12 digits) becomes its EAN-13 form ("0" + code)
    /// so the same package always has one key. Anything else is `nil`.
    public static func normalizedCode(_ raw: String) -> String? {
        let digits = raw.filter { !$0.isWhitespace && $0 != "-" }
        guard digits.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
        switch digits.count {
        case 8, 13: return digits
        case 12: return "0" + digits
        default: return nil
        }
    }

    // MARK: Open Food Facts

    private struct ResponseDTO: Decodable {
        let product: ProductDTO?
    }

    private struct ProductDTO: Decodable {
        let productName: String?
        let productNameTr: String?
        let brands: String?
        let quantity: String?
        let categoriesTags: [String]?

        enum CodingKeys: String, CodingKey {
            case productName = "product_name"
            case productNameTr = "product_name_tr"
            case brands
            case quantity
            case categoriesTags = "categories_tags"
        }
    }

    /// Decodes an Open Food Facts v2 product answer. `nil` when the product is unknown or has no name.
    public static func decodeOpenFoodFacts(_ data: Data, code: String) -> BarcodeProduct? {
        guard let response = try? JSONDecoder().decode(ResponseDTO.self, from: data),
              let product = response.product else { return nil }
        let result = BarcodeProduct(
            code: code,
            name: cleaned(product.productName),
            turkishName: cleaned(product.productNameTr),
            brands: cleaned(product.brands),
            quantity: cleaned(product.quantity),
            categoryTags: product.categoriesTags ?? []
        )
        guard result.turkishName != nil || result.name != nil else { return nil }
        return result
    }

    private static func cleaned(_ text: String?) -> String? {
        guard let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return nil }
        return trimmed
    }

    // MARK: Mapping

    /// Canonical pantry item for a product; `nil` when no usable name is left.
    public static func match(_ product: BarcodeProduct) -> BarcodePantryMatch? {
        let title = product.turkishName ?? product.name ?? ""
        let parsed = PackageQuantityParser.split(title)
        guard let name = canonicalName(parsed.name, brands: product.brands) else { return nil }
        let size = product.quantity.flatMap(PackageQuantityParser.parse) ?? parsed.quantity
        let guessed = CategoryGuesser.guess(name)
        return BarcodePantryMatch(
            name: name,
            quantity: size?.quantity,
            unit: size?.unit,
            category: guessed == .diger ? category(fromTags: product.categoryTags) : guessed,
            brand: firstBrand(product.brands)
        )
    }

    /// "Pınar Tam Yağlı Süt" → "süt", "Yudum Ayçiçek Yağı" → "sıvı yağ", "Köy Yumurtası" → "yumurta".
    /// Brand words are dropped; a known keyword wins (longest first); otherwise the cleaned name
    /// goes through `TextNormalizer.normalizeIngredient`.
    public static func canonicalName(_ productName: String, brands: String?) -> String? {
        let plain = TextNormalizer.strippingPunctuation(TextNormalizer.normalize(productName))
        let withoutBrands = removingBrands(brandPhrases(brands), from: plain)
        let base = TextNormalizer.strippingBrand(withoutBrands)
        guard !base.isEmpty else { return nil }
        if let keyword = keywordsByLength.first(where: { TextNormalizer.containsWord(base, $0) }),
           let canonical = keywordTable[keyword] {
            return canonical
        }
        let normalized = TextNormalizer.normalizeIngredient(base)
        return normalized.isEmpty ? nil : normalized
    }

    static func brandPhrases(_ brands: String?) -> [String] {
        (brands ?? "")
            .split(separator: ",")
            .map { TextNormalizer.strippingPunctuation(TextNormalizer.normalize(String($0))) }
            .filter { !$0.isEmpty }
            .sorted { $0.count > $1.count }
    }

    /// Removes each brand phrase wherever it appears as whole words, but never the whole name.
    static func removingBrands(_ phrases: [String], from name: String) -> String {
        phrases.reduce(name) { current, phrase in
            guard current != phrase, TextNormalizer.containsWord(current, phrase) else { return current }
            let padded = " \(current) ".replacingOccurrences(of: " \(phrase) ", with: " ")
            return padded.split(separator: " ").joined(separator: " ")
        }
    }

    private static func firstBrand(_ brands: String?) -> String? {
        guard let first = brands?.split(separator: ",").first else { return nil }
        let trimmed = first.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// Category from Open Food Facts tags when the name alone does not tell.
    static func category(fromTags tags: [String]) -> FoodCategory {
        let tagSet = Set(tags.map { $0.lowercased() })
        return tagCategories.first { !tagSet.isDisjoint(with: $0.1) }?.0 ?? .diger
    }

    static let tagCategories: [(FoodCategory, Set<String>)] = [
        (.balikDeniz, ["en:fishes", "en:seafood", "en:canned-fishes", "en:tunas"]),
        (.etTavuk, ["en:meats", "en:poultries", "en:sausages", "en:hams", "en:prepared-meats"]),
        (.sutUrunleri, ["en:dairies", "en:milks", "en:cheeses", "en:yogurts", "en:butters", "en:creams"]),
        (.kahvaltilik, ["en:eggs", "en:honeys", "en:jams", "en:olives", "en:spreads", "en:breakfasts"]),
        (.bakliyat, ["en:legumes", "en:pulses", "en:legumes-and-their-products"]),
        (.kuruGida, ["en:pastas", "en:rices", "en:cereal-grains", "en:breakfast-cereals", "en:noodles"]),
        (.firin, ["en:breads", "en:flatbreads"]),
        (.tatliMalzemeleri, ["en:baking-aids", "en:baking-decorations", "en:cocoa-and-its-products"]),
        (.atistirmalik, ["en:snacks", "en:biscuits", "en:chips", "en:confectioneries", "en:chocolates", "en:nuts"]),
        (.icecek, ["en:beverages", "en:waters", "en:juices", "en:sodas", "en:teas", "en:coffees"]),
        (.temelMalzemeler, ["en:condiments", "en:salts", "en:sugars", "en:flours", "en:vegetable-oils",
                            "en:olive-oils", "en:spices", "en:sauces", "en:vinegars"]),
        (.sebzeMeyve, ["en:fruits", "en:vegetables", "en:fresh-vegetables", "en:fresh-fruits"])
    ]

    // MARK: Keywords

    /// Canonical name → phrases that mean it on a Turkish (or English) package. Phrases are
    /// normalized, whole-word; the longest matching phrase wins, so "zeytin yağı" beats "zeytin".
    static let keywordGroups: [(String, [String])] = [
        ("sıvı yağ", ["ayçiçek yağı", "ayçiçeği yağı", "ayçiçek yağ", "mısırözü yağı", "mısır özü yağı",
                      "kanola yağı", "sıvı yağ", "bitkisel yağ", "sunflower oil"]),
        ("zeytinyağı", ["zeytinyağı", "zeytinyağ", "zeytin yağı", "olive oil"]),
        ("domates salçası", ["domates salçası", "salça", "tomato paste"]),
        ("biber salçası", ["biber salçası", "acı biber salçası", "tatlı biber salçası"]),
        ("tereyağı", ["tereyağı", "tereyağ", "tere yağı", "butter"]),
        ("süzme yoğurt", ["süzme yoğurt"]),
        ("yoğurt", ["yoğurt", "yoğurdu", "yogurt", "yoghurt"]),
        ("ayran", ["ayran"]),
        ("kefir", ["kefir"]),
        ("krema", ["krema", "sıvı krema", "krem şanti"]),
        ("kaymak", ["kaymak"]),
        ("labne", ["labne"]),
        ("lor", ["lor", "lor peyniri"]),
        ("beyaz peynir", ["beyaz peynir", "beyaz peyniri", "ezine peyniri", "inek peyniri", "koyun peyniri",
                          "keçi peyniri", "tam yağlı peynir"]),
        ("kaşar peyniri", ["kaşar", "kaşar peyniri", "taze kaşar", "eski kaşar"]),
        ("peynir", ["peynir", "peyniri", "cheese"]),
        ("süt", ["süt", "sütü", "milk"]),
        ("süt tozu", ["süt tozu"]),
        ("yumurta", ["yumurta", "yumurtası", "yumurtalar", "eggs", "egg"]),
        ("ekmek", ["ekmek", "ekmeği", "bread"]),
        ("yufka", ["yufka", "yufkası"]),
        ("makarna", ["makarna", "makarnası", "spagetti", "spaghetti", "burgu", "penne", "fiyonk", "fettuccine",
                     "linguine", "pasta"]),
        ("erişte", ["erişte"]),
        ("şehriye", ["şehriye", "tel şehriye", "arpa şehriye"]),
        ("pirinç", ["pirinç", "baldo", "osmancık", "basmati", "rice"]),
        ("pirinç unu", ["pirinç unu"]),
        ("bulgur", ["bulgur"]),
        ("un", ["un", "buğday unu", "flour"]),
        ("irmik", ["irmik"]),
        ("yulaf", ["yulaf", "yulaf ezmesi", "yulaf gevreği", "oats"]),
        ("şeker", ["şeker", "toz şeker", "küp şeker", "sugar"]),
        ("pudra şekeri", ["pudra şekeri"]),
        ("tuz", ["tuz", "sofra tuzu", "kaya tuzu", "iyotlu tuz", "deniz tuzu", "salt"]),
        ("kırmızı mercimek", ["kırmızı mercimek"]),
        ("yeşil mercimek", ["yeşil mercimek"]),
        ("mercimek", ["mercimek", "lentils"]),
        ("nohut", ["nohut", "chickpeas"]),
        ("kuru fasulye", ["kuru fasulye", "dermason"]),
        ("ton balığı", ["ton balığı", "ton balık", "tuna"]),
        ("sucuk", ["sucuk"]),
        ("salam", ["salam"]),
        ("sosis", ["sosis"]),
        ("pastırma", ["pastırma"]),
        ("tavuk", ["tavuk", "piliç", "chicken"]),
        ("tavuk göğsü", ["tavuk göğsü", "piliç göğüs", "göğüs fileto"]),
        ("kıyma", ["kıyma"]),
        ("zeytin", ["zeytin", "siyah zeytin", "yeşil zeytin", "olives"]),
        ("bal", ["bal", "süzme bal", "çiçek balı", "çam balı", "honey"]),
        ("reçel", ["reçel", "reçeli"]),
        ("tahin", ["tahin"]),
        ("pekmez", ["pekmez", "pekmezi"]),
        ("çay", ["çay", "çayı", "siyah çay", "tea"]),
        ("soğuk çay", ["soğuk çay", "buzlu çay", "ice tea"]),
        ("kahve", ["kahve", "kahvesi", "türk kahvesi", "filtre kahve", "coffee"]),
        ("su", ["su", "içme suyu", "kaynak suyu", "doğal kaynak suyu", "water"]),
        ("maden suyu", ["maden suyu", "maden sodası", "soda"]),
        ("meyve suyu", ["meyve suyu", "portakal suyu", "elma suyu", "vişne suyu", "şeftali suyu", "nektar"]),
        ("mısır", ["mısır", "konserve mısır"]),
        ("mısır nişastası", ["mısır nişastası"]),
        ("karabiber", ["karabiber", "kara biber"]),
        ("pul biber", ["pul biber", "kırmızı pul biber"]),
        ("maya", ["maya", "kuru maya", "instant maya", "yaş maya"]),
        ("kabartma tozu", ["kabartma tozu"]),
        ("vanilya", ["vanilya", "vanilin"]),
        ("kakao", ["kakao"]),
        ("sirke", ["sirke", "sirkesi"]),
        ("nar ekşisi", ["nar ekşisi"]),
        ("ketçap", ["ketçap", "ketchup"]),
        ("mayonez", ["mayonez"]),
        ("krem peynir", ["krem peynir"])
    ]

    static let keywordTable: [String: String] = {
        var table: [String: String] = [:]
        for (canonical, phrases) in keywordGroups {
            for phrase in phrases where table[phrase] == nil {
                table[phrase] = canonical
            }
        }
        return table
    }()

    static let keywordsByLength: [String] = keywordTable.keys.sorted {
        $0.count == $1.count ? $0 < $1 : $0.count > $1.count
    }
}
