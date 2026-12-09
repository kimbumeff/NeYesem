import Testing
@testable import NeYesemCore

@Suite("StepVisualParser")
struct StepVisualParserTests {

    struct Case: CustomTestStringConvertible, Sendable {
        let step: String
        let ingredients: [String]
        let action: CookAction
        let subjects: [String]
        var testDescription: String { step }
    }

    static let cases: [Case] = [
        Case(step: "Mantarları ince ince dilimle.", ingredients: ["mantar", "tereyağı"], action: .chop, subjects: ["mantar"]),
        Case(step: "Geniş tavada yağı iyice ısıt, mantarları ekleyip suyunu salıp çekene kadar sotele.",
             ingredients: ["mantar", "sıvı yağ"], action: .saute, subjects: ["mantar", "sıvı yağ"]),
        Case(step: "Sarımsağı ve tuzu ekle, baharatları serp.", ingredients: ["mantar", "sarımsak", "tuz"],
             action: .season, subjects: ["sarımsak", "tuz"]),
        Case(step: "Soğanı ekleyip yumuşayana kadar kavur.", ingredients: ["soğan"], action: .saute, subjects: ["soğan"]),
        Case(step: "Kapağı kapalı, kısık ateşte sebzeler yumuşayana kadar pişir.", ingredients: ["kabak"],
             action: .simmer, subjects: []),
        Case(step: "Önceden ısıtılmış 180°C fırında 25 dakika pişir.", ingredients: ["patates"], action: .oven, subjects: []),
        Case(step: "Mercimeği yıka, tencerede 3 su bardağı suyla haşlamaya koy.", ingredients: ["kırmızı mercimek", "su"],
             action: .boil, subjects: ["kırmızı mercimek"]),
        Case(step: "Kalan 5 su bardağı suyu kaynat, 2 yemek kaşığı çayın üzerine dök ve demlenmeye bırak. Fazla demlersen çay acılaşır.",
             ingredients: ["çay", "su"], action: .rest, subjects: ["çay", "su"]),
        Case(step: "Yumurtaları bir kasede çırp.", ingredients: ["yumurta"], action: .whisk, subjects: ["yumurta"]),
        Case(step: "Makarnayı süzüp aynı tencereye geri al, tereyağını ekleyip eriyene kadar karıştır.",
             ingredients: ["makarna", "tereyağı"], action: .stir, subjects: ["makarna", "tereyağı"]),
        Case(step: "Köfteleri tavada çevir.", ingredients: ["kıyma"], action: .flip, subjects: []),
        Case(step: "Havuç ve patatesi ekleyip 2-3 dakika çevir.", ingredients: ["havuç", "patates"],
             action: .saute, subjects: ["havuç", "patates"]),
        Case(step: "Pilavı servis tabağına ters çevir.", ingredients: ["pirinç"], action: .flip, subjects: []),
        Case(step: "Reçeli sıcakken kavanozlara doldur.", ingredients: ["çilek"], action: .add, subjects: []),
        Case(step: "Patatesleri kağıt havluya al.", ingredients: ["patates"], action: .drain, subjects: ["patates"]),
        Case(step: "Hamuru 4 bezeye böl ve her birini oval aç.", ingredients: ["un"], action: .dough, subjects: []),
        Case(step: "Pilavı tabağa al ve sıcak servis et.", ingredients: ["pirinç"], action: .plate, subjects: []),
        Case(step: "Ocaktan alıp 10 dakika dinlendir.", ingredients: ["pirinç"], action: .rest, subjects: []),
        Case(step: "Havucu soyup ince rendele.", ingredients: ["havuç"], action: .grate, subjects: ["havuç"]),
        Case(step: "Tereyağını küçük tavada erit.", ingredients: ["tereyağı"], action: .melt, subjects: ["tereyağı"]),
        Case(step: "Biberleri aynı tavada köz.", ingredients: ["sivri biber"], action: .char, subjects: ["sivri biber"]),
        Case(step: "Domatesleri küp küp doğra; karıştırma.", ingredients: ["domates"], action: .chop, subjects: ["domates"]),
        Case(step: "Ekmeği küp doğra.", ingredients: ["ekmek"], action: .chop, subjects: ["ekmek"]),
        Case(step: "Tadına bak; ekşisi eksikse şimdi tamamla.", ingredients: ["limon"], action: .still, subjects: []),
        Case(step: "Kurabiyeleri yağlı kağıt serili tepsiye diz.", ingredients: ["un"], action: .plate, subjects: []),
        Case(step: "Unu ekle, unutmadan karıştır.", ingredients: ["un"], action: .stir, subjects: ["un"]),
        Case(step: "Fırını 200 dereceye ısıt.", ingredients: ["patates"], action: .oven, subjects: []),
        Case(step: "Pideleri servis tabağına yay.", ingredients: ["pide"], action: .plate, subjects: ["pide"])
    ]

    @Test("Real recipe steps map to the expected action and subject", arguments: StepVisualParserTests.cases)
    func mapsSteps(_ testCase: Case) {
        let visual = StepVisualParser.visual(for: testCase.step, ingredientNames: testCase.ingredients)
        #expect(visual.action == testCase.action)
        #expect(visual.subjects == testCase.subjects)
    }

    @Test("Negative imperatives are not actions")
    func negatives() {
        #expect(StepVisualParser.action(for: "Sakın karıştırma.") == .still)
        #expect(StepVisualParser.action(for: "Kaynatma, sadece ısıt.") == .saute)
    }

    @Test("Sentences split only at sentence punctuation followed by space")
    func sentenceSplit() {
        let parts = StepVisualParser.sentences("3,5 su bardağı ekle. 180°C fırında pişir! Bitti")
        #expect(parts == ["3,5 su bardağı ekle.", "180°C fırında pişir!", "Bitti"])
    }

    @Test("Short ingredient names do not match longer words")
    func shortNames() {
        #expect(StepVisualParser.subjects(in: "Unutmadan karıştır.", ingredientNames: ["un"]).isEmpty)
        #expect(StepVisualParser.subjects(in: "Unu ekle.", ingredientNames: ["un"]) == ["un"])
        #expect(StepVisualParser.subjects(in: "2 su bardağı un ekle.", ingredientNames: ["su", "un"]) == ["un"])
    }

    @Test("Every bundled step parses and almost all get an action")
    func corpus() throws {
        let recipes = try RecipeCatalog.loadBundled()
        var total = 0
        var still = 0
        for recipe in recipes {
            let visuals = StepVisualParser.visuals(for: recipe)
            #expect(visuals.count == recipe.steps.count)
            total += visuals.count
            still += visuals.filter { $0.action == .still }.count
        }
        #expect(total > 2000)
        let coverage = Double(total - still) / Double(total)
        #expect(coverage >= 0.9, "only \(Int(coverage * 100))% of steps got an action")
    }

    @Test("Every action except still is used by the bundled recipes")
    func everyActionUsed() throws {
        let recipes = try RecipeCatalog.loadBundled()
        let used = Set(recipes.flatMap { StepVisualParser.visuals(for: $0).map(\.action) })
        for action in CookAction.allCases where action != .still {
            #expect(used.contains(action), "\(action) is never used")
        }
    }
}
