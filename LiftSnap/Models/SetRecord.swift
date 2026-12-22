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
    /// Reps in reserve: how many more reps were possible at the end of the set. 5 = "5 or more".
    var rir: Int?
    @Attribute(.externalStorage) var photo: Data?
    /// 0...1, how sure the recognition was. 1 for manual / repeated sets.
    var confidence: Double
    /// A lighter drop right after the previous set, with no rest. Counted as part of that set.
    var isDropSet: Bool = false

    /// Set `exercise` after inserting the record into a context.
    init(date: Date = .now, weight: Double, unit: WeightUnit, reps: Int?, rir: Int? = nil, photo: Data?, confidence: Double) {
        self.id = UUID()
        self.date = date
        self.weight = weight
        self.unitRaw = unit.rawValue
        self.reps = reps
        self.rir = rir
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
        if let rir { text += " (\(rir == 5 ? "5+" : String(rir)) left)" }
        return isDropSet ? "↳ drop " + text : text
    }
}
