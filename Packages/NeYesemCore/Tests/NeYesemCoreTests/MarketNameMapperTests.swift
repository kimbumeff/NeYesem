import Testing
@testable import NeYesemCore

@Suite("Market receipt names")
struct MarketNameMapperTests {
    @Test("Receipt lines map to pantry ingredients", arguments: [
        ("SUT TAM YAGLI 1L", "süt"),
        ("DOM.SALKIM KG", "domates"),
        ("SALCA DOMATES 830G", "domates salçası"),
        ("YUMURTA 10LU", "yumurta"),
        ("TAVUK GOGUS FILETO", "tavuk göğsü"),
        ("KIYMA DANA", "kıyma"),
        ("AYCICEK YAGI 5L", "sıvı yağ"),
        ("PEYNIR BEYAZ 500GR", "beyaz peynir"),
        ("KASAR PEYNIR 400 G", "kaşar peyniri"),
        ("KURU FASULYE 1KG", "kuru fasulye"),
        ("YOG. SUZME 1,5 KG", "süzme yoğurt"),
        ("ZEYTINYAGI SIZMA 1 LT", "zeytinyağı"),
        ("SOGAN KURU KG", "soğan"),
        ("PIRINC BALDO 2,5KG", "pirinç"),
        ("MERCIMEK KIRMIZI 1KG", "kırmızı mercimek"),
        ("BEYAZ PEYNIR TAM YAGLI 600G", "beyaz peynir"),
        ("ELMA STARKING KG", "elma"),
        ("PATLICAN KEMER KG", "patlıcan"),
        ("BIBER CARLISTON KG", "biber"),
        ("BULGUR PILAVLIK 1KG", "bulgur"),
        ("TAVUK BAGET KG", "tavuk"),
        ("MANTAR KULTUR 400G", "mantar"),
        ("MAYDANZ ADET", "maydanoz"),
        ("BIBER SIVRI KG", "sivri biber"),
        ("ISPANAK KG", "ıspanak"),
    ])
    func mapsReceiptLine(line: String, expected: String) {
        #expect(MarketNameMapper.ingredient(from: line) == expected)
    }

    @Test("Unknown products stay unmapped instead of guessing", arguments: [
        "PATATES CIPSI 150G",
        "DETERJAN 5KG",
        "KG",
        "",
    ])
    func unknownStaysNil(line: String) {
        #expect(MarketNameMapper.ingredient(from: line) == nil)
    }

    @Test("Size tokens are recognised")
    func sizeTokens() {
        for token in ["1l", "830g", "500gr", "10lu", "2x200ml", "5"] {
            #expect(MarketNameMapper.isSizeToken(token), "\(token)")
        }
        for token in ["süt", "kg", "a4"] {
            #expect(!MarketNameMapper.isSizeToken(token), "\(token)")
        }
    }
}
