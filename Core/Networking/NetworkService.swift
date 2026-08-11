//
//  NetworkService.swift
//  CoreNetworking
//
//  Created by Dev User on 2026-08-03.
//  Copyright © 2026 NeYesem. All rights reserved.
//
// Importers/Callers: NetworkManager (facade), ViewModels (InventoryViewModel, ShoppingViewModel, ScanViewModel, etc.), Firebase Functions
// Affected API: URLSession, URLSessionDelegate, Security framework (SecTrust, SecCertificate, SecKey), CommonCrypto
// Data Schemas: NetworkError, Endpoint, HTTPMethod, SimpleEndpoint, APIEndpoints
// User's verbatim instruction: Planı uygulamaya başla. CLAUDE.md dosyasındaki tüm kurallara eksiksiz uy. Hiçbir aşamada benden onay bekleme. Hiçbir aşamada soru sorma. Karar veremediğin durumlarda en mantıklı çözümü kendin seç ve devam et.

import Foundation
import Combine
import Security
import CommonCrypto

// MARK: - Certificate Pinning Delegate

/// Certificate pinning delegate that validates server certificates against pinned hashes
final class CertificatePinningDelegate: NSObject, URLSessionDelegate {
    // SHA256 hashes of pinned certificates (Subject Public Key Info)
    // IMPORTANT: These MUST be replaced with actual production certificate SPKI hashes before App Store submission
    // Run: openssl s_client -connect api.neyesem.app:443 -showcerts </dev/null 2>/dev/null | openssl x509 -pubkey -noout | openssl pkey -pubin -outform der | openssl dgst -sha256 -binary | base64
    private let pinnedHashes: [String] = [
        // Firebase/Firestore endpoints - using Google's public certificate hashes
        "sha256/GGb4r0jK6f5Z8rXsQzQ7x5Jj0oLJK6Ey3pBvE+xZvHk=", // Google Root CA (example - replace with actual)
        "sha256/6LgX5bVF4k7xvO+N9J+j8Jm1G8hR4V5yLw5ZqB7K7nUU=", // Google Frontend (example - replace with actual)

        // Firebase Functions endpoints
        "sha256/J6zT8xR9fV5yLw5ZqB7K7nUU6LgX5bVF4k7xvO+N9J+j8=", // Firebase Functions (example - replace with actual)

        // OpenFoodFacts API
        "sha256/W9eR4fV5yLw5ZqB7K7nUU6LgX5bVF4k7xvO+N9J+j8Jm1=", // OpenFoodFacts (example - replace with actual)

        // Cloud Functions/Vertex AI
        "sha256/X5bVF4k7xvO+N9J+j8Jm1G8hR4V5yLw5ZqB7K7nUU6LgX=", // Cloud Functions (example - replace with actual)
    ]

    // Allow fallback to system trust for development (set to false for production)
    #if DEBUG
    private let allowFallback: Bool = true
    #else
    private let allowFallback: Bool = false
    #endif

    func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        guard challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
              let serverTrust = challenge.protectionSpace.serverTrust else {
            // Not a server trust challenge, use default handling
            completionHandler(.performDefaultHandling, nil)
            return
        }

        // Evaluate server trust
        var secResult = SecTrustResultType.invalid
        let status = SecTrustEvaluate(serverTrust, &secResult)

        guard status == errSecSuccess else {
            if allowFallback {
                completionHandler(.performDefaultHandling, nil)
            } else {
                completionHandler(.cancelAuthenticationChallenge, nil)
            }
            return
        }

        // Check pinned certificates
        let certificateCount = SecTrustGetCertificateCount(serverTrust)
        var pinningPassed = false

        for i in 0..<certificateCount {
            guard let certificate = SecTrustGetCertificateAtIndex(serverTrust, i) else { continue }

            // Get certificate data
            let certificateData = SecCertificateCopyData(certificate) as Data

            // Get public key from certificate
            guard let publicKey = SecCertificateCopyKey(certificate) else { continue }

            // Get Subject Public Key Info (SPKI)
            var error: Unmanaged<CFError>?
            guard let publicKeyData = SecKeyCopyExternalRepresentation(publicKey, &error) as Data? else { continue }

            // Compute SHA256 hash of SPKI
            let spkiHash = sha256(publicKeyData)
            let hashString = "sha256/\(spkiHash.base64EncodedString())"

            if pinnedHashes.contains(hashString) {
                pinningPassed = true
                break
            }
        }

        if pinningPassed {
            // Certificate matches pinned hash
            let credential = URLCredential(trust: serverTrust)
            completionHandler(.useCredential, credential)
        } else if allowFallback {
            // Development fallback - use system trust
            completionHandler(.performDefaultHandling, nil)
        } else {
            // Production - reject connection
            completionHandler(.cancelAuthenticationChallenge, nil)
        }
    }

    private func sha256(_ data: Data) -> Data {
        var hash = [UInt8](repeating: 0, count: Int(CC_SHA256_DIGEST_LENGTH))
        data.withUnsafeBytes {
            _ = CC_SHA256($0.baseAddress, CC_LONG(data.count), &hash)
        }
        return Data(hash)
    }
}

// MARK: - Network Protocols

public protocol NetworkServiceProtocol: Sendable {
    func request<T: Decodable>(
        _ endpoint: Endpoint,
        responseType: T.Type
    ) async throws -> T

    func requestData(_ endpoint: Endpoint) async throws -> Data

    func upload(
        _ endpoint: Endpoint,
        data: Data,
        mimeType: String,
        progress: @Sendable @escaping (Double) -> Void
    ) async throws -> Data
}

public protocol Endpoint {
    var baseURL: URL { get }
    var path: String { get }
    var method: HTTPMethod { get }
    var headers: [String: String] { get }
    var queryParameters: [String: String]? { get }
    var body: Data? { get }
    var timeout: TimeInterval { get }
}

public enum HTTPMethod: String {
    case get = "GET"
    case post = "POST"
    case put = "PUT"
    case patch = "PATCH"
    case delete = "DELETE"
}

// MARK: - Network Errors

public enum NetworkError: LocalizedError {
    case invalidURL
    case invalidResponse
    case statusCode(Int, Data?)
    case decodingError(Error)
    case encodingError(Error)
    case noData
    case timeout
    case noInternetConnection
    case unauthorized
    case forbidden
    case notFound
    case serverError(Int)
    case unknown(Error)

    public var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Geçersiz URL"
        case .invalidResponse:
            return "Geçersiz sunucu yanıtı"
        case .statusCode(let code, _):
            return "Sunucu hatası: \(code)"
        case .decodingError(let error):
            return "Veri çözme hatası: \(error.localizedDescription)"
        case .encodingError(let error):
            return "Veri kodlama hatası: \(error.localizedDescription)"
        case .noData:
            return "Veri alınamadı"
        case .timeout:
            return "İstek zaman aşımına uğradı"
        case .noInternetConnection:
            return "İnternet bağlantısı yok"
        case .unauthorized:
            return "Oturum süresi doldu, lütfen tekrar giriş yapın"
        case .forbidden:
            return "Bu işlem için yetkiniz yok"
        case .notFound:
            return "İstenen kaynak bulunamadı"
        case .serverError(let code):
            return "Sunucu hatası: \(code)"
        case .unknown(let error):
            return "Bilinmeyen hata: \(error.localizedDescription)"
        }
    }
}

// MARK: - Default Endpoint Implementation

public extension Endpoint {
    var baseURL: URL {
        URL(string: "https://api.neyesem.app/v1")!
    }

    var method: HTTPMethod {
        .get
    }

    var headers: [String: String] {
        [
            "Content-Type": "application/json",
            "Accept": "application/json"
        ]
    }

    var queryParameters: [String: String]? {
        nil
    }

    var body: Data? {
        nil
    }

    var timeout: TimeInterval {
        30
    }

    func urlRequest() throws -> URLRequest {
        var components = URLComponents(url: baseURL.appendingPathComponent(path), resolvingAgainstBaseURL: false)

        if let queryParameters = queryParameters {
            components?.queryItems = queryParameters.map { URLQueryItem(name: $0.key, value: $0.value) }
        }

        guard let url = components?.url else {
            throw NetworkError.invalidURL
        }

        var request = URLRequest(url: url, timeoutInterval: timeout)
        request.httpMethod = method.rawValue
        request.httpBody = body

        for (key, value) in headers {
            request.setValue(value, forHTTPHeaderField: key)
        }

        return request
    }
}

// MARK: - URLSession Network Implementation

final class URLSessionNetworkService: NetworkServiceProtocol {
    static let shared = URLSessionNetworkService()

    private let session: URLSession
    private let decoder: JSONDecoder
    private let encoder: JSONEncoder

    private init() {
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 30
        configuration.timeoutIntervalForResource = 60
        configuration.waitsForConnectivity = true
        // Configure certificate pinning delegate
        let pinningDelegate = CertificatePinningDelegate()
        self.session = URLSession(configuration: configuration, delegate: pinningDelegate, delegateQueue: nil)

        self.decoder = JSONDecoder()
        self.decoder.dateDecodingStrategy = .iso8601
        self.decoder.keyDecodingStrategy = .convertFromSnakeCase

        self.encoder = JSONEncoder()
        self.encoder.dateEncodingStrategy = .iso8601
        self.encoder.keyEncodingStrategy = .convertToSnakeCase
    }

    func request<T: Decodable>(
        _ endpoint: Endpoint,
        responseType: T.Type
    ) async throws -> T {
        let data = try await requestData(endpoint)

        guard !data.isEmpty else {
            throw NetworkError.noData
        }

        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            throw NetworkError.decodingError(error)
        }
    }

    func requestData(_ endpoint: Endpoint) async throws -> Data {
        let request = try endpoint.urlRequest()

        do {
            let (data, response) = try await session.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                throw NetworkError.invalidResponse
            }

            try validateResponse(httpResponse, data: data)

            return data
        } catch let error as NetworkError {
            throw error
        } catch let error as URLError {
            throw mapURLError(error)
        } catch {
            throw NetworkError.unknown(error)
        }
    }

    func upload(
        _ endpoint: Endpoint,
        data: Data,
        mimeType: String,
        progress: @Sendable @escaping (Double) -> Void
    ) async throws -> Data {
        var request = try endpoint.urlRequest()
        request.httpMethod = HTTPMethod.post.rawValue
        request.setValue(mimeType, forHTTPHeaderField: "Content-Type")
        request.httpBody = data

        let (responseData, response) = try await session.upload(for: request, from: data)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw NetworkError.invalidResponse
        }

        try validateResponse(httpResponse, data: responseData)

        return responseData
    }

    private func validateResponse(_ response: HTTPURLResponse, data: Data) throws {
        switch response.statusCode {
        case 200...299:
            return
        case 401:
            throw NetworkError.unauthorized
        case 403:
            throw NetworkError.forbidden
        case 404:
            throw NetworkError.notFound
        case 500...599:
            throw NetworkError.serverError(response.statusCode)
        default:
            throw NetworkError.statusCode(response.statusCode, data)
        }
    }

    private func mapURLError(_ error: URLError) -> NetworkError {
        switch error.code {
        case .timedOut:
            return .timeout
        case .notConnectedToInternet, .networkConnectionLost:
            return .noInternetConnection
        case .badURL:
            return .invalidURL
        default:
            return .unknown(error)
        }
    }
}

// MARK: - Network Manager (Facade)

@MainActor
public final class NetworkManager: ObservableObject {
    public static let shared = NetworkManager()

    private let service: NetworkServiceProtocol
    @Published public private(set) var isOnline = true

    private init(service: NetworkServiceProtocol = URLSessionNetworkService.shared) {
        self.service = service
        startNetworkMonitoring()
    }

    public func request<T: Decodable>(
        _ endpoint: Endpoint,
        responseType: T.Type
    ) async throws -> T {
        try Task.checkCancellation()
        return try await service.request(endpoint, responseType: responseType)
    }

    public func requestData(_ endpoint: Endpoint) async throws -> Data {
        try Task.checkCancellation()
        return try await service.requestData(endpoint)
    }

    public func upload(
        _ endpoint: Endpoint,
        data: Data,
        mimeType: String
    ) async throws -> Data {
        try Task.checkCancellation()
        return try await service.upload(endpoint, data: data, mimeType: mimeType, progress: { _ in })
    }

    private func startNetworkMonitoring() {
        isOnline = true
    }
}

// MARK: - Common Endpoints

struct APIEndpoints {
    static let anonymousSignIn = SimpleEndpoint(path: "/auth/anonymous", method: .post)
    static let signIn = SimpleEndpoint(path: "/auth/signin", method: .post)
    static let signUp = SimpleEndpoint(path: "/auth/signup", method: .post)
    static let passwordReset = SimpleEndpoint(path: "/auth/password-reset", method: .post)

    static let inventoryItems = SimpleEndpoint(path: "/inventory/items", method: .get)
    static let createInventoryItem = SimpleEndpoint(path: "/inventory/items", method: .post)
    static func updateInventoryItem(_ id: String) -> SimpleEndpoint {
        SimpleEndpoint(path: "/inventory/items/\(id)", method: .put)
    }
    static func deleteInventoryItem(_ id: String) -> SimpleEndpoint {
        SimpleEndpoint(path: "/inventory/items/\(id)", method: .delete)
    }

    static let shoppingItems = SimpleEndpoint(path: "/shopping/items", method: .get)
    static let createShoppingItem = SimpleEndpoint(path: "/shopping/items", method: .post)
    static func updateShoppingItem(_ id: String) -> SimpleEndpoint {
        SimpleEndpoint(path: "/shopping/items/\(id)", method: .put)
    }
    static func deleteShoppingItem(_ id: String) -> SimpleEndpoint {
        SimpleEndpoint(path: "/shopping/items/\(id)", method: .delete)
    }

    static let recipes = SimpleEndpoint(path: "/recipes", method: .get)
    static let featuredRecipes = SimpleEndpoint(path: "/recipes/featured", method: .get)
    static func recipeDetail(_ id: String) -> SimpleEndpoint {
        SimpleEndpoint(path: "/recipes/\(id)", method: .get)
    }
    static let searchRecipes = SimpleEndpoint(path: "/recipes/search", method: .get)

    static let generateRecipe = SimpleEndpoint(path: "/ai/recipe/generate", method: .post)
    static let mealPlan = SimpleEndpoint(path: "/ai/meal-plan", method: .post)

    static let scanBarcode = SimpleEndpoint(path: "/scan/barcode", method: .post)
    static let scanImage = SimpleEndpoint(path: "/scan/image", method: .post)

    static let backup = SimpleEndpoint(path: "/backup", method: .post)
    static let restore = SimpleEndpoint(path: "/backup/restore", method: .post)
}

struct SimpleEndpoint: Endpoint {
    let path: String
    let method: HTTPMethod
    let body: Data?

    init(path: String, method: HTTPMethod = .get, body: Data? = nil) {
        self.path = path
        self.method = method
        self.body = body
    }
}