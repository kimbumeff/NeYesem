import UIKit
import FirebaseStorage
import FirebaseFunctions
import FirebaseFirestore
import Vision

// MARK: - ScanService Protocol
protocol ScanServiceProtocol {
    func uploadImage(_ image: UIImage, completion: @escaping (Result<URL, Error>) -> Void)
    func callVisionFunction(with imageURL: URL, completion: @escaping (Result<[[String: Any]], Error>) -> Void)
    func scanBarcode(from image: UIImage, completion: @escaping (Result<String, Error>) -> Void)
}

// MARK: - ScanService Implementation
final class ScanService: ScanServiceProtocol {
    // MARK: - Image Upload to Firebase Storage
    /// Uploads a UIImage to Firebase Storage under the path "images/<UUID>.jpg"
    /// - Parameters:
    ///   - image: The UIImage to upload
    ///   - completion: Result with the download URL on success or an Error on failure
    func uploadImage(_ image: UIImage, completion: @escaping (Result<URL, Error>) -> Void) {
        guard let imageData = image.jpegData(compressionQuality: 0.8) else {
            completion(.failure(NSError(domain: "ScanService", code: -1, userInfo: [NSLocalizedDescriptionKey: "Unable to convert UIImage to JPEG data"])))
            return
        }

        let storageRef = Storage.storage().reference()
        let imageName = UUID().uuidString
        let imageRef = storageRef.child("images/\(imageName).jpg")

        let metadata = StorageMetadata()
        metadata.contentType = "image/jpeg"

        imageRef.putData(imageData, metadata: metadata) { (_, error) in
            if let error = error {
                completion(.failure(error))
                return
            }
            imageRef.downloadURL { (url, error) in
                if let error = error {
                    completion(.failure(error))
                } else if let url = url {
                    completion(.success(url))
                } else {
                    completion(.failure(NSError(domain: "ScanService", code: -2, userInfo: [NSLocalizedDescriptionKey: "Download URL not available"])))
                }
            }
        }
    }

    // MARK: - Call Firebase Function (Vision Processing)
    /// Calls an HTTPS-triggerable Firebase Function that processes the image URL and returns product info.
    /// - Parameters:
    ///   - imageURL: The download URL of the uploaded image
    ///   - completion: Result with an array of dictionaries representing detected items or an Error
    func callVisionFunction(with imageURL: URL, completion: @escaping (Result<[[String: Any]], Error>) -> Void) {
        let functions = Functions.functions()
        // Replace "processImage" with your actual function name
        functions.httpsCallable("processImage").call(["url": imageURL.absoluteString]) { (result, error) in
            if let error = error {
                completion(.failure(error))
                return
            }
            guard let data = result?.data as? [[String: Any]] else {
                // If the function returns a single object, wrap it in an array for consistency
                if let singleObject = result?.data as? [String: Any] {
                    completion(.success([singleObject]))
                } else {
                    completion(.failure(NSError(domain: "ScanService", code: -3, userInfo: [NSLocalizedDescriptionKey: "Invalid function response"])))
                }
                return
            }
            completion(.success(data))
        }
    }

    // MARK: - Barcode Scanning
    /// Scans a UIImage for barcodes and returns the first payload string found.
    /// - Parameters:
    ///   - image: The UIImage to scan.
    ///   - completion: Result with the barcode string on success or an Error on failure
    func scanBarcode(from image: UIImage, completion: @escaping (Result<String, Error>) -> Void) {
        guard let ciImage = CIImage(image: image) else {
            completion(.failure(NSError(domain: "ScanService", code: -1, userInfo: [NSLocalizedDescriptionKey: "Unable to create CIImage from UIImage"])))
            return
        }

        let request = VNDetectBarcodesRequest { request, error in
            if let error = error {
                completion(.failure(error))
                return
            }

            guard let results = request.results as? [VNBarcodeObservation],
                  let first = results.first,
                  let payload = first.payloadStringValue else {
                completion(.failure(NSError(domain: "ScanService", code: -2, userInfo: [NSLocalizedDescriptionKey: "No barcode detected"])))
                return
            }
            completion(.success(payload))
        }

        let handler = VNImageRequestHandler(ciImage: ciImage, orientation: .up, options: [:])
        do {
            try handler.perform([request])
        } catch {
            completion(.failure(error))
        }
    }

    // MARK: - Full Pipeline (Optional convenience)
    /// Performs upload -> function call -> Firestore write in sequence.
    /// - Parameters:
    ///   - image: UIImage to process
    ///   - completion: Result with an array of document IDs on success or error
    func processImage(_ image: UIImage, completion: @escaping (Result<[String], Error>) -> Void) {
        uploadImage(image) { [weak self] uploadResult in
            guard let self = self else { return }
            switch uploadResult {
            case .failure(let error):
                completion(.failure(error))
            case .success(let url):
                self.callVisionFunction(with: url) { functionResult in
                    switch functionResult {
                    case .failure(let error):
                        completion(.failure(error))
                    case .success(let visionResult):
                        var documentIDs: [String] = []
                        let dispatchGroup = DispatchGroup()

                        for item in visionResult {
                            dispatchGroup.enter()
                            self.addItemToFirestore(item) { result in
                                switch result {
                                case .failure(let error):
                                    completion(.failure(error))
                                    return
                                case .success(let docID):
                                    documentIDs.append(docID)
                                    dispatchGroup.leave()
                                }
                            }
                        }

                        dispatchGroup.notify(queue: DispatchQueue.main) {
                            completion(.success(documentIDs))
                        }
                    }
                }
            }
        }
    }

    // MARK: - Add Item to Firestore
    /// Writes a product item to the "items" collection in Firestore.
    /// - Parameters:
    ///   - item: Dictionary representing the item to store (should include fields like name, normalizedName, quantity, unit, brand, confidence, source, ownerId, ownerType, createdBy, createdAt, updatedAt)
    ///   - completion: Result with the document ID on success or an Error
    func addItemToFirestore(_ item: [String: Any], completion: @escaping (Result<String, Error>) -> Void) {
        let db = Firestore.firestore()
        let ref = db.collection("items").addDocument(data: item) { error in
            if let error = error {
                completion(.failure(error))
            } else {
                // The document ID is available immediately from the reference
                completion(.success(ref.documentID))
            }
        }
    }
}
