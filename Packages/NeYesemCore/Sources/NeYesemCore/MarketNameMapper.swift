import Foundation

/// Roadmap #56: market receipt lines → pantry ingredients. Receipts print short, upper-case,
/// often ASCII names with the size glued on ("SUT TAM YAGLI 1L", "DOM.SALKIM KG",
/// "SALCA DOMATES 830G"). The AI usually normalises them; this is the deterministic safety net
/// for the lines it leaves as they are. Returns a known ingredient or nil.
public enum MarketNameMapper {
    /// ASCII receipt spellings and abbreviations → Turkish words. Keys are lowercased with
    /// Turkish rules and stripped of punctuation.
    static let words: [String: String] = [
        // Abbreviations
        "dom": "domates", "domat": "domates", "yog": "yoğurt", "yogrt": "yoğurt", "pey": "peynir",
        "pyn": "peynir", "krm": "kırmızı", "kirm": "kırmızı", "yes": "yeşil", "zeyt": "zeytin",
        "zytyag": "zeytinyağı", "tvk": "tavuk", "tav": "tavuk", "slc": "salça",
        "mak": "makarna", "mkr": "makarna", "ekm": "ekmek", "yum": "yumurta", "yumrt": "yumurta",
        "pat": "patates", "sog": "soğan", "sar": "sarımsak", "tereyag": "tereyağı",
        // ASCII spellings
        "sut": "süt", "sogan": "soğan", "yogurt": "yoğurt", "kasar": "kaşar", "kiyma": "kıyma",
        "salca": "salça", "salcasi": "salçası", "aycicek": "ayçiçek", "aycicegi": "ayçiçek",
        "zeytinyagi": "zeytinyağı", "zeytinyag": "zeytinyağı", "seker": "şeker", "pirinc": "pirinç",
        "tereyagi": "tereyağı", "yag": "yağ", "yagi": "yağ", "sarimsak": "sarımsak",
        "patlican": "patlıcan", "salatalik": "salatalık", "ispanak": "ıspanak", "misir": "mısır",
        "cilek": "çilek", "cay": "çay", "recel": "reçel", "balik": "balık", "kusbasi": "kuşbaşı",
        "pirasa": "pırasa", "havuc": "havuç", "kirmizi": "kırmızı", "yesil": "yeşil",
        "sehriye": "şehriye", "findik": "fındık", "uzum": "üzüm", "gogus": "göğüs", "gogsu": "göğsü",
        "yagli": "yağlı", "yagsiz": "yağsız", "suzme": "süzme", "yarim": "yarım", "biberi": "biber", "dereotu": "dereotu", "kofte": "köfte",
        "nohut": "nohut", "sucuk": "sucuk", "kepekli": "kepekli",
        // More receipt spellings seen at the big chains
        "maydanz": "maydanoz", "mydnz": "maydanoz", "salatlk": "salatalık", "hvc": "havuç",
        "patls": "patlıcan", "ptlcn": "patlıcan", "domts": "domates", "ymrt": "yumurta",
        "kasr": "kaşar", "ksr": "kaşar", "byz": "beyaz", "beyz": "beyaz",
        "sivri": "sivri", "carliston": "çarliston", "carli": "çarliston", "ispnk": "ıspanak",
        "mantr": "mantar", "kultur": "kültür", "lahna": "lahana", "brokol": "brokoli",
        "portkl": "portakal", "mandalina": "mandalina", "cikolata": "çikolata", "biskuvi": "bisküvi",
        "kofteli": "köfteli", "kucuk": "küçük", "buyuk": "büyük", "bugday": "buğday",
        "esmer": "esmer", "kirma": "kırma", "pilavlik": "pilavlık", "koftelik": "köftelik",
        "ayran": "ayran", "kefir": "kefir", "labne": "labne", "krema": "krema",
        "kaymak": "kaymak", "tahin": "tahin", "pekmez": "pekmez", "recl": "reçel", "zeytn": "zeytin",
    ]

    /// Words that describe the package or the cut, never the ingredient itself.
    static let descriptors: Set<String> = [
        "tam", "yağlı", "yarım", "yağsız", "light", "laktozsuz", "pastörize", "pastorize", "uht",
        "günlük", "gunluk", "taze", "dökme", "dokme", "salkım", "salkim", "paket", "pkt", "pk",
        "adet", "ad", "kg", "gr", "g", "lt", "l", "ml", "cl", "kavanoz", "kutu", "şişe", "sise",
        "cam", "pet", "büyük", "buyuk", "küçük", "kucuk", "orta", "boy", "eko", "ekonomik",
        "avantaj", "aile", "dilim", "dilimli", "rende", "rendelenmiş", "sızma", "sizma",
        "naturel", "klasik", "doğal", "dogal", "organik", "yerli", "ithal", "file", "dana", "kuzu",
        "sığır", "sigir", "çeri", "ceri", "cherry", "tane", "kuru", "x", "fileto", "bonfile", "pembe", "baldo", "osmancık", "osmancik", "jasmine",
        "starking", "granny", "smith", "amasya", "golden", "kemer", "bostan", "çarliston", "kültür",
        "pilavlık", "köftelik", "kırma", "esmer", "çiğ", "cig", "haşlanmış", "dondurulmuş",
        "dondurulmus", "bütün", "butun", "but", "kanat", "baget", "pirzola", "sote",
    ]

    /// Receipt word order puts the product first and the kind second ("SALCA DOMATES").
    static let phrases: [String: String] = [
        "salça domates": "domates salçası",
        "salça biber": "biber salçası",
        "domates salça": "domates salçası",
        "biber salça": "biber salçası",
        "peynir beyaz": "beyaz peynir",
        "peynir kaşar": "kaşar peyniri",
        "kaşar peynir": "kaşar peyniri",
        "peynir lor": "lor",
        "yağ ayçiçek": "sıvı yağ",
        "ayçiçek yağ": "sıvı yağ",
        "yağ zeytin": "zeytinyağı",
        "zeytin yağ": "zeytinyağı",
        "tavuk göğüs": "tavuk göğsü",
        "göğüs tavuk": "tavuk göğsü",
        "biber kırmızı": "kırmızı biber",
        "biber sivri": "sivri biber",
        "mercimek kırmızı": "kırmızı mercimek",
        "mercimek yeşil": "yeşil mercimek",
        "soğan yeşil": "taze soğan",
        "fasulye kuru": "kuru fasulye",
        "fasulye taze": "taze fasulye",
        "ekmek kepekli": "ekmek",
        "kepekli ekmek": "ekmek",
        "yoğurt süzme": "süzme yoğurt",
    ]

    /// "SUT TAM YAGLI 1L" → "süt"; nil when nothing known is left.
    public static func ingredient(from receiptLine: String) -> String? {
        let tokens = TextNormalizer.strippingPunctuation(TextNormalizer.normalize(receiptLine))
            .split(separator: " ")
            .map(String.init)
            .map(canonicalToken)
            .filter { !isSizeToken($0) }
        // Phrases first: "kuru" in "fasulye kuru" and "taze" in "fasulye taze" matter there.
        let joined = tokens.joined(separator: " ")
        if let phrase = phrases[joined] { return TextNormalizer.normalizeIngredient(phrase) }
        let whole = TextNormalizer.normalizeIngredient(joined)
        if TextNormalizer.knownIngredients.contains(whole) { return whole }
        let kept = tokens.filter { !descriptors.contains($0) }
        guard !kept.isEmpty else { return nil }
        let base = kept.joined(separator: " ")
        if let phrase = phrases[base] { return TextNormalizer.normalizeIngredient(phrase) }
        // No "any known word" fallback: "patates cipsi" must not become "patates".
        let mapped = TextNormalizer.normalizeIngredient(base)
        return TextNormalizer.knownIngredients.contains(mapped) ? mapped : nil
    }

    /// `TextNormalizer.normalize` turns every capital "I" into "ı", so ASCII receipts arrive as
    /// "yaglı" / "peynır" / "fıleto". Look the word up as printed first, then with ı → i.
    static func canonicalToken(_ token: String) -> String {
        if let word = words[token] { return word }
        let folded = token.replacingOccurrences(of: "ı", with: "i")
        guard folded != token else { return token }
        if let word = words[folded] { return word }
        if descriptors.contains(folded) || TextNormalizer.knownIngredients.contains(folded) { return folded }
        return token
    }

    /// "1l", "830g", "500gr", "10lu", "6'lı" (apostrophe already dropped), "2x200ml", "1,5".
    static func isSizeToken(_ token: String) -> Bool {
        guard let first = token.first, first.isNumber else { return false }
        return token.filter(\.isLetter).allSatisfy { "xlmgkrcadtuüiı".contains($0) }
    }
}
