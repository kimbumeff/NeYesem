// Importers/Callers: Features/Scan/ScanViewModel.swift (will call OpenFoodFactsService)
// Affected API: OpenFoodFacts API (https://world.openfoodfacts.org/api/)
// Data Schemas: OpenFoodFactsProduct, OpenFoodFactsResponse, OpenFoodFactsError
// User's verbatim instruction: selamlar fıstığım CLAUDE.md dosyasını oku. NEXT_SESSION.md dosyasını oku. Kaldığın yerden devam et. Önce PROJECT_STATUS.md ve TODO.md ile mevcut kodu karşılaştır. Eksik veya yarım kalan işleri tespit et. Planı güncelle. Sonra hiçbir soru sormadan çalışmaya devam et.

import Foundation
import Combine

// MARK: - OpenFoodFacts Models

struct OpenFoodFactsProduct: Codable, Identifiable {
    let id = UUID()
    let code: String
    let productName: String?
    let productNameTr: String?
    let brands: String?
    let brandsTags: [String]?
    let categories: String?
    let categoriesTags: [String]?
    let categoriesHierarchy: [String]?
    let quantity: String?
    let packaging: String?
    let packagingTags: [String]?
    let packagingText: String?
    let imageUrl: String?
    let imageSmallUrl: String?
    let imageThumbUrl: String?
    let ingredientsText: String?
    let ingredientsTextTr: String?
    let allergens: String?
    let allergensTags: [String]?
    let allergensHierarchy: [String]?
    let traces: String?
    let tracesTags: [String]?
    let tracesHierarchy: [String]?
    let labels: String?
    let labelsTags: [String]?
    let labelsHierarchy: [String]?
    let stores: String?
    let countries: String?
    let countriesTags: [String]?
    let servers: String?
    let nutritionGrades: String?
    let nutritionGradesTags: [String]?
    let novaGroup: Int?
    let novaGroups: [Int]?
    let novaGroupsTags: [String]?
    let nutrientLevels: NutrientLevels?
    let nutriments: Nutriments?
    let additivesTags: [String]?
    let additivesN: Int?
    let states: String?
    let statesTags: [String]?
    let statesHierarchy: [String]?
    let genericName: String?
    let genericNameTr: String?
    let servingSize: String?
    let servingQuantity: Double?
    let mainCategory: String?
    let mainCategoryTr: String?
    let purchasePlaces: String?
    let storesTags: [String]?
    let labelTags: [String]?
    let brandsHierarchy: [String]?
    let categoriesProperties: CategoriesProperties?
    let checkParams: CheckParams?
    let createdAt: String?
    let updatedAt: String?
    let creator: String?
    let lastEditor: String?
    let lastModifiedBy: String?
    let rev: Int?
    let lang: String?
    let codeFormat: String?

    enum CodingKeys: String, CodingKey {
        case code
        case productName = "product_name"
        case productNameTr = "product_name_tr"
        case brands
        case brandsTags = "brands_tags"
        case categories
        case categoriesTags = "categories_tags"
        case categoriesHierarchy = "categories_hierarchy"
        case quantity
        case packaging
        case packagingTags = "packaging_tags"
        case packagingText = "packaging_text"
        case imageUrl = "image_url"
        case imageSmallUrl = "image_small_url"
        case imageThumbUrl = "image_thumb_url"
        case ingredientsText = "ingredients_text"
        case ingredientsTextTr = "ingredients_text_tr"
        case allergens
        case allergensTags = "allergens_tags"
        case allergensHierarchy = "allergens_hierarchy"
        case traces
        case tracesTags = "traces_tags"
        case tracesHierarchy = "traces_hierarchy"
        case labels
        case labelsTags = "labels_tags"
        case labelsHierarchy = "labels_hierarchy"
        case stores
        case countries
        case countriesTags = "countries_tags"
        case servers
        case nutritionGrades = "nutrition_grades"
        case nutritionGradesTags = "nutrition_grades_tags"
        case novaGroup = "nova_group"
        case novaGroups = "nova_groups"
        case novaGroupsTags = "nova_groups_tags"
        case nutrientLevels = "nutrient_levels"
        case nutriments
        case additivesTags = "additives_tags"
        case additivesN = "additives_n"
        case states
        case statesTags = "states_tags"
        case statesHierarchy = "states_hierarchy"
        case genericName = "generic_name"
        case genericNameTr = "generic_name_tr"
        case servingSize = "serving_size"
        case servingQuantity = "serving_quantity"
        case mainCategory = "main_category"
        case mainCategoryTr = "main_category_tr"
        case purchasePlaces = "purchase_places"
        case storesTags = "stores_tags"
        case labelTags = "label_tags"
        case brandsHierarchy = "brands_hierarchy"
        case categoriesProperties = "categories_properties"
        case checkParams = "check_params"
        case createdAt = "created_t"
        case updatedAt = "last_modified_t"
        case creator
        case lastEditor = "last_editor"
        case lastModifiedBy = "last_modified_by"
        case rev
        case lang
        case codeFormat = "code_format"
    }

    var displayName: String {
        return productNameTr ?? productName ?? genericNameTr ?? genericName ?? "Bilinmeyen Ürün"
    }

    var displayBrand: String {
        return brands ?? ""
    }

    var displayCategory: String {
        if let mainCategoryTr = mainCategoryTr, !mainCategoryTr.isEmpty {
            return mainCategoryTr
        }
        if let mainCategory = mainCategory, !mainCategory.isEmpty {
            return mainCategory
        }
        return categories?.split(separator: ",").last?.trimmingCharacters(in: .whitespaces) ?? ""
    }

    var imageURL: URL? {
        if let urlString = imageUrl, let url = URL(string: urlString) {
            return url
        }
        if let urlString = imageSmallUrl, let url = URL(string: urlString) {
            return url
        }
        if let urlString = imageThumbUrl, let url = URL(string: urlString) {
            return url
        }
        return nil
    }

    var allergensList: [String] {
        guard let allergensText = allergens, !allergensText.isEmpty else { return [] }
        return allergensText.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
    }

    var ingredientsList: [String] {
        guard let ingredientsText = ingredientsText ?? ingredientsTextTr, !ingredientsText.isEmpty else { return [] }
        return ingredientsText.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
    }

    var nutritionGrade: String {
        return nutritionGrades?.uppercased() ?? "?"
    }

    var novaScore: Int {
        return novaGroup ?? 0
    }

    var hasCompleteData: Bool {
        return productName != nil || productNameTr != nil
    }
}

struct NutrientLevels: Codable {
    let fat: String?
    let saturatedFat: String?
    let sugars: String?
    let salt: String?

    enum CodingKeys: String, CodingKey {
        case fat
        case saturatedFat = "saturated-fat"
        case sugars
        case salt
    }
}

struct Nutriments: Codable {
    let energy: Double?
    let energyKcal: Double?
    let energyKj: Double?
    let fat: Double?
    let saturatedFat: Double?
    let carbohydrates: Double?
    let sugars: Double?
    let fiber: Double?
    let proteins: Double?
    let salt: Double?
    let sodium: Double?
    let cholesterol: Double?
    let vitaminA: Double?
    let vitaminC: Double?
    let calcium: Double?
    let iron: Double?

    enum CodingKeys: String, CodingKey {
        case energy
        case energyKcal = "energy-kcal"
        case energyKj = "energy-kj"
        case fat
        case saturatedFat = "saturated-fat"
        case carbohydrates
        case sugars
        case fiber
        case proteins
        case salt
        case sodium
        case cholesterol
        case vitaminA = "vitamin-a"
        case vitaminC = "vitamin-c"
        case calcium
        case iron
    }
}

struct CategoriesProperties: Codable {
    let properties: [String: String]?
}

struct CheckParams: Codable {
    let params: [String: String]?
}

struct OpenFoodFactsResponse: Codable {
    let code: String
    let status: Int
    let statusVerbose: String
    let product: OpenFoodFactsProduct?

    enum CodingKeys: String, CodingKey {
        case code
        case status
        case statusVerbose = "status_verbose"
        case product
    }

    var isSuccess: Bool {
        return status == 1 && product != nil
    }
}

// MARK: - OpenFoodFacts Service Protocol

protocol OpenFoodFactsServiceProtocol: Sendable {
    func fetchProduct(byBarcode barcode: String) async throws -> OpenFoodFactsProduct
    func searchProducts(query: String, page: Int, pageSize: Int) async throws -> [OpenFoodFactsProduct]
}

// MARK: - OpenFoodFacts Service Implementation

final class OpenFoodFactsService: OpenFoodFactsServiceProtocol {
    static let shared = OpenFoodFactsService()

    private let baseURL = "https://world.openfoodfacts.org/api/v0"
    private let session: URLSession
    private let decoder: JSONDecoder

    // Rate limiting configuration
    private let maxRetries = 3
    private let baseRetryDelay: TimeInterval = 2.0 // seconds

    private init() {
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 15
        configuration.timeoutIntervalForResource = 30
        configuration.waitsForConnectivity = true
        configuration.requestCachePolicy = .returnCacheDataElseLoad
        self.session = URLSession(configuration: configuration)

        self.decoder = JSONDecoder()
        self.decoder.keyDecodingStrategy = .convertFromSnakeCase
    }

    func fetchProduct(byBarcode barcode: String) async throws -> OpenFoodFactsProduct {
        let cleanBarcode = barcode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanBarcode.isEmpty else {
            throw OpenFoodFactsError.invalidBarcode
        }

        let barcodeRegex = "^[0-9]{8,14}$"
        let predicate = NSPredicate(format: "SELF MATCHES %@", barcodeRegex)
        guard predicate.evaluate(with: cleanBarcode) else {
            throw OpenFoodFactsError.invalidBarcodeFormat
        }

        let urlString = "\(baseURL)/product/\(cleanBarcode).json"
        guard let url = URL(string: urlString) else {
            throw OpenFoodFactsError.invalidURL
        }

        var request = URLRequest(url: url)
        request.setValue("NeYesem/1.0 (iOS)", forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        return try await performRequestWithRetry(request: request, retryCount: 0)
    }

    func searchProducts(query: String, page: Int = 1, pageSize: Int = 20) async throws -> [OpenFoodFactsProduct] {
        let cleanQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanQuery.isEmpty else {
            throw OpenFoodFactsError.invalidQuery
        }

        var components = URLComponents(string: "\(baseURL)/search.pl")!
        components.queryItems = [
            URLQueryItem(name: "search_terms", value: cleanQuery),
            URLQueryItem(name: "search_simple", value: "1"),
            URLQueryItem(name: "action", value: "process"),
            URLQueryItem(name: "json", value: "1"),
            URLQueryItem(name: "page", value: "\(page)"),
            URLQueryItem(name: "page_size", value: "\(pageSize)")
        ]

        guard let url = components.url else {
            throw OpenFoodFactsError.invalidURL
        }

        var request = URLRequest(url: url)
        request.setValue("NeYesem/1.0 (iOS)", forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        return try await performSearchRequestWithRetry(request: request, retryCount: 0)
    }

    // MARK: - Retry Logic with Exponential Backoff

    private func performRequestWithRetry(request: URLRequest, retryCount: Int) async throws -> OpenFoodFactsProduct {
        do {
            let (data, response) = try await session.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                throw OpenFoodFactsError.invalidResponse
            }

            switch httpResponse.statusCode {
            case 200:
                let response = try decoder.decode(OpenFoodFactsResponse.self, from: data)
                if response.isSuccess, let product = response.product {
                    return product
                } else {
                    throw OpenFoodFactsError.productNotFound
                }
            case 404:
                throw OpenFoodFactsError.productNotFound
            case 429:
                // Rate limited - retry with exponential backoff
                if retryCount < maxRetries {
                    let delay = baseRetryDelay * pow(2.0, Double(retryCount))
                    // Add jitter to prevent thundering herd
                    let jitter = Double.random(in: 0...0.5)
                    try await Task.sleep(nanoseconds: UInt64((delay + jitter) * 1_000_000_000))
                    return try await performRequestWithRetry(request: request, retryCount: retryCount + 1)
                } else {
                    throw OpenFoodFactsError.rateLimited
                }
            case 500...599:
                throw OpenFoodFactsError.serverError(httpResponse.statusCode)
            default:
                throw OpenFoodFactsError.statusCode(httpResponse.statusCode)
            }
        } catch let error as OpenFoodFactsError {
            throw error
        } catch let error as URLError {
            throw mapURLError(error)
        } catch {
            throw OpenFoodFactsError.unknown(error)
        }
    }

    private func performSearchRequestWithRetry(request: URLRequest, retryCount: Int) async throws -> [OpenFoodFactsProduct] {
        do {
            let (data, response) = try await session.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                throw OpenFoodFactsError.invalidResponse
            }

            guard httpResponse.statusCode == 200 else {
                if httpResponse.statusCode == 429 && retryCount < maxRetries {
                    let delay = baseRetryDelay * pow(2.0, Double(retryCount))
                    let jitter = Double.random(in: 0...0.5)
                    try await Task.sleep(nanoseconds: UInt64((delay + jitter) * 1_000_000_000))
                    return try await performSearchRequestWithRetry(request: request, retryCount: retryCount + 1)
                }
                throw OpenFoodFactsError.statusCode(httpResponse.statusCode)
            }

            struct SearchResponse: Codable {
                let count: Int
                let page: Int
                let pageSize: Int
                let products: [OpenFoodFactsProduct]

                enum CodingKeys: String, CodingKey {
                    case count
                    case page
                    case pageSize = "page_size"
                    case products
                }
            }

            let searchResponse = try decoder.decode(SearchResponse.self, from: data)
            return searchResponse.products.filter { $0.hasCompleteData }
        } catch let error as OpenFoodFactsError {
            throw error
        } catch let error as URLError {
            throw mapURLError(error)
        } catch {
            throw OpenFoodFactsError.unknown(error)
        }
    }

    private func mapURLError(_ error: URLError) -> OpenFoodFactsError {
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

// MARK: - OpenFoodFacts Errors

enum OpenFoodFactsError: LocalizedError {
    case invalidBarcode
    case invalidBarcodeFormat
    case invalidURL
    case invalidResponse
    case productNotFound
    case rateLimited
    case serverError(Int)
    case statusCode(Int)
    case invalidQuery
    case timeout
    case noInternetConnection
    case unknown(Error)

    var errorDescription: String? {
        switch self {
        case .invalidBarcode:
            return "Geçersiz barkod"
        case .invalidBarcodeFormat:
            return "Barkod formatı geçersiz (8-14 haneli sayı bekleniyor)"
        case .invalidURL:
            return "Geçersiz URL"
        case .invalidResponse:
            return "Geçersiz sunucu yanıtı"
        case .productNotFound:
            return "Ürün OpenFoodFacts veritabanında bulunamadı"
        case .rateLimited:
            return "Çok fazla istek gönderildi, lütfen bekleyin"
        case .serverError(let code):
            return "Sunucu hatası: \(code)"
        case .statusCode(let code):
            return "HTTP hatası: \(code)"
        case .invalidQuery:
            return "Geçersiz arama sorgusu"
        case .timeout:
            return "İstek zaman aşımına uğradı"
        case .noInternetConnection:
            return "İnternet bağlantısı yok"
        case .unknown(let error):
            return "Bilinmeyen hata: \(error.localizedDescription)"
        }
    }
}

// MARK: - Convenience Extension for ScanResult

extension OpenFoodFactsProduct {
    func toScanResult() -> ScanResult {
        let summary = [displayBrand, displayCategory]
            .filter { !$0.isEmpty }
            .joined(separator: " • ")

        return ScanResult(
            title: displayName,
            summary: summary.isEmpty ? nil : summary,
            brand: displayBrand.isEmpty ? nil : displayBrand,
            category: displayCategory.isEmpty ? nil : displayCategory,
            confidence: 0.95
        )
    }
}

// MARK: - Mock Service for Testing

#if DEBUG
final class MockOpenFoodFactsService: OpenFoodFactsServiceProtocol {
    var mockProducts: [String: OpenFoodFactsProduct] = [
        "8690506001442": OpenFoodFactsProduct(
            code: "8690506001442",
            productName: "Coca-Cola",
            productNameTr: "Coca-Cola",
            brands: "Coca-Cola",
            brandsTags: ["coca-cola"],
            categories: "İçecekler, Gazlı İçecekler, Kola",
            categoriesTags: ["beverages", "carbonated-beverages", "cola"],
            categoriesHierarchy: ["en:beverages", "en:carbonated-beverages", "en:cola"],
            quantity: "330 ml",
            packaging: "Kutu",
            packagingTags: ["can"],
            packagingText: "330 ml alüminyum kutu",
            imageUrl: "https://images.openfoodfacts.org/images/products/869/050/600/1442/front_tr.1.400.jpg",
            imageSmallUrl: nil,
            imageThumbUrl: nil,
            ingredientsText: "Su, Şeker, Renklendirici (E150d), Asitlendirici (Fosforik Asit), Doğal Aromalar, Kofein",
            ingredientsTextTr: "Su, Şeker, Renklendirici (E150d), Asitlendirici (Fosforik Asit), Doğal Aromalar, Kofein",
            allergens: "",
            allergensTags: [],
            allergensHierarchy: [],
            traces: "",
            tracesTags: [],
            tracesHierarchy: [],
            labels: "",
            labelsTags: [],
            labelsHierarchy: [],
            stores: "",
            countries: "Türkiye",
            countriesTags: ["turkey"],
            servers: "",
            nutritionGrades: "e",
            nutritionGradesTags: ["e"],
            novaGroup: 4,
            novaGroups: [4],
            novaGroupsTags: ["nova-group-4"],
            nutrientLevels: NutrientLevels(fat: "low", saturatedFat: "low", sugars: "high", salt: "low"),
            nutriments: Nutriments(
                energy: 139000, energyKcal: 139, energyKj: 139,
                fat: 0, saturatedFat: 0, carbohydrates: 35, sugars: 35,
                fiber: 0, proteins: 0, salt: 0.01, sodium: 4, cholesterol: 0,
                vitaminA: 0, vitaminC: 0, calcium: 0, iron: 0
            ),
            additivesTags: ["e150d"],
            additivesN: 1,
            states: "published",
            statesTags: ["published"],
            statesHierarchy: ["en:published"],
            genericName: "Gazlı İçecek",
            genericNameTr: "Gazlı İçecek",
            servingSize: "330 ml",
            servingQuantity: 330,
            mainCategory: "İçecekler",
            mainCategoryTr: "İçecekler",
            purchasePlaces: "",
            storesTags: [],
            labelTags: [],
            brandsHierarchy: ["coca-cola"],
            categoriesProperties: nil,
            checkParams: nil,
            createdAt: "1609459200",
            updatedAt: "1704067200",
            creator: "test",
            lastEditor: "test",
            lastModifiedBy: "test",
            rev: 1,
            lang: "tr",
            codeFormat: "ean-13"
        )
    ]

    func fetchProduct(byBarcode barcode: String) async throws -> OpenFoodFactsProduct {
        if let product = mockProducts[barcode] {
            return product
        }
        throw OpenFoodFactsError.productNotFound
    }

    func searchProducts(query: String, page: Int, pageSize: Int) async throws -> [OpenFoodFactsProduct] {
        return Array(mockProducts.values.prefix(pageSize))
    }
}
#endif