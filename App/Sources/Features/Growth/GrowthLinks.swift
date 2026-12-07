import Foundation

/// Public web links used by sharing and invites. The site lives in `site/` (GitHub Pages).
enum GrowthLinks {
    static let siteBase = "https://kimbumeff.github.io/NeYesem/"
    /// Short form printed on share cards.
    static let displayHost = "kimbumeff.github.io/NeYesem"

    // A literal, known-valid URL: force unwrapping cannot fail.
    static let landing = URL(string: siteBase)!

    /// `https://kimbumeff.github.io/NeYesem/tarif/?id=<recipe id>` (id percent-encoded).
    static func recipe(id: String) -> URL {
        var components = URLComponents(string: siteBase + "tarif/")
        components?.queryItems = [URLQueryItem(name: "id", value: id)]
        return components?.url ?? landing
    }
}
