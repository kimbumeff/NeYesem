import SwiftUI

/// Pictures for the technique guides (TestFlight feedback: the guides were text only). Reuses
/// the cut-out recipe and ingredient artwork: the first asset is the hero, the rest are the
/// supporting ingredients set beside it. Guides without an entry show no picture.
enum TechniqueArt {
    static let assets: [String: [String]] = [
        "pirinc-pilavi": ["recipe-pirinc-pilavi", "ing-pirinc", "ing-tereyagi"],
        "bakliyat-islatma": ["recipe-kuru-fasulye", "ing-kuru-fasulye", "ing-nohut"],
        "sogan-kavurma": ["ing-sogan", "ing-mor-sogan", "ing-sivi-yag"],
        "et-muhurleme": ["ing-bonfile", "ing-kusbasi", "ing-tereyagi"],
        "yumurta-haslama": ["ing-yumurta", "recipe-cilbir", "ing-tuz"],
        "makarna-al-dente": ["recipe-domatesli-makarna", "ing-makarna", "ing-tuz"],
        "bulgur-pilavi": ["recipe-bulgur-pilavi", "ing-bulgur", "ing-domates-salcasi"],
        "hamur-mayalama": ["recipe-koy-ekmegi", "ing-maya", "ing-un"],
        "yufka-borek": ["recipe-tepsi-boregi", "ing-yufka", "ing-beyaz-peynir"],
        "dograma-teknikleri": ["ing-havuc", "ing-sogan", "ing-patates"],
        "sarimsak-domates-soyma": ["ing-domates", "ing-sarimsak"],
        "kizartma-yagi": ["recipe-patates-kizartmasi", "ing-sivi-yag", "ing-patates"],
        "corba-terbiyesi": ["recipe-terbiyeli-tavuk-corbasi", "ing-yumurta", "ing-limon"],
        "serbet-kivami": ["recipe-sekerpare", "ing-seker", "ing-limon"],
        "et-yumusatma": ["recipe-tas-kebabi", "ing-kusbasi", "ing-sogan"],
        "balik-temizleme": ["ing-levrek", "ing-cipura", "ing-limon"],
        "tava-yapismasin": ["recipe-sahanda-yumurta", "ing-tereyagi", "ing-zeytinyagi"],
        "kek-kabarsin": ["recipe-sade-kek", "ing-kabartma-tozu", "ing-yumurta"],
        "sutlu-tatli-kivami": ["recipe-sutlac", "ing-sut", "ing-pirinc-unu"],
        "baharat-kavurma": ["ing-pul-biber", "ing-kimyon", "ing-karabiber"],
        "yogurt-kesilmesin": ["recipe-yayla-corbasi", "ing-yogurt", "ing-un"],
        "salata-sosu": ["recipe-coban-salatasi", "ing-zeytinyagi", "ing-nar-eksisi"],
        "haslama-buhar": ["ing-brokoli", "ing-havuc", "ing-patates"],
        "firin-dereceleri": ["recipe-firinda-patatesli-tavuk", "ing-patates", "ing-biberiye"],
        "mutfak-hijyeni": ["ing-limon", "ing-sirke", "ing-su"]
    ]

    static func hero(for guideID: String) -> String? { assets[guideID]?.first }

    static func supporting(for guideID: String) -> [String] { Array((assets[guideID] ?? []).dropFirst()) }
}

/// Hero composition for a guide: the main dish large on the trailing side, the supporting
/// ingredients smaller in front of it on the leading side (like the home screen headline).
struct TechniqueHeroArt: View {
    let guideID: String
    let title: String

    /// Share of the content width the hero plate takes.
    private static let heroFraction: CGFloat = 0.62
    private static let maxHero: CGFloat = 320

    var body: some View {
        if let hero = TechniqueArt.hero(for: guideID) {
            ZStack(alignment: .bottomLeading) {
                PlateImage(assetName: hero, title: title, size: .hero)
                    .containerRelativeFrame(.horizontal) { width, _ in
                        min(width * Self.heroFraction, Self.maxHero)
                    }
                    .frame(maxWidth: .infinity, alignment: .trailing)
                HStack(alignment: .bottom, spacing: Space.s2) {
                    ForEach(TechniqueArt.supporting(for: guideID), id: \.self) { asset in
                        PlateImage(assetName: asset, title: title, size: .m)
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
            .accessibilityIdentifier("technique.hero.\(guideID)")
        }
    }
}
