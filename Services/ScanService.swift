//  ScanService.swift
//  NeYesem
//
//  Created by AI on 2025-09-16.
//
//  Service for handling image upload to Firebase Storage,
//  invoking a Firebase Function for Vision processing,
//  and writing results to Firestore.

import UIKit
import FirebaseStorage
import FirebaseFunctions
import FirebaseFirestore

final class ScanService {
    static let shared = ScanService()
    private init() {}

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
    ///   - completion: Result with a dictionary of function response or an Error
    func callVisionFunction(with imageURL: URL, completion: @escaping (Result<[String: Any], Error>) -> Void) {
        let functions = Functions.functions()
        // Replace "processImage" with your actual function name
        functions.httpsCallable("processImage").call(["url": imageURL.absoluteString]) { (result, error) in
            if let error = error {
                completion(.failure(error))
                return
            }
            guard let data = result?.data as? [String: Any] else {
                completion(.failure(NSError(domain: "ScanService", code: -3, userInfo: [NSLocalizedDescriptionKey: "Invalid function response"])))
                return
            }
            completion(.success(data))
        }
    }

    // MARK: - Add Item to Firestore
    /// Writes a product item to the "items" collection in Firestore.
    /// - Parameters:
    ///   - item: Dictionary representing the item to store (should include fields like name, quantity, unit, brand, category, etc.)
    ///   - completion: Result indicating success or failure
    func addItemToFirestore(_ item: [String: Any], completion: @escaping (Result<Void, Error>) -> Void) {
        let db = Firestore.firestore()
        db.collection("items").addDocument(data: item) { error in
            if let error = error {
                completion(.failure(error))
            } else {
                completion(.success(()))
            }
        }
    }

    // MARK: - Full Pipeline (Optional convenience)
    /// Performs upload -> function call -> Firestore write in sequence.
    /// - Parameters:
    ///   - image: UIImage to process
    ///   - completion: Result with the final Firestore document ID or error
    func processImage(_ image: UIImage, completion: @escaping (Result<String, Error>) -> Void) {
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
                        // Here you would map visionResult to your item model.
                        // For demonstration, we pass the raw visionResult as the item.
                        self.addItemToFirestore(visionResult) { firestoreResult in
                            switch firestoreResult {
                            case .failure(let error):
                                completion(.failure(error))
                            case .success:
                                // In a real app, you'd return the document ID.
                                completion(.success("Item added"))
                            }
                        }
                    }
                }
            }
        }
    }
}