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
    /// Older versions stored helper muscles here. Superseded by `pattern`, kept so old data loads.
    var secondaryMusclesRaw: [String] = []
    /// The movement (e.g. "inclinePress"), which decides which muscle parts each set counts for.
    var patternRaw: String?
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

    /// The movement, as chosen or recognised, else guessed from the name.
    var pattern: MovementPattern? {
        get { patternRaw.flatMap(MovementPattern.init(rawValue:)) ?? MovementPattern.guess(name: name) }
        set { patternRaw = newValue?.rawValue }
    }

    /// How much one set counts for each muscle part (research-based, see MuscleMap).
    var credits: [MuscleRegion: Double] { MuscleCredit.credits(pattern: pattern, group: muscleGroup) }

    /// One set's credit for a whole muscle group: 1, 0.5 or 0.
    func setWeight(for group: MuscleGroup) -> Double {
        if group == muscleGroup { return 1 }
        return MuscleCredit.groupCredit(credits, group)
    }

    var latestSet: SetRecord? {
        sets.max { $0.date < $1.date }
    }

    var bestSet: SetRecord? {
        sets.max { $0.weightInKg < $1.weightInKg }
    }
}
