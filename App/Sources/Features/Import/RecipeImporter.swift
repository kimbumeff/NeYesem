import Foundation
import NeYesemCore
import os

/// How an imported recipe was read; shown on the preview.
enum RecipeImportMethod: Hashable {
    /// schema.org data on the page, no AI involved.
    case structuredData
    case localNote
    /// The AI rewrote pasted text or a page without structured data.
    case ai
}

/// A recipe ready for the editable preview.
struct ImportedRecipe: Hashable, Identifiable {
    let id = UUID()
    let recipe: Recipe
    let method: RecipeImportMethod
    /// "nefisyemektarifleri.com" for links; `nil` for pasted text.
    let sourceHost: String?
}

/// Why an import failed, with Turkish, user-facing text.
enum RecipeImportFailure: Error, Equatable {
    case textTooShort
    case fetchFailed
    case noRecipeOnPage
    case ai(AIServiceError)

    var message: String {
        switch self {
        case .textTooShort:
            return String(appLocalized: "Biraz daha metin lazım: malzemeler ve yapılışı da olsun.")
        case .fetchFailed:
            return String(appLocalized: "Sayfaya ulaşamadık. Bağlantını kontrol et ya da tarif metnini kopyalayıp buraya yapıştır.")
        case .noRecipeOnPage:
            return String(appLocalized: "Bu sayfada tarif bulamadık. Tarifin metnini kopyalayıp yapıştırmayı dene.")
        case .ai(.nothingFound):
            return String(appLocalized: "Bu metinden bir tarif çıkaramadık. Malzemeler ve yapılışı da metinde olsun.")
        case let .ai(error):
            return error.message
        }
    }

    var aiError: AIServiceError? {
        if case let .ai(error) = self { return error }
        return nil
    }
}

/// Link → fetch → JSON-LD (deterministic) → AI fallback on the page text. Text → local note parser → AI fallback.
@MainActor
struct RecipeImporter {
    /// Shorter pasted text cannot hold a recipe.
    static let minimumTextLength = 20
    /// Page text shorter than this has nothing for the AI to work with (login walls, empty shells).
    static let minimumPageTextLength = 80

    let ai: AIClient
    var fetcher = RecipePageFetcher()

    private static let logger = Logger(subsystem: "com.neyesem.app", category: "RecipeImport")

    /// `stage` reports progress for the loading message.
    func run(_ input: RecipeImportInput, stage: (RecipeImportStage) -> Void) async throws(RecipeImportFailure) -> ImportedRecipe {
        switch input {
        case let .text(text):
            guard text.count >= Self.minimumTextLength else { throw .textTooShort }
            stage(.writingRecipe)
            if let note = ImportedRecipeData.fromNote(text) {
                return ImportedRecipe(recipe: note.makeRecipe(id: RecipeLibrarySnapshot.makeCustomRecipeId()),
                                      method: .localNote, sourceHost: nil)
            }
            let recipe = try await aiRecipe(text: text, sourceURL: nil)
            return ImportedRecipe(recipe: recipe, method: .ai, sourceHost: nil)
        case let .url(url):
            return try await importPage(url, stage: stage)
        }
    }

    private func importPage(_ url: URL, stage: (RecipeImportStage) -> Void) async throws(RecipeImportFailure) -> ImportedRecipe {
        stage(.readingPage)
        let html: String
        do {
            html = try await fetcher.fetchHTML(from: url)
        } catch {
            Self.logger.error("Recipe page fetch failed: \(String(describing: error), privacy: .private)")
            throw .fetchFailed
        }
        let host = Self.displayHost(url)
        let parsed = await Task.detached(priority: .userInitiated) { () -> (ImportedRecipeData?, String) in
            let data = RecipeJSONLDParser.parse(html: html)
            if let data, data.isUsable { return (data, "") }
            return (nil, HTMLText.pageText(fromHTML: html, maxLength: RecipeImportInput.maxTextLength))
        }.value
        if let data = parsed.0 {
            let recipe = data.makeRecipe(id: RecipeLibrarySnapshot.makeCustomRecipeId())
            return ImportedRecipe(recipe: recipe, method: .structuredData, sourceHost: host)
        }
        guard parsed.1.count >= Self.minimumPageTextLength else { throw .noRecipeOnPage }
        stage(.writingRecipe)
        let recipe = try await aiRecipe(text: parsed.1, sourceURL: url)
        return ImportedRecipe(recipe: recipe, method: .ai, sourceHost: host)
    }

    private func aiRecipe(text: String, sourceURL: URL?) async throws(RecipeImportFailure) -> Recipe {
        guard ai.hasPremium else { throw .noRecipeOnPage }
        do {
            return try await ai.importRecipe(fromText: text, sourceURL: sourceURL)
        } catch let error as AIServiceError {
            throw .ai(error)
        } catch {
            throw .ai(.unavailable)
        }
    }

    /// "www.example.com" → "example.com".
    static func displayHost(_ url: URL) -> String? {
        guard let host = url.host?.lowercased() else { return nil }
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }
}

enum RecipeImportStage: Equatable {
    case readingPage
    case writingRecipe

    var message: String {
        switch self {
        case .readingPage: return String(appLocalized: "Sayfayı okuyorum…")
        case .writingRecipe: return String(appLocalized: "Tarifini düzenliyorum…")
        }
    }
}
