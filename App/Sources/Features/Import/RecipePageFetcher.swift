import Foundation
import os

/// Downloads a recipe page's HTML: https only, short timeouts, no cookies, at most ~2 MB
/// (longer pages are cut; the structured data lives near the top).
struct RecipePageFetcher: Sendable {
    enum FetchError: Error, Equatable {
        case insecureURL
        case badStatus(Int)
        case notHTML
        case unreadable
    }

    static let maxBytes = 2 * 1024 * 1024
    static let requestTimeout: TimeInterval = 15
    static let resourceTimeout: TimeInterval = 25
    /// Many recipe sites serve a stripped page (or none) to unknown clients.
    static let userAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 "
        + "(KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"

    private static let logger = Logger(subsystem: "com.neyesem.app", category: "RecipeImport")

    private static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = requestTimeout
        configuration.timeoutIntervalForResource = resourceTimeout
        configuration.httpShouldSetCookies = false
        configuration.httpCookieAcceptPolicy = .never
        configuration.waitsForConnectivity = false
        return URLSession(configuration: configuration)
    }()

    func fetchHTML(from url: URL) async throws -> String {
        guard url.scheme?.lowercased() == "https", let host = url.host, !host.isEmpty else {
            throw FetchError.insecureURL
        }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: Self.requestTimeout)
        request.setValue("text/html,application/xhtml+xml;q=0.9,*/*;q=0.5", forHTTPHeaderField: "Accept")
        request.setValue("tr-TR,tr;q=0.9,en;q=0.6", forHTTPHeaderField: "Accept-Language")
        request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")

        let (bytes, response) = try await Self.session.bytes(for: request)
        guard let http = response as? HTTPURLResponse else { throw FetchError.unreadable }
        guard (200..<300).contains(http.statusCode) else {
            Self.logger.error("Recipe page HTTP \(http.statusCode, privacy: .public)")
            throw FetchError.badStatus(http.statusCode)
        }
        // Redirects must stay on https.
        if let finalURL = http.url, finalURL.scheme?.lowercased() != "https" { throw FetchError.insecureURL }
        let mime = http.mimeType?.lowercased() ?? "text/html"
        guard mime.contains("html") || mime.contains("xml") || mime.hasPrefix("text/") else { throw FetchError.notHTML }

        var data = Data()
        let expected = http.expectedContentLength > 0 ? Int(http.expectedContentLength) : 256 * 1024
        data.reserveCapacity(min(expected, Self.maxBytes))
        for try await byte in bytes {
            data.append(byte)
            if data.count >= Self.maxBytes { break }
        }
        guard !data.isEmpty else { throw FetchError.unreadable }
        return Self.decode(data, declaredEncoding: http.textEncodingName)
    }

    /// UTF-8 unless the server or the page says Turkish Windows/ISO encodings. A page cut in
    /// the middle of a UTF-8 character still decodes (the broken byte is replaced).
    static func decode(_ data: Data, declaredEncoding: String?) -> String {
        let head = String(decoding: data.prefix(4096), as: UTF8.self).lowercased()
        let declared = (declaredEncoding ?? "").lowercased()
        let isTurkishLegacy = ["windows-1254", "iso-8859-9", "cp1254", "latin5"].contains { name in
            declared.contains(name) || head.contains("charset=\(name)") || head.contains("charset=\"\(name)")
        }
        if isTurkishLegacy, let text = String(data: data, encoding: .windowsCP1254) {
            return text
        }
        return String(decoding: data, as: UTF8.self)
    }
}
