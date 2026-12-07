import Foundation
import ImageIO
import UIKit

/// Prepares photos for the vision model (AI_SPEC §18 cost controls): at most 5 images,
/// long edge ≤ 1600 px, JPEG quality 0.7. Heavy work runs off the main thread.
enum ImageCompressor {
    static let maxImages = 5
    static let maxLongEdge: CGFloat = 1600
    static let jpegQuality: CGFloat = 0.7

    /// Raw image file data (e.g. from `PhotosPicker` / camera; HEIC, PNG, JPEG) → JPEG data.
    /// Unreadable images are skipped.
    static func jpegData(fromImageData images: [Data]) async -> [Data] {
        let batch = Array(images.prefix(maxImages))
        return await Task.detached(priority: .userInitiated) {
            batch.compactMap { ImageCompressor.compress(imageData: $0) }
        }.value
    }

    /// `UIImage`s (e.g. from `UIImagePickerController`) → JPEG data.
    static func jpegData(from images: [UIImage]) async -> [Data] {
        let batch = Array(images.prefix(maxImages))
        return await Task.detached(priority: .userInitiated) {
            batch.compactMap { ImageCompressor.compress(image: $0) }
        }.value
    }

    /// Synchronous single-image variant. Prefer the async APIs on the main thread.
    static func compress(imageData: Data) -> Data? {
        let sourceOptions: [CFString: Any] = [kCGImageSourceShouldCache: false]
        guard let source = CGImageSourceCreateWithData(imageData as CFData, sourceOptions as CFDictionary) else { return nil }
        // Decodes straight to the target size and applies the EXIF orientation.
        let thumbnailOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: Int(maxLongEdge)
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbnailOptions as CFDictionary) else { return nil }
        return UIImage(cgImage: cgImage).jpegData(compressionQuality: jpegQuality)
    }

    static func compress(image: UIImage) -> Data? {
        let pixelWidth = image.size.width * image.scale
        let pixelHeight = image.size.height * image.scale
        let longEdge = max(pixelWidth, pixelHeight)
        guard longEdge > 0 else { return nil }
        guard longEdge > maxLongEdge else { return image.jpegData(compressionQuality: jpegQuality) }

        let factor = maxLongEdge / longEdge
        let targetSize = CGSize(width: (pixelWidth * factor).rounded(), height: (pixelHeight * factor).rounded())
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: targetSize, format: format)
        return renderer.jpegData(withCompressionQuality: jpegQuality) { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
    }
}
