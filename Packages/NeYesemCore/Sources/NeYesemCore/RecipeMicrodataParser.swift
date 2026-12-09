import Foundation

/// Fallback for recipe pages without JSON-LD (roadmap #77): schema.org Recipe **microdata**
/// (`itemtype=".../Recipe"` with `itemprop="recipeIngredient"`, `recipeInstructions`, …), as older
/// blog themes and some Turkish recipe sites emit it. Deterministic, no network.
public enum RecipeMicrodataParser {
    struct Property {
        let name: String
        let value: String
    }

    /// The recipe described by the page's microdata, or nil without a title and ingredients.
    public static func parse(html: String) -> ImportedRecipeData? {
        guard html.range(of: "schema.org/Recipe", options: .caseInsensitive) != nil else { return nil }
        let props = properties(in: html)
        func first(_ names: String...) -> String? {
            props.first { names.contains($0.name) && !$0.value.isEmpty }?.value
        }
        func all(_ names: String...) -> [String] {
            props.filter { names.contains($0.name) }.map(\.value).filter { !$0.isEmpty }
        }
        func oneLine(_ text: String) -> String { text.split(whereSeparator: \.isNewline).joined(separator: " ") }
        let title = oneLine(first("name") ?? "")
        let ingredients = all("recipeIngredient", "ingredients").map(oneLine)
        guard !title.isEmpty, !ingredients.isEmpty else { return nil }

        let steps = all("recipeInstructions").flatMap { block in
            block.split(whereSeparator: \.isNewline)
                .map { RecipeJSONLDParser.strippingStepNumber(String($0).trimmingCharacters(in: .whitespaces)) }
                .filter { !$0.isEmpty }
        }
        let minutes: Int? = first("totalTime").flatMap(ISODurationParser.minutes(from:)).flatMap { $0 > 0 ? $0 : nil }
            ?? {
                let sum = all("prepTime", "cookTime").compactMap(ISODurationParser.minutes(from:)).reduce(0, +)
                return sum > 0 ? sum : nil
            }()
        return ImportedRecipeData(
            title: title,
            summary: oneLine(first("description") ?? ""),
            servings: first("recipeYield").flatMap { RecipeJSONLDParser.servings($0) },
            totalMinutes: minutes,
            ingredientLines: ingredients,
            steps: steps,
            categoryHints: all("recipeCategory") + all("keywords").flatMap { $0.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) } }
        )
    }

    // MARK: Properties

    /// Every `itemprop` on the page with its value: `content`/`datetime` attribute for meta,
    /// link and time tags (or when present), otherwise the element's text.
    static func properties(in html: String) -> [Property] {
        guard let regex = try? NSRegularExpression(
            pattern: #"<([a-zA-Z][a-zA-Z0-9]*)\b([^>]*\bitemprop\s*=\s*["']([^"']+)["'][^>]*)>"#,
            options: [.caseInsensitive]
        ) else { return [] }
        let source = html as NSString
        var result: [Property] = []
        for match in regex.matches(in: html, range: NSRange(location: 0, length: source.length)) {
            let tag = source.substring(with: match.range(at: 1)).lowercased()
            let attributes = source.substring(with: match.range(at: 2))
            let names = source.substring(with: match.range(at: 3)).split(separator: " ").map(String.init)
            let value: String
            if let content = HTMLText.attribute("content", in: attributes) ?? HTMLText.attribute("datetime", in: attributes) {
                value = HTMLText.decodeEntities(content).trimmingCharacters(in: .whitespacesAndNewlines)
            } else if ["meta", "link", "img"].contains(tag) {
                continue
            } else {
                let afterOpen = match.range.location + match.range.length
                let rest = source.substring(from: afterOpen) as NSString
                let close = rest.range(of: "</\(tag)", options: .caseInsensitive)
                let inner = close.location == NSNotFound ? "" : rest.substring(to: close.location)
                value = HTMLText.plainText(inner).trimmingCharacters(in: .whitespacesAndNewlines)
            }
            for name in names {
                result.append(Property(name: name, value: value))
            }
        }
        return result
    }
}
