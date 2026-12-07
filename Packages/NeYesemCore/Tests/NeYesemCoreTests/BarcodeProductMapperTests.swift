import Foundation
import Testing
@testable import NeYesemCore

@Suite("BarcodeProductMapper")
struct BarcodeProductMapperTests {
    @Test("Codes are normalized to EAN-8 / EAN-13")
    func codes() {
        #expect(BarcodeProductMapper.normalizedCode("8690504000006") == "8690504000006")
        #expect(BarcodeProductMapper.normalizedCode(" 8690 5040 00006 ") == "8690504000006")
        #expect(BarcodeProductMapper.normalizedCode("96385074") == "96385074")
        #expect(BarcodeProductMapper.normalizedCode("036000291452") == "0036000291452")
        #expect(BarcodeProductMapper.normalizedCode("12345") == nil)
        #expect(BarcodeProductMapper.normalizedCode("869050400000A") == nil)
        #expect(BarcodeProductMapper.normalizedCode("../../etc") == nil)
    }

    @Test("Turkish product names map to pantry ingredients", arguments: [(String, String?, String)]([
        ("Pınar Süt 1L", "Pınar", "süt"),
        ("Pınar Tam Yağlı Süt", "Pınar", "süt"),
        ("Tat Domates Salçası", "Tat", "domates salçası"),
        ("Yudum Ayçiçek Yağı 5 L", "Yudum", "sıvı yağ"),
        ("Komili Natürel Sızma Zeytinyağı", "Komili", "zeytinyağı"),
        ("Filiz Burgu Makarna", "Filiz", "makarna"),
        ("Köy Yumurtası 10'lu", nil, "yumurta"),
        ("Erikli Doğal Kaynak Suyu", "Erikli", "su"),
        ("Beypazarı Doğal Maden Suyu", "Beypazarı", "maden suyu"),
        ("Sütaş Ayran", "Sütaş", "ayran"),
        ("Sek Kaşar Peyniri", "Sek", "kaşar peyniri"),
        ("Baldo Pirinç", nil, "pirinç"),
        ("Söke Buğday Unu", "Söke", "un"),
        ("Elma Sirkesi", nil, "sirke"),
        ("Çaykur Rize Turist Çayı", "Çaykur", "çay"),
        ("Pınar Süt Tozu", "Pınar", "süt tozu"),
        ("Semi-skimmed milk", nil, "süt")
    ]))
    func keywordMapping(name: String, brands: String?, expected: String) {
        #expect(BarcodeProductMapper.canonicalName(name, brands: brands) == expected)
    }

    @Test("Unknown products keep their cleaned name without the brand")
    func unknownProduct() {
        #expect(BarcodeProductMapper.canonicalName("Ülker Çikolatalı Gofret", brands: "Ülker") == "çikolatalı gofret")
        #expect(BarcodeProductMapper.canonicalName("Pınar", brands: "Pınar") == "pınar")
        #expect(BarcodeProductMapper.canonicalName("   ", brands: nil) == nil)
    }

    @Test("A whole product maps to name, size, category and brand")
    func fullMatch() throws {
        let product = BarcodeProduct(
            code: "8690504000006", name: "Pınar Süt 1L", turkishName: nil, brands: "Pınar,Yaşar",
            quantity: "1 l", categoryTags: ["en:dairies", "en:milks"]
        )
        let match = try #require(BarcodeProductMapper.match(product))
        #expect(match.name == "süt")
        #expect(match.displayName == "Süt")
        #expect(match.quantity == 1)
        #expect(match.unit == .litre)
        #expect(match.category == .sutUrunleri)
        #expect(match.brand == "Pınar")
    }

    @Test("Turkish name wins; size comes from the name when the quantity field is empty")
    func turkishNameAndSize() throws {
        let product = BarcodeProduct(
            code: "1", name: "Sunflower oil", turkishName: "Yudum Ayçiçek Yağı 5 L", brands: "Yudum"
        )
        let match = try #require(BarcodeProductMapper.match(product))
        #expect(match.name == "sıvı yağ")
        #expect(match.quantity == 5)
        #expect(match.unit == .litre)
        #expect(match.category == .temelMalzemeler)
    }

    @Test("Multipack quantity field is summed")
    func multipackQuantity() throws {
        let product = BarcodeProduct(code: "1", name: "Sütaş Ayran", brands: "Sütaş", quantity: "6 x 200 ml")
        let match = try #require(BarcodeProductMapper.match(product))
        #expect(match.name == "ayran")
        #expect(match.quantity == 1.2)
        #expect(match.unit == .litre)
    }

    @Test("Category falls back to Open Food Facts tags")
    func tagCategory() throws {
        let product = BarcodeProduct(
            code: "1", name: "Ülker Çikolatalı Gofret", brands: "Ülker", quantity: "36 g",
            categoryTags: ["en:snacks", "en:sweet-snacks", "en:biscuits-and-cakes"]
        )
        let match = try #require(BarcodeProductMapper.match(product))
        #expect(match.category == .atistirmalik)
        #expect(match.quantity == 36)
        #expect(match.unit == .gram)
    }

    @Test("Open Food Facts answers decode; unknown products are nil")
    func decoding() throws {
        let found = Data("""
        {"code":"8690504000006","product":{"product_name":"Pınar Süt","product_name_tr":"","brands":"Pınar",
        "quantity":"1 l","categories_tags":["en:milks"]},"status":1,"status_verbose":"product found"}
        """.utf8)
        let product = try #require(BarcodeProductMapper.decodeOpenFoodFacts(found, code: "8690504000006"))
        #expect(product.name == "Pınar Süt")
        #expect(product.turkishName == nil)
        #expect(product.quantity == "1 l")
        #expect(product.categoryTags == ["en:milks"])

        let missing = Data(#"{"code":"1","status":0,"status_verbose":"product not found"}"#.utf8)
        #expect(BarcodeProductMapper.decodeOpenFoodFacts(missing, code: "1") == nil)

        let nameless = Data(#"{"code":"1","product":{"brands":"X"},"status":1}"#.utf8)
        #expect(BarcodeProductMapper.decodeOpenFoodFacts(nameless, code: "1") == nil)
        #expect(BarcodeProductMapper.decodeOpenFoodFacts(Data("garbage".utf8), code: "1") == nil)
    }
}
