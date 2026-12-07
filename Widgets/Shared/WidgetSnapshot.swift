import Foundation

// Compiled into BOTH the app and the widget extension (see project.yml). Foundation only:
// the extension does not link NeYesemCore, so everything a widget shows is flattened here.

/// What the home screen widgets show. Written by the app (`WidgetSnapshotWriter`) into the
/// App Group container as JSON; read by the widget extension.
struct WidgetSnapshot: Codable, Equatable, Sendable {
    static let currentVersion = 1

    var version: Int
    var generatedAt: Date
    /// Recipe ideas, best first ("Bugün ne pişirsem?").
    var suggestions: [WidgetRecipe]
    /// Pantry items closest to spoiling, soonest first ("Bozulmak üzere").
    var expiring: [WidgetPantryItem]
    /// Unchecked shopping items, in list order ("Alışveriş listesi").
    var shopping: [WidgetShoppingItem]
    /// Every unchecked item on the list (`shopping` holds only the first few).
    var shoppingPendingCount: Int

    static let empty = WidgetSnapshot(
        version: currentVersion,
        generatedAt: .distantPast,
        suggestions: [],
        expiring: [],
        shopping: [],
        shoppingPendingCount: 0
    )

    /// Same widget content, ignoring when it was generated.
    func hasSameContent(as other: WidgetSnapshot) -> Bool {
        suggestions == other.suggestions
            && expiring == other.expiring
            && shopping == other.shopping
            && shoppingPendingCount == other.shoppingPendingCount
    }
}

struct WidgetRecipe: Codable, Equatable, Hashable, Sendable, Identifiable {
    var id: String
    var title: String
    var minutes: Int
    /// `RecipeCategory.rawValue` ("kahvalti", "corba", "ana_yemek"…), for colour and emoji.
    var categoryKey: String
    var categoryName: String
    /// 0 = can cook now, 1 = one ingredient to buy, …
    var missingCount: Int
    /// File name of a small JPEG inside `WidgetSharedStorage.artDirectory`, if exported.
    var artFileName: String?
}

struct WidgetPantryItem: Codable, Equatable, Hashable, Sendable, Identifiable {
    var id: String
    var name: String
    /// SF Symbol of the food category.
    var symbolName: String
    var expiresAt: Date
}

struct WidgetShoppingItem: Codable, Equatable, Hashable, Sendable, Identifiable {
    var id: String
    var name: String
    /// "500 g", "2 adet"; nil when no amount was given.
    var detail: String?
}

/// Something the user did in a widget that the app must apply to the real store on launch.
struct WidgetPendingAction: Codable, Equatable, Sendable {
    enum Kind: String, Codable, Sendable {
        /// Mark a shopping item as bought.
        case checkShoppingItem
    }

    var kind: Kind
    var itemID: String
    var createdAt: Date
}

/// Deep links the widgets and the Live Activity open (`neyesem://…`).
enum NeYesemDeepLink: Equatable, Sendable {
    case recipe(id: String)
    case shopping
    case pantry
    case cooking

    static let scheme = "neyesem"

    var url: URL {
        switch self {
        case let .recipe(id):
            let escaped = id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? id
            return URL(string: "\(Self.scheme)://recipe/\(escaped)") ?? Self.fallbackURL
        case .shopping:
            return URL(string: "\(Self.scheme)://shopping") ?? Self.fallbackURL
        case .pantry:
            return URL(string: "\(Self.scheme)://pantry") ?? Self.fallbackURL
        case .cooking:
            return URL(string: "\(Self.scheme)://cooking") ?? Self.fallbackURL
        }
    }

    /// Parses `neyesem://recipe/<id>`, `neyesem://shopping`, `neyesem://pantry`, `neyesem://cooking`.
    init?(url: URL) {
        guard url.scheme?.lowercased() == Self.scheme, let host = url.host?.lowercased() else { return nil }
        switch host {
        case "recipe":
            let id = url.pathComponents.filter { $0 != "/" }.first ?? ""
            guard !id.isEmpty else { return nil }
            self = .recipe(id: id)
        case "shopping":
            self = .shopping
        case "pantry":
            self = .pantry
        case "cooking":
            self = .cooking
        default:
            return nil
        }
    }

    private static let fallbackURL = URL(fileURLWithPath: "/")
}

/// Files shared through the App Group container. Every call is safe without the entitlement
/// (unsigned CI builds, previews): the container is then nil and reads return nothing.
enum WidgetSharedStorage {
    static let appGroupID = "group.com.neyesem.app"

    static var containerURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID)
    }

    static var snapshotURL: URL? { containerURL?.appendingPathComponent("widget-snapshot.json") }
    static var pendingActionsURL: URL? { containerURL?.appendingPathComponent("widget-pending-actions.json") }
    static var artDirectory: URL? { containerURL?.appendingPathComponent("WidgetArt", isDirectory: true) }

    static func artURL(_ fileName: String) -> URL? {
        artDirectory?.appendingPathComponent(fileName)
    }

    // MARK: Snapshot

    static func loadSnapshot() -> WidgetSnapshot? {
        guard let url = snapshotURL, let data = try? Data(contentsOf: url) else { return nil }
        guard let snapshot = try? JSONDecoder().decode(WidgetSnapshot.self, from: data),
              snapshot.version == WidgetSnapshot.currentVersion else { return nil }
        return snapshot
    }

    static func save(_ snapshot: WidgetSnapshot) throws {
        guard let url = snapshotURL else { throw WidgetStorageError.noContainer }
        let data = try JSONEncoder().encode(snapshot)
        try data.write(to: url, options: [.atomic])
    }

    // MARK: Pending actions

    static func loadPendingActions() -> [WidgetPendingAction] {
        guard let url = pendingActionsURL, let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([WidgetPendingAction].self, from: data)) ?? []
    }

    static func appendPendingAction(_ action: WidgetPendingAction) throws {
        let current = loadPendingActions().filter { !($0.kind == action.kind && $0.itemID == action.itemID) }
        try savePendingActions(current + [action])
    }

    /// Removes the given actions, keeping any a widget added in the meantime.
    static func removePendingActions(_ handled: [WidgetPendingAction]) throws {
        let remaining = loadPendingActions().filter { !handled.contains($0) }
        try savePendingActions(remaining)
    }

    private static func savePendingActions(_ actions: [WidgetPendingAction]) throws {
        guard let url = pendingActionsURL else { throw WidgetStorageError.noContainer }
        let data = try JSONEncoder().encode(actions)
        try data.write(to: url, options: [.atomic])
    }
}

enum WidgetStorageError: Error {
    case noContainer
}
