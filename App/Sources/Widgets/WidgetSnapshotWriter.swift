import Foundation
import NeYesemCore
import os
import SwiftUI
import UIKit
import WidgetKit

/// Keeps the home screen widgets in step with the kitchen: flattens `KitchenStore` into a
/// `WidgetSnapshot` in the App Group container, exports small recipe pictures next to it,
/// and asks WidgetKit to reload (debounced). Also applies what the user ticked in a widget.
/// Does nothing under UI tests or when the App Group is unavailable (unsigned CI builds).
@MainActor
final class WidgetSnapshotWriter {
    static let shared = WidgetSnapshotWriter()

    private static let maxSuggestions = 6
    private static let maxExpiring = 3
    private static let maxShopping = 8
    /// Pixel size of exported recipe pictures (square, JPEG): sharp enough for a medium widget.
    private static let artPixels: CGFloat = 360
    private static let reloadDelay: Duration = .seconds(2)

    private let isEnabled: Bool
    private let logger = Logger(subsystem: "com.neyesem.app", category: "WidgetSnapshot")
    private var lastWritten: WidgetSnapshot?
    private var reloadTask: Task<Void, Never>?
    private var needsReload = false
    private var exportedArt: Set<String> = []

    init(isEnabled: Bool = !ProcessInfo.processInfo.arguments.contains("-uiTesting")) {
        self.isEnabled = isEnabled && WidgetSharedStorage.containerURL != nil
    }

    // MARK: Writing

    /// Writes a fresh snapshot when the widget content changed; reloads timelines shortly after.
    func update(from store: KitchenStore) {
        guard isEnabled else { return }
        let snapshot = makeSnapshot(from: store)
        if let lastWritten, lastWritten.hasSameContent(as: snapshot) { return }
        do {
            try WidgetSharedStorage.save(snapshot)
            lastWritten = snapshot
            scheduleReload()
        } catch {
            logger.error("Widget snapshot save failed: \(String(describing: error), privacy: .private)")
        }
    }

    /// Reloads right away if a reload is still waiting (call when the app goes to background).
    func flushReload() {
        guard needsReload else { return }
        reloadTask?.cancel()
        reloadTask = nil
        reloadNow()
    }

    private func scheduleReload() {
        needsReload = true
        reloadTask?.cancel()
        reloadTask = Task { [weak self] in
            try? await Task.sleep(for: Self.reloadDelay)
            guard !Task.isCancelled else { return }
            self?.reloadNow()
        }
    }

    private func reloadNow() {
        needsReload = false
        WidgetCenter.shared.reloadAllTimelines()
    }

    // MARK: Widget actions

    /// Applies shopping ticks made in the widget to the real list, then forgets them.
    func applyPendingActions(to store: KitchenStore) {
        guard isEnabled else { return }
        let actions = WidgetSharedStorage.loadPendingActions()
        guard !actions.isEmpty else { return }
        for action in actions {
            switch action.kind {
            case .checkShoppingItem:
                // Look the item up again each time: every toggle replaces the list.
                if let item = store.shopping.first(where: { $0.id.uuidString == action.itemID && !$0.isChecked }) {
                    store.toggleShopping(item)
                }
            }
        }
        do {
            try WidgetSharedStorage.removePendingActions(actions)
        } catch {
            logger.error("Widget actions cleanup failed: \(String(describing: error), privacy: .private)")
        }
        // The store change triggers `update`, but force it in case nothing changed (item already gone).
        lastWritten = nil
        update(from: store)
    }

    // MARK: Snapshot

    private func makeSnapshot(from store: KitchenStore) -> WidgetSnapshot {
        let pendingTicks = Set(
            WidgetSharedStorage.loadPendingActions()
                .filter { $0.kind == .checkShoppingItem }
                .map(\.itemID)
        )
        let unchecked = store.shopping.filter { !$0.isChecked && !pendingTicks.contains($0.id.uuidString) }
        return WidgetSnapshot(
            version: WidgetSnapshot.currentVersion,
            generatedAt: Date(),
            suggestions: suggestions(from: store),
            expiring: expiring(from: store),
            shopping: unchecked.prefix(Self.maxShopping).map(Self.widgetItem),
            shoppingPendingCount: unchecked.count
        )
    }

    /// Ready-to-cook recipes first, then the ones missing a single ingredient. Ready recipes rotate
    /// (`SuggestionRotation`): new each day and whenever the pantry changes, instead of always the
    /// alphabetically first six.
    private func suggestions(from store: KitchenStore) -> [WidgetRecipe] {
        let seed = SuggestionRotation.seed(day: Date(), pantryCount: store.inventory.count)
        let ready = SuggestionRotation.pick(store.cookableNow, count: Self.maxSuggestions, seed: seed)
        let nearly = store.safeMatches.filter { $0.tier == .oneMissing }
        return (ready + nearly)
            .prefix(Self.maxSuggestions)
            .map { match in
                let recipe = match.recipe
                return WidgetRecipe(
                    id: recipe.id,
                    title: recipe.displayTitle,
                    minutes: recipe.cookingTimeMinutes,
                    categoryKey: recipe.category.rawValue,
                    categoryName: recipe.category.displayName.localizedKey,
                    missingCount: match.missingCount,
                    artFileName: Illustration.recipe(recipe).flatMap { self.exportArt(named: $0) }
                )
            }
    }

    private func expiring(from store: KitchenStore) -> [WidgetPantryItem] {
        store.inventory
            .compactMap { item -> (item: InventoryItem, date: Date)? in
                store.expiry(of: item).map { (item: item, date: $0) }
            }
            .sorted { $0.date < $1.date }
            .prefix(Self.maxExpiring)
            .map { entry in
                WidgetPantryItem(
                    id: entry.item.id.uuidString,
                    name: IngredientNames.displayStored(entry.item.displayName),
                    symbolName: entry.item.category.symbolName,
                    expiresAt: entry.date
                )
            }
    }

    private static func widgetItem(_ item: ShoppingItem) -> WidgetShoppingItem {
        WidgetShoppingItem(
            id: item.id.uuidString,
            name: IngredientNames.displayStored(item.displayName),
            detail: LocalizedQuantity.format(item.quantity, item.unit)
        )
    }

    // MARK: Artwork

    /// Copies a bundled illustration into the App Group as a small JPEG (once per name).
    private func exportArt(named name: String) -> String? {
        let fileName = "\(name).jpg"
        if exportedArt.contains(fileName) { return fileName }
        guard let directory = WidgetSharedStorage.artDirectory,
              let url = WidgetSharedStorage.artURL(fileName) else { return nil }
        if FileManager.default.fileExists(atPath: url.path) {
            exportedArt.insert(fileName)
            return fileName
        }
        guard let image = UIImage(named: name), image.size.width > 0, image.size.height > 0,
              let data = Self.squareJPEG(image, side: Self.artPixels) else { return nil }
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try data.write(to: url, options: [.atomic])
            exportedArt.insert(fileName)
            return fileName
        } catch {
            logger.error("Widget art export failed: \(String(describing: error), privacy: .private)")
            return nil
        }
    }

    /// Aspect-fills `image` into a `side`×`side` pixel square.
    private static func squareJPEG(_ image: UIImage, side: CGFloat) -> Data? {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format)
        let scale = max(side / image.size.width, side / image.size.height)
        let drawn = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let rendered = renderer.image { _ in
            image.draw(in: CGRect(
                x: (side - drawn.width) / 2,
                y: (side - drawn.height) / 2,
                width: drawn.width,
                height: drawn.height
            ))
        }
        return rendered.jpegData(compressionQuality: 0.78)
    }
}

/// One-line hookup for the root view: keeps widgets current and applies widget ticks.
private struct WidgetSnapshotSyncModifier: ViewModifier {
    @Environment(KitchenStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .task { applyAndSync() }
            .onChange(of: store.inventory) { sync() }
            .onChange(of: store.shopping) { sync() }
            .onChange(of: store.preferences) { sync() }
            .onChange(of: store.savedRecipes.count) { sync() }
            .onChange(of: scenePhase) { _, phase in
                switch phase {
                case .active: applyAndSync()
                case .background: WidgetSnapshotWriter.shared.flushReload()
                default: break
                }
            }
    }

    private func sync() {
        WidgetSnapshotWriter.shared.update(from: store)
    }

    private func applyAndSync() {
        WidgetSnapshotWriter.shared.applyPendingActions(to: store)
        WidgetSnapshotWriter.shared.update(from: store)
    }
}

extension View {
    /// Writes the widget snapshot whenever the kitchen changes. Needs `KitchenStore` in the environment.
    func widgetSnapshotSync() -> some View {
        modifier(WidgetSnapshotSyncModifier())
    }
}
