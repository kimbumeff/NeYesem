// Importers/Callers: Features/Scan/ScanView.swift
// Affected API: FirebaseFunctions, FirebaseFirestore, Vision, UIKit, Combine, OpenFoodFactsService, AuthManager
// Data Structures: ScanResult, OpenFoodFactsProduct, Nutriments
// User's verbatim instruction: Planı uygulamaya başla. CLAUDE.md dosyasını oku. NEXT_SESSION.md dosyasını oku. Kaldığın yerden devam et. Önce PROJECT_STATUS.md ve TODO.md ile mevcut kodu karşılaştır. Eksik veya yarım kalan işleri tespit et. Planı güncelle. Sonra hiçbir soru sormadan çalışmaya devam et.

import SwiftUI
import FirebaseFunctions
import FirebaseFirestore
import Vision
import UIKit
import Combine

@MainActor
final class ScanViewModel: ObservableObject {
    // MARK: - Published Properties
    @Published var isShowingImagePicker = false
    @Published var isProcessing = false
    @Published var visionResults: [ScanResult] = []
    @Published var barcodeResult: String?
    @Published var errorMessage: String?
    @Published var isShowingReview = false
    @Published var sourceType: UIImagePickerController.SourceType = .photoLibrary

    // MARK: - Additional properties for tests and UI
    @Published var selectedImages: [UIImage] = []
    @Published var uploadError: String?
    @Published var isUploading = false
    @Published var scanResults: [ScanResult] = []
    @Published var showingReview = false

    // MARK: - Dependencies
    private let scanService: ScanServiceProtocol
    private let inventoryService: InventoryServiceProtocol
    private let authManager: AuthManager
    private let openFoodFactsService: OpenFoodFactsServiceProtocol

    // MARK: - Init
    init(scanService: ScanServiceProtocol = ScanService(),
         inventoryService: InventoryServiceProtocol = InventoryService(),
         openFoodFactsService: OpenFoodFactsServiceProtocol = OpenFoodFactsService.shared,
         authManager: AuthManager) {
        self.scanService = scanService
        self.inventoryService = inventoryService
        self.openFoodFactsService = openFoodFactsService
        self.authManager = authManager
    }

    // MARK: - Public Methods
    /// Presents the image picker to capture/select an image for vision processing.
    func presentImagePicker() {
        sourceType = .photoLibrary
        isShowingImagePicker = true
    }

    /// Presents the image picker to capture/select an image for barcode scanning.
    func presentBarcodeScanner() {
        sourceType = .camera
        isShowingImagePicker = true
        // We'll use a flag to differentiate; for simplicity, we set lastRequestType before calling processImageInternal.
        lastRequestType = .barcode
    }

    /// Processes the selected image with Vision API (product recognition).
    func processImage(_ image: UIImage) {
        lastRequestType = .vision
        processImageInternal(image)
    }

    /// Processes the selected image for barcode detection.
    func processBarcode(_ image: UIImage) {
        lastRequestType = .barcode
        processImageInternal(image)
    }

    /// Process scan with selected images (for tests)
    func processScan() {
        guard !selectedImages.isEmpty else { return }
        isUploading = true
        uploadError = nil
        scanResults.removeAll()

        let image = selectedImages[0]
        scanService.uploadImage(image) { [weak self] result in
            guard let self = self else { return }
            switch result {
            case .failure(let error):
                self.uploadError = error.localizedDescription
                self.isUploading = false
            case .success(let url):
                self.scanService.callVisionFunction(with: url) { [weak self] result in
                    guard let self = self else { return }
                    self.isUploading = false
                    switch result {
                    case .failure(let error):
                        self.uploadError = error.localizedDescription
                    case .success(let visionResult):
                        self.scanResults = visionResult.compactMap { ScanResult(dictionary: $0) }
                        if !self.scanResults.isEmpty {
                            self.showingReview = true
                        } else {
                            self.uploadError = "Ürün tespit edilemedi."
                        }
                    }
                }
            }
        }
    }

    // MARK: - Private Methods
    private enum RequestType {
        case vision
        case barcode
    }

    private var lastRequestType: RequestType = .vision

    private func processImageInternal(_ image: UIImage) {
        isProcessing = true
        errorMessage = nil
        visionResults.removeAll()
        barcodeResult = nil

        // Depending on the request type, call appropriate service.
        switch lastRequestType {
        case .vision:
            processWithVision(image)
        case .barcode:
            processWithBarcode(image)
        }
    }

    private func processWithVision(_ image: UIImage) {
        scanService.uploadImage(image) { [weak self] result in
            guard let self = self else { return }
            switch result {
            case .failure(let error):
                self.handleError(error)
            case .success(let url):
                self.scanService.callVisionFunction(with: url) { [weak self] result in
                    guard let self = self else { return }
                    switch result {
                    case .failure(let error):
                        self.handleError(error)
                    case .success(let visionResult):
                        self.handleVisionResult(visionResult)
                    }
                }
            }
        }
    }

    private func processWithBarcode(_ image: UIImage) {
        scanService.scanBarcode(from: image) { [weak self] result in
            guard let self = self else { return }
            switch result {
            case .failure(let error):
                self.handleError(error)
            case .success(let barcode):
                self.handleBarcodeResult(barcode)
            }
        }
    }

    private func handleVisionResult(_ visionResult: [[String: Any]]) {
        isProcessing = false
        // Convert vision result dictionaries to ScanResult models
        self.visionResults = visionResult.compactMap { dict in
            return ScanResult(dictionary: dict)
        }
        // If we have results, show review screen
        if !self.visionResults.isEmpty {
            self.isShowingReview = true
        } else {
            self.errorMessage = "No products recognized in the image."
        }
    }

    private func handleBarcodeResult(_ barcode: String) {
        self.barcodeResult = barcode

        // Look up the barcode in OpenFoodFacts
        Task {
            do {
                let product = try await openFoodFactsService.fetchProduct(byBarcode: barcode)
                await MainActor.run {
                    // Create ScanResult with OpenFoodFacts data
                    let scanResult = ScanResult(
                        title: product.displayName,
                        summary: "\(product.displayBrand) • \(product.displayCategory)",
                        brand: product.displayBrand.isEmpty ? nil : product.displayBrand,
                        category: product.displayCategory.isEmpty ? nil : product.displayCategory,
                        confidence: 0.95,
                        openFoodFactsProduct: product
                    )
                    self.visionResults = [scanResult]
                    self.isProcessing = false
                    self.isShowingReview = true
                }
            } catch {
                await MainActor.run {
                    self.isProcessing = false
                    // If OpenFoodFacts lookup fails, still show the barcode
                    let scanResult = ScanResult(
                        title: "Barkod: \(barcode)",
                        summary: "OpenFoodFacts'ten ürün bulunamadı",
                        brand: nil,
                        category: nil,
                        confidence: 0.5
                    )
                    self.visionResults = [scanResult]
                    self.isShowingReview = true
                }
            }
        }
    }

    private func handleError(_ error: Error) {
        isProcessing = false
        self.errorMessage = error.localizedDescription
    }

    /// Adds the selected scan result to the inventory.
    func addToInventory(_ result: ScanResult) {
        // Convert ScanResult to a dictionary suitable for Firestore
        var displayName = result.title
        var category = result.category ?? ""
        var brand = result.brand ?? ""
        var quantity = 1
        var unit = "adet"
        var barcode = barcodeResult ?? ""

        // If we have OpenFoodFacts product data, use it
        if let product = result.openFoodFactsProduct {
            displayName = product.displayName
            category = product.displayCategory
            brand = product.displayBrand
            barcode = product.code

            // Try to parse quantity and unit from OpenFoodFacts
            if let qty = product.servingQuantity, qty > 0 {
                quantity = Int(qty)
                unit = product.servingSize ?? "adet"
            }
        }

        // Fallback to barcode from barcode scan if not from OpenFoodFacts
        if barcode.isEmpty, let scannedBarcode = barcodeResult, !scannedBarcode.isEmpty {
            barcode = scannedBarcode
        }

        var itemData: [String: Any] = [
            "displayName": displayName,
            "normalizedName": displayName.lowercased().replacingOccurrences(of: " ", with: ""),
            "quantity": quantity,
            "unit": unit,
            "category": category,
            "brand": brand,
            "source": ItemSource.photoScan.rawValue,
            "ownerType": OwnerType.user.rawValue,
            "createdBy": authManager.currentUser?.email ?? "unknown",
            "createdAt": Timestamp(date: Date()),
            "updatedAt": Timestamp(date: Date())
        ]

        // Add ownerId if user is signed in
        if let userId = authManager.currentUser?.uid, !userId.isEmpty {
            itemData["ownerId"] = userId
        }

        // Add barcode if available
        if !barcode.isEmpty {
            itemData["barcode"] = barcode
        }

        // Add nutrition info if available from OpenFoodFacts
        if let nutrition = result.nutritionInfo {
            var nutritionData: [String: Any] = [:]
            if let calories = nutrition.energyKcal { nutritionData["calories"] = calories }
            if let protein = nutrition.proteins { nutritionData["protein"] = protein }
            if let carbs = nutrition.carbohydrates { nutritionData["carbohydrates"] = carbs }
            if let fat = nutrition.fat { nutritionData["fat"] = fat }
            if let fiber = nutrition.fiber { nutritionData["fiber"] = fiber }
            if let sugar = nutrition.sugars { nutritionData["sugar"] = sugar }
            if let salt = nutrition.salt { nutritionData["salt"] = salt }
            if let sodium = nutrition.sodium { nutritionData["sodium"] = sodium }
            if !nutritionData.isEmpty {
                itemData["nutrition"] = nutritionData
            }
        }

        // Add ingredients if available
        if let ingredients = result.ingredients, !ingredients.isEmpty {
            itemData["ingredients"] = ingredients.joined(separator: ", ")
        }

        // Add allergens if available
        if let allergens = result.allergens, !allergens.isEmpty {
            itemData["allergens"] = allergens.joined(separator: ", ")
        }

        // Add OpenFoodFacts product reference
        if let product = result.openFoodFactsProduct {
            itemData["openFoodFactsCode"] = product.code
            itemData["openFoodFactsUrl"] = "https://world.openfoodfacts.org/product/\(product.code)"
            if let imageUrl = product.imageUrl { itemData["imageUrl"] = imageUrl }
            if let nutritionGrade = product.nutritionGrades { itemData["nutritionGrade"] = nutritionGrade.uppercased() }
            if let novaGroup = product.novaGroup { itemData["novaGroup"] = novaGroup }
        }

        inventoryService.addItem(itemData) { [weak self] result in
            guard let self = self else { return }
            switch result {
            case .failure(let error):
                self.errorMessage = "Failed to save item: \(error.localizedDescription)"
            case .success:
                // Success: reset state and optionally show a success message
                self.visionResults.removeAll()
                self.barcodeResult = nil
                self.isShowingReview = false
                // You could show a toast or banner here
            }
        }
    }

    /// Clears all state.
    func reset() {
        isShowingImagePicker = false
        isProcessing = false
        visionResults.removeAll()
        barcodeResult = nil
        errorMessage = nil
        isShowingReview = false
    }
}

// MARK: - Supporting Models
struct ScanResult: Identifiable {
    let id = UUID()
    let title: String
    let summary: String?
    let brand: String?
    let category: String?
    let confidence: Double?
    var openFoodFactsProduct: OpenFoodFactsProduct?
    var nutritionInfo: Nutriments?
    var ingredients: [String]?
    var allergens: [String]?

    init?(dictionary: [String: Any]) {
        guard let title = dictionary["title"] as? String else { return nil }
        self.title = title
        self.summary = dictionary["summary"] as? String
        self.brand = dictionary["brand"] as? String
        self.category = dictionary["category"] as? String
        self.confidence = dictionary["confidence"] as? Double
    }

    init(title: String, summary: String?, brand: String?, category: String?, confidence: Double?, openFoodFactsProduct: OpenFoodFactsProduct? = nil) {
        self.title = title
        self.summary = summary
        self.brand = brand
        self.category = category
        self.confidence = confidence
        self.openFoodFactsProduct = openFoodFactsProduct
        if let product = openFoodFactsProduct {
            self.nutritionInfo = product.nutriments
            self.ingredients = product.ingredientsList
            self.allergens = product.allergensList
        }
    }
}