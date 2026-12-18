import UIKit
import Vision

/// Remembers what each machine at your gym looks like, on the phone, using Apple's
/// Vision image feature prints. No network and no API key needed.
enum GymMemory {
    /// How many reference looks to keep per machine.
    static let maxPrintsPerMachine = 6
    /// Feature-print distance below which two photos count as the same machine.
    /// Tuned conservatively; the review screen still lets you correct it.
    static let matchThreshold: Float = 0.75

    struct Match {
        let exercise: Exercise
        let distance: Float
        /// 0...1, shown like recognition confidence.
        let confidence: Double
    }

    static func featurePrint(for image: UIImage) -> VNFeaturePrintObservation? {
        guard let cgImage = ImageProcessing.resized(image, maxDimension: 512).cgImage else { return nil }
        let request = VNGenerateImageFeaturePrintRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        do {
            try handler.perform([request])
        } catch {
            return nil
        }
        return request.results?.first
    }

    static func featurePrints(for images: [UIImage]) async -> [VNFeaturePrintObservation] {
        await Task.detached(priority: .userInitiated) {
            images.compactMap { GymMemory.featurePrint(for: $0) }
        }.value
    }

    static func prints(of exercise: Exercise) -> [VNFeaturePrintObservation] {
        guard let data = exercise.featurePrintData else { return [] }
        return (try? NSKeyedUnarchiver.unarchivedArrayOfObjects(ofClass: VNFeaturePrintObservation.self, from: data)) ?? []
    }

    /// Adds new looks of this machine, keeping the most recent ones.
    static func remember(_ newPrints: [VNFeaturePrintObservation], for exercise: Exercise) {
        guard !newPrints.isEmpty else { return }
        let all = Array((prints(of: exercise) + newPrints).suffix(maxPrintsPerMachine))
        exercise.featurePrintData = try? NSKeyedArchiver.archivedData(withRootObject: all, requiringSecureCoding: true)
    }

    /// Machines that look close to the photo, closest first, even when no single one is a
    /// clear match. Used to offer choices when the exercise is ambiguous.
    static func candidates(for photoPrints: [VNFeaturePrintObservation], among exercises: [Exercise], limit: Int = 3) -> [Exercise] {
        scored(photoPrints, exercises)
            .filter { $0.1 < matchThreshold * 1.25 }
            .prefix(limit)
            .map(\.0)
    }

    private static func scored(_ photoPrints: [VNFeaturePrintObservation], _ exercises: [Exercise]) -> [(Exercise, Float)] {
        var result: [(Exercise, Float)] = []
        for exercise in exercises {
            let known = prints(of: exercise)
            guard !known.isEmpty else { continue }
            var best = Float.greatestFiniteMagnitude
            for a in photoPrints {
                for b in known {
                    var distance: Float = 0
                    if (try? a.computeDistance(&distance, to: b)) != nil {
                        best = min(best, distance)
                    }
                }
            }
            if best < .greatestFiniteMagnitude { result.append((exercise, best)) }
        }
        return result.sorted { $0.1 < $1.1 }
    }

    static func bestMatch(for photoPrints: [VNFeaturePrintObservation], among exercises: [Exercise]) -> Match? {
        guard !photoPrints.isEmpty else { return nil }
        let ranked = scored(photoPrints, exercises)
        guard let first = ranked.first, first.1 < matchThreshold else { return nil }
        // Ambiguous if the runner-up is almost as close.
        if ranked.count > 1, ranked[1].1 < first.1 * 1.1 { return nil }
        let confidence = Double(max(0, min(1, 1 - first.1 / matchThreshold))) * 0.5 + 0.5
        return Match(exercise: first.0, distance: first.1, confidence: confidence)
    }
}
