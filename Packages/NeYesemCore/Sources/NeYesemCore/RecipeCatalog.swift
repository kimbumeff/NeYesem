import Foundation

public enum RecipeCatalogError: Error, Equatable {
    case resourceMissing
    case decodingFailed(String)
}

/// Loads the bundled, original recipe catalog.
public enum RecipeCatalog {
    public static func loadBundled() throws(RecipeCatalogError) -> [Recipe] {
        guard let url = Bundle.module.url(forResource: "recipes", withExtension: "json") else {
            throw .resourceMissing
        }
        do {
            let data = try Data(contentsOf: url)
            return try decode(data)
        } catch let error as RecipeCatalogError {
            throw error
        } catch {
            throw .decodingFailed(String(describing: error))
        }
    }

    public static func decode(_ data: Data) throws(RecipeCatalogError) -> [Recipe] {
        do {
            return try JSONDecoder().decode([Recipe].self, from: data)
        } catch {
            throw .decodingFailed(String(describing: error))
        }
    }
}
