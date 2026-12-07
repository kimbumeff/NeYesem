import Foundation

/// Small, dependency-free HTML helpers for recipe import: entity decoding, tag stripping and
/// readable page text for the AI fallback. Not a full HTML parser; tolerant by design.
public enum HTMLText {
    static let namedEntities: [String: String] = [
        "amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": " ",
        "rsquo": "’", "lsquo": "‘", "rdquo": "”", "ldquo": "“", "ndash": "–", "mdash": "—",
        "hellip": "…", "frac12": "½", "frac14": "¼", "frac34": "¾", "deg": "°", "times": "×",
        "ccedil": "ç", "Ccedil": "Ç", "ouml": "ö", "Ouml": "Ö", "uuml": "ü", "Uuml": "Ü",
        "acirc": "â", "icirc": "î", "ucirc": "û", "eacute": "é", "middot": "·", "bull": "•"
    ]

    /// "&amp;" → "&", "&#287;" → "ğ", "&#x131;" → "ı". Unknown entities stay as written.
    public static func decodeEntities(_ text: String) -> String {
        guard text.contains("&") else { return text }
        var output = ""
        var index = text.startIndex
        while index < text.endIndex {
            let character = text[index]
            guard character == "&",
                  let semicolon = text[index...].prefix(12).firstIndex(of: ";"),
                  let decoded = decodeEntity(String(text[text.index(after: index)..<semicolon])) else {
                output.append(character)
                index = text.index(after: index)
                continue
            }
            output.append(decoded)
            index = text.index(after: semicolon)
        }
        return output
    }

    static func decodeEntity(_ body: String) -> String? {
        if body.hasPrefix("#x") || body.hasPrefix("#X") {
            return UInt32(body.dropFirst(2), radix: 16).flatMap { Unicode.Scalar($0) }.map { String(Character($0)) }
        }
        if body.hasPrefix("#") {
            return UInt32(body.dropFirst()).flatMap { Unicode.Scalar($0) }.map { String(Character($0)) }
        }
        return namedEntities[body]
    }

    /// Removes tags; `<br>`, `</p>`, `</li>`, `</div>` and headings become line breaks.
    public static func stripTags(_ html: String) -> String {
        var output = ""
        var tag = ""
        var inTag = false
        for character in html {
            if inTag {
                if character == ">" {
                    inTag = false
                    if breaksLine(tag) { output.append("\n") }
                    tag = ""
                } else if tag.count < 12 {
                    tag.append(character)
                }
            } else if character == "<" {
                inTag = true
            } else {
                output.append(character)
            }
        }
        return output
    }

    static func breaksLine(_ tag: String) -> Bool {
        let name = tag.lowercased()
            .trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
            .split(whereSeparator: { $0 == " " || $0 == "/" }).first.map(String.init) ?? ""
        return ["br", "p", "li", "div", "h1", "h2", "h3", "h4", "h5", "h6", "tr", "ul", "ol", "section"].contains(name)
    }

    /// Plain text from an HTML fragment: tags removed, entities decoded, each line trimmed,
    /// runs of spaces collapsed, empty lines dropped.
    public static func plainText(_ html: String) -> String {
        decodeEntities(stripTags(html))
            .split(whereSeparator: \.isNewline)
            .map { line in line.split(whereSeparator: \.isWhitespace).joined(separator: " ") }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }

    /// Same as `plainText`, but on one line (for titles and descriptions).
    public static func inlineText(_ html: String) -> String {
        plainText(html).split(whereSeparator: \.isNewline).joined(separator: " ")
    }

    /// Readable text of a page for the AI fallback: title and meta descriptions first (Instagram
    /// and YouTube put the caption there), then the body without scripts and styles.
    public static func pageText(fromHTML html: String, maxLength: Int) -> String {
        var parts: [String] = []
        if let title = elementContent("title", in: html) {
            parts.append(inlineText(title))
        }
        for key in ["og:title", "og:description", "description", "twitter:description"] {
            if let content = metaContent(key, in: html) {
                let text = inlineText(content)
                if !text.isEmpty, !parts.contains(text) { parts.append(text) }
            }
        }
        var body = html
        for element in ["script", "style", "noscript", "svg", "title"] {
            body = removingElements(element, from: body)
        }
        parts.append(plainText(body))
        let joined = parts.filter { !$0.isEmpty }.joined(separator: "\n")
        return String(joined.prefix(max(0, maxLength)))
    }

    // MARK: Elements

    /// Text between the first `<name …>` and `</name>`, case-insensitive.
    static func elementContent(_ name: String, in html: String) -> String? {
        guard let open = html.range(of: "<\(name)", options: .caseInsensitive),
              let tagEnd = html.range(of: ">", range: open.upperBound..<html.endIndex),
              let close = html.range(of: "</\(name)", options: .caseInsensitive, range: tagEnd.upperBound..<html.endIndex)
        else { return nil }
        return String(html[tagEnd.upperBound..<close.lowerBound])
    }

    /// Contents of every `<name …>…</name>` element in order, with the opening tag's attributes.
    static func elements(_ name: String, in html: String) -> [(attributes: String, content: String)] {
        var found: [(attributes: String, content: String)] = []
        var searchStart = html.startIndex
        while let open = html.range(of: "<\(name)", options: .caseInsensitive, range: searchStart..<html.endIndex) {
            guard let tagEnd = html.range(of: ">", range: open.upperBound..<html.endIndex),
                  let close = html.range(of: "</\(name)", options: .caseInsensitive, range: tagEnd.upperBound..<html.endIndex)
            else { break }
            found.append((String(html[open.upperBound..<tagEnd.lowerBound]), String(html[tagEnd.upperBound..<close.lowerBound])))
            searchStart = close.upperBound
        }
        return found
    }

    static func removingElements(_ name: String, from html: String) -> String {
        var output = ""
        var searchStart = html.startIndex
        while let open = html.range(of: "<\(name)", options: .caseInsensitive, range: searchStart..<html.endIndex) {
            output += html[searchStart..<open.lowerBound]
            guard let close = html.range(of: "</\(name)", options: .caseInsensitive, range: open.upperBound..<html.endIndex),
                  let closeEnd = html.range(of: ">", range: close.upperBound..<html.endIndex) else {
                return output
            }
            searchStart = closeEnd.upperBound
        }
        output += html[searchStart...]
        return output
    }

    /// `content` of `<meta property="key">` or `<meta name="key">`.
    static func metaContent(_ key: String, in html: String) -> String? {
        var searchStart = html.startIndex
        while let open = html.range(of: "<meta", options: .caseInsensitive, range: searchStart..<html.endIndex) {
            guard let tagEnd = html.range(of: ">", range: open.upperBound..<html.endIndex) else { return nil }
            let tag = String(html[open.upperBound..<tagEnd.lowerBound])
            let identifier = attribute("property", in: tag) ?? attribute("name", in: tag)
            if identifier?.lowercased() == key.lowercased(), let content = attribute("content", in: tag) {
                return content
            }
            searchStart = tagEnd.upperBound
        }
        return nil
    }

    /// Value of `name="…"` / `name='…'` inside a tag's attribute text.
    static func attribute(_ name: String, in tag: String) -> String? {
        var searchStart = tag.startIndex
        while let match = tag.range(of: name, options: .caseInsensitive, range: searchStart..<tag.endIndex) {
            searchStart = match.upperBound
            // Must be a whole attribute name ("name", not "itemname").
            if match.lowerBound > tag.startIndex {
                let before = tag[tag.index(before: match.lowerBound)]
                guard before.isWhitespace || before == "\"" || before == "'" else { continue }
            }
            var cursor = match.upperBound
            while cursor < tag.endIndex, tag[cursor].isWhitespace { cursor = tag.index(after: cursor) }
            guard cursor < tag.endIndex, tag[cursor] == "=" else { continue }
            cursor = tag.index(after: cursor)
            while cursor < tag.endIndex, tag[cursor].isWhitespace { cursor = tag.index(after: cursor) }
            guard cursor < tag.endIndex else { return nil }
            let quote = tag[cursor]
            if quote == "\"" || quote == "'" {
                let valueStart = tag.index(after: cursor)
                guard let valueEnd = tag[valueStart...].firstIndex(of: quote) else { return nil }
                return String(tag[valueStart..<valueEnd])
            }
            let valueEnd = tag[cursor...].firstIndex(where: \.isWhitespace) ?? tag.endIndex
            return String(tag[cursor..<valueEnd])
        }
        return nil
    }
}
