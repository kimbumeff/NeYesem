import XCTest
@testable import NeYesem

final class OpenFoodFactsServiceTests: XCTestCase {
    var mockService: MockOpenFoodFactsService!

    override func setUp() {
        super.setUp()
        mockService = MockOpenFoodFactsService()
    }

    override func tearDown() {
        mockService = nil
        super.tearDown()
    }

    // MARK: - Helper Methods

    private func createMockProduct(
        code: String = "8690506001442",
        productName: String = "Test Product",
        productNameTr: String? = "Test Ürün",
        brands: String = "Test Brand",
        categories: String = "Food, Snacks"
    ) -> OpenFoodFactsProduct {
        return OpenFoodFactsProduct(
            code: code,
            productName: productName,
            productNameTr: productNameTr,
            brands: brands,
            brandsTags: ["test-brand"],
            categories: categories,
            categoriesTags: ["food", "snacks"],
            categoriesHierarchy: ["en:food", "en:snacks"],
            quantity: "100g",
            packaging: "Box",
            packagingTags: ["box"],
            packagingText: "100g box",
            imageUrl: "https://example.com/image.jpg",
            imageSmallUrl: nil,
            imageThumbUrl: nil,
            ingredientsText: "Ingredient 1, Ingredient 2",
            ingredientsTextTr: "Malzeme 1, Malzeme 2",
            allergens: "milk, nuts",
            allergensTags: ["milk", "nuts"],
            allergensHierarchy: [],
            traces: "",
            tracesTags: [],
            tracesHierarchy: [],
            labels: "",
            labelsTags: [],
            labelsHierarchy: [],
            stores: "",
            countries: "Turkey",
            countriesTags: ["turkey"],
            servers: "",
            nutritionGrades: "c",
            nutritionGradesTags: ["c"],
            novaGroup: 3,
            novaGroups: [3],
            novaGroupsTags: ["nova-group-3"],
            nutrientLevels: NutrientLevels(fat: "moderate", saturatedFat: "low", sugars: "moderate", salt: "low"),
            nutriments: Nutriments(
                energy: 400000,
                energyKcal: 400,
                energyKj: 1674,
                fat: 15,
                saturatedFat: 5,
                carbohydrates: 60,
                sugars: 30,
                fiber: 5,
                proteins: 8,
                salt: 1.0,
                sodium: 400,
                cholesterol: 0,
                vitaminA: 0,
                vitaminC: 0,
                calcium: 0,
                iron: 0
            ),
            additivesTags: [],
            additivesN: 0,
            states: "published",
            statesTags: ["published"],
            statesHierarchy: ["en:published"],
            genericName: "Snack",
            genericNameTr: "Atıştırmalık",
            servingSize: "30g",
            servingQuantity: 30,
            mainCategory: "Food",
            mainCategoryTr: "Gıda",
            purchasePlaces: "",
            storesTags: [],
            labelTags: [],
            brandsHierarchy: ["test-brand"],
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
    }

    // MARK: - fetchProduct(byBarcode:) Tests

    func test_fetchProduct_validBarcode_returnsProduct() async {
        let expectedProduct = createMockProduct()
        mockService.mockProducts["8690506001442"] = expectedProduct

        do {
            let product = try await mockService.fetchProduct(byBarcode: "8690506001442")
            XCTAssertEqual(product.code, "8690506001442")
            XCTAssertEqual(product.displayName, "Test Ürün")
            XCTAssertEqual(product.displayBrand, "Test Brand")
        } catch {
            XCTFail("Expected success but got error: \(error)")
        }
    }

    func test_fetchProduct_invalidBarcode_throwsError() async {
        do {
            _ = try await mockService.fetchProduct(byBarcode: "")
            XCTFail("Expected error but got success")
        } catch let error as OpenFoodFactsError {
            XCTAssertEqual(error, .invalidBarcode)
        } catch {
            XCTFail("Expected OpenFoodFactsError.invalidBarcode but got \(error)")
        }
    }

    func test_fetchProduct_notFound_throwsProductNotFound() async {
        do {
            _ = try await mockService.fetchProduct(byBarcode: "0000000000000")
            XCTFail("Expected error but got success")
        } catch let error as OpenFoodFactsError {
            XCTAssertEqual(error, .productNotFound)
        } catch {
            XCTFail("Expected OpenFoodFactsError.productNotFound but got \(error)")
        }
    }

    func test_fetchProduct_invalidFormat_throwsError() async {
        do {
            _ = try await mockService.fetchProduct(byBarcode: "abc")
            XCTFail("Expected error but got success")
        } catch let error as OpenFoodFactsError {
            XCTAssertEqual(error, .invalidBarcodeFormat)
        } catch {
            XCTFail("Expected OpenFoodFactsError.invalidBarcodeFormat but got \(error)")
        }
    }

    // MARK: - searchProducts Tests

    func test_searchProducts_validQuery_returnsProducts() async {
        let product1 = createMockProduct(code: "1111111111111", productName: "Product 1")
        let product2 = createMockProduct(code: "2222222222222", productName: "Product 2")
        mockService.mockProducts = ["1111111111111": product1, "2222222222222": product2]

        do {
            let products = try await mockService.searchProducts(query: "chocolate", page: 1, pageSize: 10)
            XCTAssertEqual(products.count, 2)
        } catch {
            XCTFail("Expected success but got error: \(error)")
        }
    }

    func test_searchProducts_emptyQuery_throwsError() async {
        do {
            _ = try await mockService.searchProducts(query: "", page: 1, pageSize: 10)
            XCTFail("Expected error but got success")
        } catch let error as OpenFoodFactsError {
            XCTAssertEqual(error, .invalidQuery)
        } catch {
            XCTFail("Expected OpenFoodFactsError.invalidQuery but got \(error)")
        }
    }

    func test_searchProducts_whitespaceQuery_throwsError() async {
        do {
            _ = try await mockService.searchProducts(query: "   ", page: 1, pageSize: 10)
            XCTFail("Expected error but got success")
        } catch let error as OpenFoodFactsError {
            XCTAssertEqual(error, .invalidQuery)
        } catch {
            XCTFail("Expected OpenFoodFactsError.invalidQuery but got \(error)")
        }
    }

    func test_searchProducts_respectsPageSize() async {
        let product1 = createMockProduct(code: "1111111111111", productName: "Product 1")
        let product2 = createMockProduct(code: "2222222222222", productName: "Product 2")
        let product3 = createMockProduct(code: "3333333333333", productName: "Product 3")
        mockService.mockProducts = [
            "1111111111111": product1,
            "2222222222222": product2,
            "3333333333333": product3
        ]

        do {
            let products = try await mockService.searchProducts(query: "test", page: 1, pageSize: 2)
            XCTAssertEqual(products.count, 2)
        } catch {
            XCTFail("Expected success but got error: \(error)")
        }
    }

    // MARK: - Product Property Tests

    func test_displayName_usesTurkishNameWhenAvailable() {
        let product = createMockProduct(productNameTr: "Türkçe İsim")
        XCTAssertEqual(product.displayName, "Türkçe İsim")
    }

    func test_displayName_fallsBackToEnglishName() {
        let product = createMockProduct(productNameTr: nil, productName: "English Name")
        XCTAssertEqual(product.displayName, "English Name")
    }

    func test_displayName_fallsBackToGenericName() {
        let product = createMockProduct(productNameTr: nil, productName: nil)
        product.genericNameTr = "Generic TR"
        XCTAssertEqual(product.displayName, "Generic TR")
    }

    func test_displayName_fallsBackToUnknown() {
        let product = createMockProduct(productNameTr: nil, productName: nil)
        product.genericNameTr = nil
        product.genericName = nil
        XCTAssertEqual(product.displayName, "Bilinmeyen Ürün")
    }

    func test_displayBrand_returnsBrands() {
        let product = createMockProduct(brands: "Test Brand")
        XCTAssertEqual(product.displayBrand, "Test Brand")
    }

    func test_displayBrand_emptyWhenNil() {
        let product = createMockProduct(brands: nil)
        XCTAssertEqual(product.displayBrand, "")
    }

    func test_displayCategory_usesTurkishMainCategory() {
        let product = createMockProduct()
        product.mainCategoryTr = "Ana Kategori"
        XCTAssertEqual(product.displayCategory, "Ana Kategori")
    }

    func test_displayCategory_fallsBackToEnglishMainCategory() {
        let product = createMockProduct()
        product.mainCategoryTr = nil
        product.mainCategory = "Main Category"
        XCTAssertEqual(product.displayCategory, "Main Category")
    }

    func test_displayCategory_fallsBackToLastCategoryTag() {
        let product = createMockProduct()
        product.mainCategoryTr = nil
        product.mainCategory = nil
        product.categories = "Food, Snacks, Chocolate"
        XCTAssertEqual(product.displayCategory, "Chocolate")
    }

    func test_imageURL_usesPrimaryImage() {
        let product = createMockProduct()
        product.imageUrl = "https://example.com/primary.jpg"
        XCTAssertEqual(product.imageURL?.absoluteString, "https://example.com/primary.jpg")
    }

    func test_imageURL_fallsBackToSmallImage() {
        let product = createMockProduct()
        product.imageUrl = nil
        product.imageSmallUrl = "https://example.com/small.jpg"
        XCTAssertEqual(product.imageURL?.absoluteString, "https://example.com/small.jpg")
    }

    func test_imageURL_fallsBackToThumbImage() {
        let product = createMockProduct()
        product.imageUrl = nil
        product.imageSmallUrl = nil
        product.imageThumbUrl = "https://example.com/thumb.jpg"
        XCTAssertEqual(product.imageURL?.absoluteString, "https://example.com/thumb.jpg")
    }

    func test_allergensList_parsesCommaSeparated() {
        let product = createMockProduct()
        product.allergens = "milk, nuts, soy"
        XCTAssertEqual(product.allergensList, ["milk", "nuts", "soy"])
    }

    func test_allergensList_emptyWhenNil() {
        let product = createMockProduct()
        product.allergens = nil
        XCTAssertTrue(product.allergensList.isEmpty)
    }

    func test_ingredientsList_parsesCommaSeparated() {
        let product = createMockProduct()
        product.ingredientsText = "Flour, Sugar, Eggs"
        XCTAssertEqual(product.ingredientsList, ["Flour", "Sugar", "Eggs"])
    }

    func test_ingredientsList_usesTurkishWhenAvailable() {
        let product = createMockProduct()
        product.ingredientsText = nil
        product.ingredientsTextTr = "Un, Şeker, Yumurta"
        XCTAssertEqual(product.ingredientsList, ["Un", "Şeker", "Yumurta"])
    }

    func test_nutritionGrade_returnsUppercase() {
        let product = createMockProduct()
        product.nutritionGrades = "c"
        XCTAssertEqual(product.nutritionGrade, "C")
    }

    func test_nutritionGrade_returnsQuestionMarkWhenNil() {
        let product = createMockProduct()
        product.nutritionGrades = nil
        XCTAssertEqual(product.nutritionGrade, "?")
    }

    func test_novaScore_returnsZeroWhenNil() {
        let product = createMockProduct()
        product.novaGroup = nil
        XCTAssertEqual(product.novaScore, 0)
    }

    func test_hasCompleteData_trueWhenProductNameExists() {
        let product = createMockProduct(productName: "Test")
        XCTAssertTrue(product.hasCompleteData)
    }

    func test_hasCompleteData_trueWhenTurkishNameExists() {
        let product = createMockProduct(productName: nil, productNameTr: "Test")
        XCTAssertTrue(product.hasCompleteData)
    }

    func test_hasCompleteData_falseWhenBothNil() {
        let product = createMockProduct(productName: nil, productNameTr: nil)
        XCTAssertFalse(product.hasCompleteData)
    }

    // MARK: - toScanResult Tests

    func test_toScanResult_createsCorrectScanResult() {
        let product = createMockProduct(
            productNameTr: "Test Ürün",
            brands: "Test Marka",
            categories: "Food, Snacks"
        )
        product.mainCategoryTr = "Atıştırmalık"

        let scanResult = product.toScanResult()

        XCTAssertEqual(scanResult.title, "Test Ürün")
        XCTAssertEqual(scanResult.brand, "Test Marka")
        XCTAssertEqual(scanResult.category, "Atıştırmalık")
        XCTAssertEqual(scanResult.confidence, 0.95)
        XCTAssertEqual(scanResult.summary, "Test Marka • Atıştırmalık")
    }

    func test_toScanResult_handlesEmptyBrandAndCategory() {
        let product = createMockProduct(brands: nil, categories: nil)
        product.mainCategoryTr = nil
        product.mainCategory = nil

        let scanResult = product.toScanResult()

        XCTAssertNil(scanResult.brand)
        XCTAssertNil(scanResult.category)
        XCTAssertNil(scanResult.summary)
    }
}

// MARK: - Mock OpenFoodFacts Service for Testing

final class MockOpenFoodFactsService: OpenFoodFactsServiceProtocol {
    var mockProducts: [String: OpenFoodFactsProduct] = [:]

    func fetchProduct(byBarcode barcode: String) async throws -> OpenFoodFactsProduct {
        // Validate barcode format
        let cleanBarcode = barcode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanBarcode.isEmpty else {
            throw OpenFoodFactsError.invalidBarcode
        }
        let barcodeRegex = "^[0-9]{8,14}$"
        let predicate = NSPredicate(format: "SELF MATCHES %@", barcodeRegex)
        guard predicate.evaluate(with: cleanBarcode) else {
            throw OpenFoodFactsError.invalidBarcodeFormat
        }

        if let product = mockProducts[cleanBarcode] {
            return product
        }
        throw OpenFoodFactsError.productNotFound
    }

    func searchProducts(query: String, page: Int, pageSize: Int) async throws -> [OpenFoodFactsProduct] {
        let cleanQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanQuery.isEmpty else {
            throw OpenFoodFactsError.invalidQuery
        }
        return Array(mockProducts.values.prefix(pageSize))
    }
}