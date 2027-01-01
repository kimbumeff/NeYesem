import NeYesemCore
import SwiftUI
import UIKit
import Vision

/// What a photo scan reads: shelves/packages (`photo`) or a grocery receipt (`receipt`).
/// Drives texts, limits and which AI call `ScanFlowView` makes.
enum ScanMode: Equatable, Sendable {
    case photo
    case receipt

    var feature: AIFeature {
        switch self {
        case .photo: return .photoScan
        case .receipt: return .receiptScan
        }
    }

    var navigationTitle: String {
        switch self {
        case .photo: return String(appLocalized: "Fotoğrafla Tara")
        case .receipt: return String(appLocalized: "Fişten Ekle")
        }
    }

    var headline: String {
        switch self {
        case .photo: return String(appLocalized: "Fotoğraftan ekle")
        case .receipt: return String(appLocalized: "Fişi okut, gerisini bize bırak")
        }
    }

    var intro: String {
        switch self {
        case .photo:
            return String(appLocalized: "Dolabının, buzdolabının ya da market poşetinin fotoğrafını çek. Ürünleri biz bulalım, eklemeden önce sen kontrol et.")
        case .receipt:
            return String(appLocalized: "Market fişinin fotoğrafını çek. Gıda satırlarını okuyup miktarlarıyla listeleriz; deterjan, poşet gibi şeyleri atlarız.")
        }
    }

    var emojis: [String] {
        switch self {
        case .photo: return ["🥛", "🍅", "🥚", "🧀"]
        case .receipt: return ["🧾", "🥖", "🍋", "🧈"]
        }
    }

    var symbol: String {
        switch self {
        case .photo: return "camera.viewfinder"
        case .receipt: return "doc.text.viewfinder"
        }
    }

    var maxPhotos: Int {
        switch self {
        case .photo: return 5
        case .receipt: return 3
        }
    }

    var limitNote: String {
        switch self {
        case .photo: return String(appLocalized: "En fazla \(maxPhotos) fotoğraf. Etiketler okunur olursa miktarları da doldururuz.")
        case .receipt: return String(appLocalized: "Uzun fişi en fazla \(maxPhotos) parçada çekebilirsin. Fiş düz ve aydınlık olursa daha iyi okuruz.")
        }
    }

    var scanningText: String {
        switch self {
        case .photo: return String(appLocalized: "Fotoğraflar inceleniyor…")
        case .receipt: return String(appLocalized: "Fiş okunuyor…")
        }
    }

    var analyticsSource: String {
        switch self {
        case .photo: return "photo_scan"
        case .receipt: return "receipt"
        }
    }

    func startTitle(photoCount: Int) -> String {
        switch self {
        case .photo: return photoCount == 0 ? String(appLocalized: "Tara") : String(appLocalized: "\(photoCount) fotoğrafı tara")
        case .receipt: return photoCount <= 1 ? String(appLocalized: "Fişi oku") : String(appLocalized: "\(photoCount) parçayı oku")
        }
    }
}

// MARK: - Image preparation

/// Downscales photos before upload (max 1600 px on the long edge, JPEG quality 0.7, AI_SPEC §18).
enum ScanImageDownscaler {
    static let maxDimension: CGFloat = 1600
    static let quality: CGFloat = 0.7

    static func jpegData(from images: [UIImage]) async -> [Data] {
        await Task.detached(priority: .userInitiated) {
            images.compactMap { ScanImageDownscaler.jpeg($0) }
        }.value
    }

    static func jpeg(_ image: UIImage) -> Data? {
        let width = image.size.width * image.scale
        let height = image.size.height * image.scale
        let longest = max(width, height)
        guard longest > 0 else { return nil }
        let factor = min(1, maxDimension / longest)
        let target = CGSize(width: (width * factor).rounded(), height: (height * factor).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: target, format: format)
        return renderer.jpegData(withCompressionQuality: quality) { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
    }
}

// MARK: - Camera

/// Minimal camera capture. Only shown when the device has a camera.
struct ScanCameraPicker: UIViewControllerRepresentable {
    let onCapture: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.allowsEditing = false
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onCapture: onCapture, onFinish: { dismiss() })
    }

    @MainActor
    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        private let onCapture: (UIImage) -> Void
        private let onFinish: () -> Void

        init(onCapture: @escaping (UIImage) -> Void, onFinish: @escaping () -> Void) {
            self.onCapture = onCapture
            self.onFinish = onFinish
        }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            if let image = info[.originalImage] as? UIImage {
                onCapture(image)
            }
            onFinish()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onFinish()
        }
    }
}

/// A separate, local-only reader. Never pass arbitrary receipt lines to the pantry.
actor PrintedFoodReader {
    func read(_ images: [Data], names: [String: IngredientGuide]) -> [ScannedItem] {
        var lines: [String] = []
        for image in images {
            guard !Task.isCancelled else { return [] }
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = false
            if let supported = try? request.supportedRecognitionLanguages() {
                let languages = supported.filter { $0.hasPrefix("tr") || $0.hasPrefix("en-") }
                if !languages.isEmpty { request.recognitionLanguages = languages }
            }
            do {
                try VNImageRequestHandler(data: image, options: [:]).perform([request])
            } catch { continue }
            for row in (request.results ?? []).prefix(180) {
                if let match = row.topCandidates(1).first, match.confidence >= 0.65 {
                    lines.append(match.string)
                }
            }
        }
        return Self.candidates(lines, names: names)
    }

    static func candidates(_ lines: [String], names: [String: IngredientGuide]) -> [ScannedItem] {
        var seen = Set<String>()
        var items: [ScannedItem] = []
        for line in lines where line.count <= 96 {
            // Allow a receipt price or a printed package size, never a qualifier like "milk free".
            let words = line.split(whereSeparator: \.isWhitespace)
            let product = words.prefix { !$0.contains(where: \.isNumber) }
            let suffix = words.dropFirst(product.count)
            guard suffix.allSatisfy({ word in
                ["kg","g","gr","ml","l","tl","₺","€","$"].contains(word.lowercased()) ||
                word.allSatisfy { $0.isNumber || ".,*%₺€$".contains($0) }
            }) else { continue }
            let key = TextSearch.fold(product.joined(separator: " "))
            guard !key.isEmpty, let guide = names[key],
                  seen.insert(guide.name).inserted else { continue }
            items.append(ScannedItem(normalizedName: guide.name, displayName: IngredientNames.display(guide.name),
                                     quantity: nil, unit: nil, brand: nil, category: guide.category, confidence: 0.5))
            if items.count == 50 { break }
        }
        return items
    }
}
