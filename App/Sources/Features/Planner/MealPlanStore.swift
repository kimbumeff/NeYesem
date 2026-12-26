import Foundation
import NeYesemCore
import Observation
import os

// MARK: - Persistence

/// What the planner keeps between launches: the setup card and the current plan.
struct MealPlanState: Codable, Equatable, Sendable {
    let options: MealPlanOptions
    let plan: MealPlan?

    static let empty = MealPlanState(options: .standard, plan: nil)
}

protocol MealPlanPersistence: Sendable {
    func load() throws -> MealPlanState
    func save(_ state: MealPlanState) throws
}

/// "meal-plan.json" in Application Support, written atomically. Device only.
struct FileMealPlanPersistence: MealPlanPersistence {
    let fileURL: URL

    init(fileURL: URL = FileMealPlanPersistence.defaultURL) {
        self.fileURL = fileURL
    }

    static var defaultURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("meal-plan.json")
    }

    func load() throws -> MealPlanState {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return .empty }
        let data = try Data(contentsOf: fileURL)
        return try JSONDecoder.kitchen.decode(MealPlanState.self, from: data)
    }

    func save(_ state: MealPlanState) throws {
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let data = try JSONEncoder.kitchen.encode(state)
        try data.write(to: fileURL, options: [.atomic, .completeFileProtection])
    }
}

/// In-memory storage for UI tests and previews.
final class InMemoryMealPlanPersistence: MealPlanPersistence, @unchecked Sendable {
    private let lock = NSLock()
    private var state: MealPlanState

    init(_ state: MealPlanState = .empty) {
        self.state = state
    }

    func load() throws -> MealPlanState {
        lock.lock()
        defer { lock.unlock() }
        return state
    }

    func save(_ state: MealPlanState) throws {
        lock.lock()
        defer { lock.unlock() }
        self.state = state
    }
}

// MARK: - Store

/// The weekly menu ("Haftalık menü"). Generation itself is the pure `MealPlanner`; this store
/// keeps the result, the setup options and the "Değiştir" history, and saves every change.
@MainActor
@Observable
final class MealPlanStore {
    private(set) var options: MealPlanOptions = .standard
    private(set) var plan: MealPlan?
    /// Human-readable problem to show in UI; never a raw error.
    var userMessage: String?
    /// True once the user touched the setup card or made a plan (then default servings stop applying).
    private(set) var hasSavedState = false

    /// Recipes already offered per slot by "Değiştir", so repeated taps cycle through alternatives.
    private var unreadable = false
    private var offered: [MealPlanSlotKey: Set<String>] = [:]
    private let persistence: any MealPlanPersistence
    private let makeSeed: () -> UInt64
    private let now: () -> Date
    private let logger = Logger(subsystem: "com.neyesem.app", category: "MealPlanStore")

    init(
        persistence: any MealPlanPersistence,
        makeSeed: @escaping () -> UInt64 = { UInt64.random(in: 1...UInt64(UInt32.max)) },
        now: @escaping () -> Date = Date.init
    ) {
        self.persistence = persistence
        self.makeSeed = makeSeed
        self.now = now
        load()
    }

    /// File-backed store, or an in-memory one with reproducible seeds under UI tests.
    static func makeDefault() -> MealPlanStore {
        guard ProcessInfo.processInfo.arguments.contains("-uiTesting") else {
            return MealPlanStore(persistence: FileMealPlanPersistence())
        }
        var counter: UInt64 = 41
        return MealPlanStore(persistence: InMemoryMealPlanPersistence(), makeSeed: {
            counter += 1
            return counter
        })
    }

    // MARK: Setup

    func setOptions(_ newOptions: MealPlanOptions) {
        guard newOptions != options else { return }
        options = newOptions
        save()
    }

    /// Uses the profile's default servings until the user picks something themselves.
    func adoptDefaultServings(_ servings: Int) {
        guard !hasSavedState, plan == nil, servings != options.servings else { return }
        options = options.with(servings: servings)
    }

    /// True when the setup card no longer matches the shown plan.
    var hasPendingOptionChanges: Bool {
        guard let plan else { return false }
        return plan.options != options
    }

    // MARK: Plan

    /// Builds a new plan with the current options; locked slots of the current plan are kept.
    /// Returns false when nothing could be planned (no safe recipe fits).
    @discardableResult
    func generate(with planner: MealPlanner) -> Bool {
        let seed = makeSeed()
        let next = planner.makePlan(
            options: options,
            seed: seed,
            locked: plan?.lockedRecipes ?? [:],
            createdAt: now()
        )
        offered = [:]
        plan = next
        save()
        return !next.isEmpty
    }

    /// "Değiştir": next best candidate for the slot, cycling once every alternative was shown.
    /// Returns false when the slot has no alternative at all.
    @discardableResult
    func swap(_ key: MealPlanSlotKey, with planner: MealPlanner) -> Bool {
        guard let current = plan, let slot = current.slot(key), !slot.isLocked else { return false }
        var shown = offered[key] ?? []
        if let id = slot.recipeId { shown.insert(id) }
        var candidate = planner.swapping(key, in: current, skipping: shown)
        if candidate == nil, !shown.isEmpty {
            // Every alternative was offered once: start a new round.
            shown = slot.recipeId.map { Set([$0]) } ?? Set<String>()
            candidate = planner.swapping(key, in: current, skipping: shown)
        }
        guard let swapped = candidate, let newId = swapped.slot(key)?.recipeId else { return false }
        offered[key] = shown.union([newId])
        plan = swapped
        save()
        return true
    }

    func toggleLock(_ key: MealPlanSlotKey) {
        guard let current = plan, current.slot(key)?.recipeId != nil else { return }
        plan = current.togglingLock(key)
        save()
    }

    /// Stores an AI-refined plan (already validated by `AIClient.refineMealPlan`).
    func applyRefined(_ refined: MealPlan) {
        offered = [:]
        plan = refined
        save()
    }

    func clear() {
        offered = [:]
        plan = nil
        save()
    }

    // MARK: Saving

    private func load() {
        do {
            let state = try persistence.load()
            options = state.options
            plan = state.plan
            hasSavedState = state != .empty
        } catch {
            logger.error("Meal plan load failed: \(String(describing: error), privacy: .private)")
            unreadable = true
            userMessage = String(appLocalized: "Kayıtlı verilerin okunamadı. Verilerini korumak için bu dosyaya kayıt durduruldu.")
        }
    }

    private func save() {
        guard !unreadable else {
            userMessage = String(appLocalized: "Kayıtlı verilerin okunamadı. Verilerini korumak için bu dosyaya kayıt durduruldu.")
            return
        }
        do {
            try persistence.save(MealPlanState(options: options, plan: plan))
            hasSavedState = true
        } catch {
            logger.error("Meal plan save failed: \(String(describing: error), privacy: .private)")
            userMessage = String(appLocalized: "Menün kaydedilemedi. Lütfen tekrar dene.")
        }
    }
}
