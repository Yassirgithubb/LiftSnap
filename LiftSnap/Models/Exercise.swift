import Foundation
import SwiftData

@Model
final class Exercise {
    /// Display name, e.g. "Chest Press".
    var name: String
    /// Stored as a raw string so SwiftData predicates stay simple.
    var muscleGroupRaw: String
    /// The machine as recognised from the photo (often the same as `name`).
    var machineName: String
    var createdAt: Date
    /// Smallest weight step on this machine (e.g. 5 kg). nil = default for the unit.
    var loadIncrement: Double?

    @Relationship(deleteRule: .cascade, inverse: \SetRecord.exercise)
    var sets: [SetRecord] = []

    init(name: String, muscleGroup: MuscleGroup, machineName: String) {
        self.name = name
        self.muscleGroupRaw = muscleGroup.rawValue
        self.machineName = machineName
        self.createdAt = .now
    }

    var muscleGroup: MuscleGroup {
        get { MuscleGroup(rawValue: muscleGroupRaw) ?? .other }
        set { muscleGroupRaw = newValue.rawValue }
    }

    var latestSet: SetRecord? {
        sets.max { $0.date < $1.date }
    }

    var bestSet: SetRecord? {
        sets.max { $0.weightInKg < $1.weightInKg }
    }
}
