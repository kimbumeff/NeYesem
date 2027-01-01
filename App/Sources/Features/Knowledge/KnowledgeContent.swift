import Foundation
import NeYesemCore
import os
import SwiftUI

/// Bundled kitchen-knowledge content, loaded once. A failed load is logged and leaves the
/// section empty instead of crashing (Core tests guarantee the bundled files decode).
@MainActor
enum KnowledgeContent {
    nonisolated private static let logger = Logger(subsystem: "com.neyesem.app", category: "Knowledge")

    static let techniques: [TechniqueGuide] = {
        do {
            return try TechniqueLibrary.loadBundled()
        } catch {
            KnowledgeContent.logger.error("Technique guides failed to load: \(String(describing: error), privacy: .private)")
            return []
        }
    }()

    static let ingredients: [IngredientGuide] = {
        do {
            return try IngredientGuideLibrary.loadBundled()
        } catch {
            KnowledgeContent.logger.error("Ingredient guides failed to load: \(String(describing: error), privacy: .private)")
            return []
        }
    }()

    // Exact TR/EN names only. Similar varieties and ambiguous translations are not interchangeable.
    static let productNames: [String: IngredientGuide] = {
        var names = [String: IngredientGuide]()
        var ambiguous = Set<String>()
        for guide in ingredients {
            for name in [guide.name, IngredientNames.display(guide.name, in: .en)] {
                let key = TextSearch.fold(name)
                if let other = names[key], other.name != guide.name { ambiguous.insert(key) }
                names[key] = guide
            }
        }
        for key in ambiguous { names.removeValue(forKey: key) }
        return names
    }()

    static func foodTip(_ question: String) -> String? {
        let q = TextSearch.fold(question.trimmingCharacters(in: CharacterSet(charactersIn: " ?\n\t")))
        let name: String
        let store: Bool
        if q.hasSuffix(" nasil saklanir") {
            name = String(q.dropLast(" nasil saklanir".count))
            store = true
        } else if q.hasSuffix(" nasil secilir") {
            name = String(q.dropLast(" nasil secilir".count))
            store = false
        } else if q.hasPrefix("how do i store ") || q.hasPrefix("how do i choose ") {
            store = q.hasPrefix("how do i store ")
            name = String(q.dropFirst(store ? "how do i store ".count : "how do i choose ".count))
        } else { return nil }
        guard let guide = productNames[name] else { return nil }
        return store ? guide.displayStore : guide.displayChoose
    }

    static let bundledCollections: [CuratedCollection] = {
        do {
            return try CuratedContentProvider.loadBundled()
        } catch {
            KnowledgeContent.logger.error("Curated collections failed to load: \(String(describing: error), privacy: .private)")
            return []
        }
    }()

    /// Ingredients that have bundled artwork (the encyclopedia only shows those).
    static var illustratedIngredients: [IngredientGuide] {
        ingredients.filter { Illustration.ingredient($0.name) != nil }
    }

    private static var remoteCache: (json: String, collections: [CuratedCollection])?

    /// Collections to show: the Remote Config override (`curated_collections_json`) when it is
    /// usable, otherwise the bundled list. Decoding is cached per JSON string.
    static func collections(remoteJSON: String?) -> [CuratedCollection] {
        guard let remoteJSON, !remoteJSON.isEmpty else { return bundledCollections }
        if let cached = remoteCache, cached.json == remoteJSON { return cached.collections }
        let resolved = CuratedContentProvider.collections(remoteJSON: remoteJSON, bundled: bundledCollections)
        remoteCache = (remoteJSON, resolved)
        return resolved
    }

    static func ingredientGuide(for name: String) -> IngredientGuide? {
        IngredientGuideLibrary.guide(for: name, in: ingredients)
    }

    static func technique(id: String) -> TechniqueGuide? {
        techniques.first { $0.id == id }
    }
}

/// Number formatting for converter results ("1,5", "110", "0,33").
enum KnowledgeFormat {
    static func number(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.locale = AppLocale.locale
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 0
        let magnitude = abs(value)
        formatter.maximumFractionDigits = magnitude >= 100 ? 0 : (magnitude >= 10 ? 1 : 2)
        return formatter.string(from: NSNumber(value: value)) ?? String(format: "%.2f", value)
    }

    /// "3 gün", "≈ 2 ay", "≈ 1 yıl".
    static func shelfLife(days: Int) -> String {
        if days >= 360 { return String(appLocalized: "≈ \(days / 360) yıl") }
        if days >= 60 { return String(appLocalized: "≈ \(days / 30) ay") }
        if days >= 14, days % 7 == 0 { return String(appLocalized: "\(days / 7) hafta") }
        return String(appLocalized: "\(days) gün")
    }
}

extension TechniqueGroup {
    var tint: Color {
        switch self {
        case .hazirlik: return .olive
        case .pisirme: return .accent
        case .hamurTatli: return .cobalt
        case .temel: return .mustard
        }
    }

    var symbolName: String {
        switch self {
        case .hazirlik: return "carrot.fill"
        case .pisirme: return "flame.fill"
        case .hamurTatli: return "birthday.cake.fill"
        case .temel: return "book.closed.fill"
        }
    }
}
