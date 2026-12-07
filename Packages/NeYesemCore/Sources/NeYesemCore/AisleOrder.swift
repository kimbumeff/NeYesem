import Foundation

/// Supermarket sections in the order a typical Turkish market is walked.
public enum StoreAisle: Int, CaseIterable, Comparable, Sendable {
    case manav
    case kasapSarkuteri
    case sutKahvaltilik
    case firin
    case kuruGidaBakliyat
    case baharatSos
    case dondurulmus
    case icecek
    case temizlikDiger

    public var title: String {
        switch self {
        case .manav: return "Manav"
        case .kasapSarkuteri: return "Kasap & Şarküteri"
        case .sutKahvaltilik: return "Süt & Kahvaltılık"
        case .firin: return "Fırın"
        case .kuruGidaBakliyat: return "Kuru Gıda & Bakliyat"
        case .baharatSos: return "Baharat & Sos"
        case .dondurulmus: return "Dondurulmuş"
        case .icecek: return "İçecek"
        case .temizlikDiger: return "Temizlik & Diğer"
        }
    }

    public static func < (lhs: StoreAisle, rhs: StoreAisle) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

/// Items of one aisle, in their original list order.
public struct AisleSection<Item> {
    public let aisle: StoreAisle
    public let items: [Item]

    public init(aisle: StoreAisle, items: [Item]) {
        self.aisle = aisle
        self.items = items
    }

    public var title: String { aisle.title }
}

extension AisleSection: Identifiable {
    public var id: StoreAisle { aisle }
}

extension AisleSection: Equatable where Item: Equatable {}
extension AisleSection: Hashable where Item: Hashable {}
extension AisleSection: Sendable where Item: Sendable {}

/// Groups shopping items by supermarket aisle.
public enum AisleOrder {
    /// Whole-word keywords that override the category ("dondurulmuş bezelye" → Dondurulmuş).
    /// Checked in order; the first hit wins.
    static let overrides: [(StoreAisle, [String])] = [
        (.dondurulmus, ["dondurulmuş", "donuk", "dondurma", "buz"]),
        (.temizlikDiger, [
            "deterjan", "sabun", "şampuan", "peçete", "kağıt havlu", "tuvalet kağıdı", "çöp poşeti",
            "bulaşık", "çamaşır", "yumuşatıcı", "çamaşır suyu", "diş macunu", "streç film", "folyo",
            "pişirme kağıdı", "sünger"
        ]),
        (.kuruGidaBakliyat, ["un", "şeker", "toz şeker", "sıvı yağ", "zeytinyağı", "ayçiçek yağı"])
    ]

    /// Aisle for a food category.
    public static func aisle(for category: FoodCategory) -> StoreAisle {
        switch category {
        case .sebzeMeyve: return .manav
        case .etTavuk, .balikDeniz: return .kasapSarkuteri
        case .sutUrunleri, .kahvaltilik: return .sutKahvaltilik
        case .firin: return .firin
        case .kuruGida, .bakliyat, .atistirmalik, .tatliMalzemeleri: return .kuruGidaBakliyat
        case .temelMalzemeler: return .baharatSos
        case .icecek: return .icecek
        case .diger: return .temizlikDiger
        }
    }

    /// Aisle for a product name; `category` is guessed from the name when not given.
    public static func aisle(forName name: String, category: FoodCategory? = nil) -> StoreAisle {
        let plain = TextNormalizer.strippingPunctuation(TextNormalizer.normalize(name))
        for (aisle, keywords) in overrides where keywords.contains(where: { TextNormalizer.containsWord(plain, $0) }) {
            return aisle
        }
        return aisle(for: category ?? CategoryGuesser.guess(name))
    }

    /// Sections in aisle order; empty aisles are left out and items keep their list order.
    public static func grouped<Item>(
        items: [Item],
        name: (Item) -> String,
        category: ((Item) -> FoodCategory?)? = nil
    ) -> [AisleSection<Item>] {
        var buckets: [StoreAisle: [Item]] = [:]
        for item in items {
            let section = aisle(forName: name(item), category: category?(item))
            buckets[section, default: []].append(item)
        }
        return StoreAisle.allCases.compactMap { aisle in
            guard let bucket = buckets[aisle], !bucket.isEmpty else { return nil }
            return AisleSection(aisle: aisle, items: bucket)
        }
    }
}
