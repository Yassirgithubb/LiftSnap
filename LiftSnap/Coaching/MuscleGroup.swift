import Foundation

enum MuscleGroup: String, Codable, CaseIterable, Identifiable {
    case chest, back, shoulders, biceps, triceps, legs, glutes, core, other

    var id: String { rawValue }

    var displayName: String { rawValue.capitalized }

    var symbol: String {
        switch self {
        case .chest: "figure.strengthtraining.traditional"
        case .back: "figure.rower"
        case .shoulders: "figure.arms.open"
        case .biceps: "dumbbell"
        case .triceps: "dumbbell.fill"
        case .legs: "figure.step.training"
        case .glutes: "figure.cross.training"
        case .core: "figure.core.training"
        case .other: "figure.mixed.cardio"
        }
    }

    /// Lenient parsing for values coming back from the vision model.
    init(lenient value: String?) {
        let v = (value ?? "").lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        if let exact = MuscleGroup(rawValue: v) {
            self = exact
            return
        }
        switch v {
        case "pecs", "pectorals": self = .chest
        case "lats", "upper back", "lower back": self = .back
        case "delts", "deltoids": self = .shoulders
        case "quads", "quadriceps", "hamstrings", "calves", "adductors", "abductors": self = .legs
        case "glute", "hips": self = .glutes
        case "abs", "abdominals", "obliques": self = .core
        default: self = .other
        }
    }
}
