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
    /// Seat height, pin positions… whatever you want to remember for this machine.
    var setupNotes: String = ""
    /// Archived Vision feature prints: what this machine looks like (gym memory).
    @Attribute(.externalStorage) var featurePrintData: Data?
    /// Other muscle groups this exercise works (raw values). Counted as half sets.
    var secondaryMusclesRaw: [String] = []
    /// Plate-loaded / two-sided: the weight you enter is per side and is doubled.
    var isTwoSided: Bool = false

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

    var secondaryMuscles: [MuscleGroup] {
        get { secondaryMusclesRaw.compactMap(MuscleGroup.init(rawValue:)).filter { $0 != muscleGroup } }
        set { secondaryMusclesRaw = newValue.filter { $0 != muscleGroup }.map(\.rawValue) }
    }

    /// 1 for the primary muscle, 0.5 for secondary muscles, 0 otherwise.
    func setWeight(for group: MuscleGroup) -> Double {
        if group == muscleGroup { return 1 }
        return secondaryMuscles.contains(group) ? 0.5 : 0
    }

    var latestSet: SetRecord? {
        sets.max { $0.date < $1.date }
    }

    var bestSet: SetRecord? {
        sets.max { $0.weightInKg < $1.weightInKg }
    }
}
