import UIKit

enum ImageProcessing {
    static let maxDimension: CGFloat = 1024
    static let jpegQuality: CGFloat = 0.7

    /// Scales the image so its longest side is at most `maxDimension` and bakes in the
    /// orientation (camera photos are often stored rotated with an EXIF flag).
    static func resized(_ image: UIImage, maxDimension: CGFloat = maxDimension) -> UIImage {
        let size = image.size
        let longest = max(size.width, size.height)
        guard longest > 0 else { return image }
        let scale = min(1, maxDimension / longest)
        let newSize = CGSize(width: (size.width * scale).rounded(), height: (size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        return UIGraphicsImageRenderer(size: newSize, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
    }

    /// Compressed JPEG (max 1024 px, quality 0.7) used both for the API and for storage.
    static func jpegData(for image: UIImage) -> Data? {
        resized(image).jpegData(compressionQuality: jpegQuality)
    }
}
