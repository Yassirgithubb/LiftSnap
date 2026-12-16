import Foundation
import SwiftData

@Model
final class SetRecord {
    var id: UUID
    var date: Date
    var exercise: Exercise?
    var weight: Double
    var unitRaw: String
    var reps: Int?
    @Attribute(.externalStorage) var photo: Data?
    /// 0...1, how sure the recognition was. 1 for manual / repeated sets.
    var confidence: Double

    /// Set `exercise` after inserting the record into a context.
    init(date: Date = .now, weight: Double, unit: WeightUnit, reps: Int?, photo: Data?, confidence: Double) {
        self.id = UUID()
        self.date = date
        self.weight = weight
        self.unitRaw = unit.rawValue
        self.reps = reps
        self.photo = photo
        self.confidence = confidence
    }

    var unit: WeightUnit {
        get { WeightUnit(rawValue: unitRaw) ?? .kg }
        set { unitRaw = newValue.rawValue }
    }

    var weightInKg: Double { unit.toKilograms(weight) }

    var weightText: String { "\(weight.weightString) \(unit.rawValue)" }

    var summary: String {
        var text = weightText
        if let reps { text += " × \(reps)" }
        return text
    }
}
