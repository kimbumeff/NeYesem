import Foundation
import Testing
@testable import NeYesemCore

private struct ListEntry: Equatable {
    let name: String
    let category: FoodCategory?
}

@Suite("AisleOrder")
struct AisleOrderTests {
    @Test("Products land in their supermarket aisle", arguments: [(String, StoreAisle)]([
        ("domates", .manav), ("kıyma", .kasapSarkuteri), ("süt", .sutKahvaltilik), ("yumurta", .sutKahvaltilik),
        ("ekmek", .firin), ("mercimek", .kuruGidaBakliyat), ("un", .kuruGidaBakliyat), ("şeker", .kuruGidaBakliyat),
        ("karabiber", .baharatSos), ("tarçın", .baharatSos), ("dondurulmuş bezelye", .dondurulmus),
        ("Bulaşık deterjanı", .temizlikDiger), ("maden suyu", .icecek), ("zzz bilinmeyen", .temizlikDiger)
    ]))
    func aisles(name: String, aisle: StoreAisle) {
        #expect(AisleOrder.aisle(forName: name) == aisle)
    }

    @Test("Shopping items are grouped in walking order, keeping list order inside a section")
    func grouping() {
        let names = ["süt", "domates", "kıyma", "deterjan", "elma", "ekmek"]
        let sections = AisleOrder.grouped(items: names, name: { $0 })
        #expect(sections.map(\.aisle) == [.manav, .kasapSarkuteri, .sutKahvaltilik, .firin, .temizlikDiger])
        #expect(sections.first?.items == ["domates", "elma"])
        #expect(sections.first?.title == "Manav")
    }

    @Test("An explicit category wins over guessing, keyword overrides win over both")
    func categoryAccessor() {
        let entries = [
            ListEntry(name: "zzz özel", category: .etTavuk),
            ListEntry(name: "dondurulmuş köfte", category: .etTavuk),
            ListEntry(name: "domates", category: nil)
        ]
        let sections = AisleOrder.grouped(items: entries, name: { $0.name }, category: { $0.category })
        #expect(sections.map(\.aisle) == [.manav, .kasapSarkuteri, .dondurulmus])
    }

    @Test("Empty list gives no sections")
    func empty() {
        #expect(AisleOrder.grouped(items: [String](), name: { $0 }).isEmpty)
    }

    @Test("Aisles sort in walking order and all have titles")
    func ordering() {
        #expect(StoreAisle.allCases.sorted() == StoreAisle.allCases)
        #expect(StoreAisle.manav < StoreAisle.temizlikDiger)
        #expect(StoreAisle.allCases.allSatisfy { !$0.title.isEmpty })
    }
}
