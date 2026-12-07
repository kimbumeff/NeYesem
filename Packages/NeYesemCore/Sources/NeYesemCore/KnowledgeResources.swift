import Foundation

/// Failure while loading bundled or remote kitchen-knowledge content (technique guides,
/// ingredient notes, curated collections).
public enum KnowledgeContentError: Error, Equatable, Sendable {
    case resourceMissing(String)
    case decodingFailed(String)
}

/// Shared JSON loading for the kitchen-knowledge resources in `Resources/`.
enum KnowledgeResources {
    static func load<T: Decodable>(_ type: T.Type, resource name: String) throws(KnowledgeContentError) -> T {
        guard let url = Bundle.module.url(forResource: name, withExtension: "json") else {
            throw .resourceMissing(name)
        }
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw .decodingFailed(String(describing: error))
        }
        return try decode(type, from: data)
    }

    static func decode<T: Decodable>(_ type: T.Type, from data: Data) throws(KnowledgeContentError) -> T {
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            throw .decodingFailed(String(describing: error))
        }
    }
}
