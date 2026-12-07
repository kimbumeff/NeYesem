import Foundation
import Testing
@testable import NeYesemCore

@Suite("Substitutions")
struct SubstitutionsTests {
    @Test("Butter can be swapped for oil at 1:0,8")
    func butterToOil() throws {
        let first = try #require(Substitutions.substitutes(for: "tereyağı").first)
        #expect(first.substitute == "sıvı yağ")
        #expect(first.ratio == 0.8)
        #expect(first.substituteQuantity(for: 100) == 80)
        #expect(!first.note.isEmpty)
    }

    @Test("Lookup accepts any spelling")
    func spelling() {
        #expect(!Substitutions.substitutes(for: "Tere yağı").isEmpty)
        #expect(Substitutions.substitutes(for: "Kaşar").contains { $0.substitute == "beyaz peynir" })
        #expect(Substitutions.substitutes(for: "Ayçiçek yağı").contains { $0.substitute == "tereyağı" })
    }

    @Test("Unknown or empty names have no swaps")
    func unknown() {
        #expect(Substitutions.substitutes(for: "zzz bilinmeyen").isEmpty)
        #expect(Substitutions.substitutes(for: "").isEmpty)
    }

    @Test("Compound swaps need every part in the pantry")
    func compoundAvailability() {
        #expect(Substitutions.available(for: "yoğurt", in: ["süt"]).isEmpty)
        let swaps = Substitutions.available(for: "yoğurt", in: ["Pınar süt", "limon"])
        #expect(swaps.count == 1)
        #expect(swaps.first?.requires == ["süt", "limon"])
    }

    @Test("Tomato paste can be replaced by grated tomatoes at 1:3")
    func tomatoPaste() throws {
        let swap = try #require(Substitutions.substitutes(for: "salça").first { $0.requires == ["domates"] })
        #expect(swap.ratio == 3)
        #expect(swap.isAvailable(in: ["domates"]))
    }

    @Test("Rice and bulgur swap both ways")
    func riceBulgur() {
        #expect(Substitutions.substitutes(for: "pirinç").contains { $0.substitute == "bulgur" })
        #expect(Substitutions.substitutes(for: "bulgur").contains { $0.substitute == "pirinç" })
    }

    @Test("Varieties find their generic swaps")
    func varieties() {
        #expect(Substitutions.substitutes(for: "süzme yoğurt").contains { $0.original == "yoğurt" })
    }

    @Test("A swap never needs the ingredient being replaced")
    func noSelfSwap() {
        let swaps = Substitutions.substitutes(for: "peynir")
        #expect(swaps.map(\.substitute) == ["lor"])
    }
}
