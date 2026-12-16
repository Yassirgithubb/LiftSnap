import Foundation

enum WeightUnit: String, Codable, CaseIterable, Identifiable {
    case kg, lb

    var id: String { rawValue }

    /// Stepper increment for this unit.
    var step: Double { self == .kg ? 2.5 : 5 }

    func toKilograms(_ value: Double) -> Double {
        self == .kg ? value : value * 0.45359237
    }
}

extension Double {
    /// "50", "52.5", "22.75" — no trailing zeros.
    var weightString: String {
        formatted(.number.precision(.fractionLength(0...2)))
    }
}
