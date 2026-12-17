import AVFoundation
import UIKit

enum VideoFrames {
    /// A few evenly spaced frames from a short clip, already upright and at most 1024 px.
    static func extract(from url: URL, count: Int = 3) async -> [UIImage] {
        let asset = AVURLAsset(url: url)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 1024, height: 1024)
        generator.requestedTimeToleranceBefore = CMTime(seconds: 0.2, preferredTimescale: 600)
        generator.requestedTimeToleranceAfter = CMTime(seconds: 0.2, preferredTimescale: 600)

        let seconds = (try? await asset.load(.duration).seconds) ?? 0
        guard seconds > 0 else { return [] }
        var frames: [UIImage] = []
        for index in 0..<count {
            let time = CMTime(seconds: seconds * (Double(index) + 0.5) / Double(count), preferredTimescale: 600)
            if let result = try? await generator.image(at: time) {
                frames.append(UIImage(cgImage: result.image))
            }
        }
        try? FileManager.default.removeItem(at: url)
        return frames
    }
}
