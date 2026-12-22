import UIKit

struct RecognitionResult: Equatable {
    struct Alternative: Equatable, Hashable {
        var machineName: String
        var muscleGroup: MuscleGroup
    }

    var machineName: String
    var muscleGroup: MuscleGroup
    /// The movement, which decides how sets count for each muscle part.
    var movement: MovementPattern?
    /// Other exercises the photo could be, when the model isn't sure.
    var alternatives: [Alternative] = []
    /// Load split evenly over two sides (plate-loaded, barbell).
    var twoSided: Bool = false
    var perSideWeight: Double?
    /// nil when the weight couldn't be read reliably. Never a guess.
    var weight: Double?
    var unit: WeightUnit?
    var machineConfidence: Double
    var weightConfidence: Double
    /// Short explanation of what the model saw, shown to the user.
    var notes: String

    var confidence: Double {
        min(machineConfidence, weight == nil ? 0 : weightConfidence)
    }
}

protocol MachineRecognitionService {
    /// One photo, or a few frames from a short clip. `knownMachines` are names the user
    /// has logged before, so the same machine keeps the same name.
    func analyze(images: [UIImage], knownMachines: [String]) async throws -> RecognitionResult
}

extension MachineRecognitionService {
    func analyze(image: UIImage) async throws -> RecognitionResult {
        try await analyze(images: [image], knownMachines: [])
    }
}

enum RecognitionError: LocalizedError {
    case missingAPIKey
    case imageEncodingFailed
    case offline
    case timeout
    case network(String)
    case http(status: Int, message: String)
    case refused
    case invalidResponse(String)

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            "No API key yet. Add your Anthropic API key in Settings."
        case .imageEncodingFailed:
            "Couldn't process the photo. Try taking it again."
        case .offline:
            "You're offline. Fill in the set by hand or try again when you have signal."
        case .timeout:
            "The recognition took too long. Try again."
        case .network(let message):
            "Network error: \(message)"
        case .http(let status, let message):
            switch status {
            case 401: "Your API key was rejected. Check it in Settings."
            case 402, 403: "The API refused the request: \(message)"
            case 429: "Too many requests right now. Wait a moment and try again."
            case 500...599: "The recognition service is busy (\(status)). Try again in a moment."
            default: "API error \(status): \(message)"
            }
        case .refused:
            "The model declined to analyse this photo. Fill in the set by hand."
        case .invalidResponse(let detail):
            "Couldn't read the recognition result (\(detail))."
        }
    }
}
