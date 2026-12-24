import Foundation

/// The fixed list of exercises you can log. Manual entry and photo recognition both pick from
/// it, so the same exercise never ends up under two names.
struct CatalogExercise: Identifiable, Hashable {
    var name: String
    var pattern: MovementPattern
    /// Plate-loaded or barbell: the load is split over two sides.
    var twoSided: Bool = false
    var id: String { name }
    var group: MuscleGroup { pattern.group }
}

enum ExerciseCatalog {
    static let all: [CatalogExercise] = [
        // Chest
        CatalogExercise(name: "Chest Press Machine", pattern: .flatPress),
        CatalogExercise(name: "Plate-Loaded Chest Press", pattern: .flatPress, twoSided: true),
        CatalogExercise(name: "Bench Press", pattern: .flatPress, twoSided: true),
        CatalogExercise(name: "Smith Machine Bench Press", pattern: .flatPress, twoSided: true),
        CatalogExercise(name: "Dumbbell Bench Press", pattern: .flatPress, twoSided: true),
        CatalogExercise(name: "Push-Up", pattern: .flatPress),
        CatalogExercise(name: "Incline Chest Press Machine", pattern: .inclinePress),
        CatalogExercise(name: "Incline Bench Press", pattern: .inclinePress, twoSided: true),
        CatalogExercise(name: "Incline Dumbbell Press", pattern: .inclinePress, twoSided: true),
        CatalogExercise(name: "Smith Machine Incline Press", pattern: .inclinePress, twoSided: true),
        CatalogExercise(name: "Decline Chest Press", pattern: .declinePress),
        CatalogExercise(name: "Dips", pattern: .declinePress),
        CatalogExercise(name: "Assisted Dip Machine", pattern: .declinePress),
        CatalogExercise(name: "Pec Deck", pattern: .chestFly),
        CatalogExercise(name: "Cable Fly", pattern: .chestFly),
        CatalogExercise(name: "Dumbbell Fly", pattern: .chestFly, twoSided: true),
        // Shoulders
        CatalogExercise(name: "Shoulder Press Machine", pattern: .shoulderPress),
        CatalogExercise(name: "Dumbbell Shoulder Press", pattern: .shoulderPress, twoSided: true),
        CatalogExercise(name: "Overhead Press", pattern: .shoulderPress, twoSided: true),
        CatalogExercise(name: "Lateral Raise Machine", pattern: .lateralRaise),
        CatalogExercise(name: "Dumbbell Lateral Raise", pattern: .lateralRaise, twoSided: true),
        CatalogExercise(name: "Cable Lateral Raise", pattern: .lateralRaise),
        CatalogExercise(name: "Rear Delt Machine", pattern: .rearDeltFly),
        CatalogExercise(name: "Face Pull", pattern: .rearDeltFly),
        CatalogExercise(name: "Shrug Machine", pattern: .shrug),
        CatalogExercise(name: "Dumbbell Shrug", pattern: .shrug, twoSided: true),
        // Back
        CatalogExercise(name: "Lat Pulldown", pattern: .pulldown),
        CatalogExercise(name: "Close-Grip Pulldown", pattern: .pulldown),
        CatalogExercise(name: "Pull-Up", pattern: .pulldown),
        CatalogExercise(name: "Assisted Pull-Up Machine", pattern: .pulldown),
        CatalogExercise(name: "Seated Cable Row", pattern: .row),
        CatalogExercise(name: "Chest-Supported Row Machine", pattern: .row),
        CatalogExercise(name: "Plate-Loaded Row", pattern: .row, twoSided: true),
        CatalogExercise(name: "T-Bar Row", pattern: .row, twoSided: true),
        CatalogExercise(name: "Barbell Row", pattern: .row, twoSided: true),
        CatalogExercise(name: "Dumbbell Row", pattern: .row),
        CatalogExercise(name: "Straight-Arm Pulldown", pattern: .pullover),
        CatalogExercise(name: "Pullover Machine", pattern: .pullover),
        CatalogExercise(name: "Back Extension", pattern: .backExtension),
        // Arms
        CatalogExercise(name: "Biceps Curl Machine", pattern: .bicepsCurl),
        CatalogExercise(name: "Dumbbell Curl", pattern: .bicepsCurl, twoSided: true),
        CatalogExercise(name: "Barbell Curl", pattern: .bicepsCurl, twoSided: true),
        CatalogExercise(name: "Cable Curl", pattern: .bicepsCurl),
        CatalogExercise(name: "Preacher Curl", pattern: .bicepsCurl),
        CatalogExercise(name: "Hammer Curl", pattern: .hammerCurl, twoSided: true),
        CatalogExercise(name: "Triceps Pushdown", pattern: .tricepsPushdown),
        CatalogExercise(name: "Triceps Extension Machine", pattern: .tricepsPushdown),
        CatalogExercise(name: "Triceps Dip Machine", pattern: .tricepsPushdown),
        CatalogExercise(name: "Overhead Cable Triceps Extension", pattern: .overheadTricepsExtension),
        CatalogExercise(name: "Overhead Dumbbell Triceps Extension", pattern: .overheadTricepsExtension),
        CatalogExercise(name: "Skull Crusher", pattern: .overheadTricepsExtension, twoSided: true),
        // Legs
        CatalogExercise(name: "Leg Press", pattern: .legPress, twoSided: true),
        CatalogExercise(name: "Seated Leg Press Machine", pattern: .legPress),
        CatalogExercise(name: "Hack Squat", pattern: .squat, twoSided: true),
        CatalogExercise(name: "Back Squat", pattern: .squat, twoSided: true),
        CatalogExercise(name: "Smith Machine Squat", pattern: .squat, twoSided: true),
        CatalogExercise(name: "Pendulum Squat", pattern: .squat, twoSided: true),
        CatalogExercise(name: "Goblet Squat", pattern: .squat),
        CatalogExercise(name: "Bulgarian Split Squat", pattern: .lunge, twoSided: true),
        CatalogExercise(name: "Walking Lunge", pattern: .lunge, twoSided: true),
        CatalogExercise(name: "Leg Extension", pattern: .legExtension),
        CatalogExercise(name: "Seated Leg Curl", pattern: .legCurl),
        CatalogExercise(name: "Lying Leg Curl", pattern: .legCurl),
        CatalogExercise(name: "Romanian Deadlift", pattern: .hipHinge, twoSided: true),
        CatalogExercise(name: "Deadlift", pattern: .hipHinge, twoSided: true),
        CatalogExercise(name: "Hip Thrust", pattern: .hipThrust, twoSided: true),
        CatalogExercise(name: "Hip Thrust Machine", pattern: .hipThrust),
        CatalogExercise(name: "Glute Bridge", pattern: .hipThrust, twoSided: true),
        CatalogExercise(name: "Hip Abduction Machine", pattern: .hipAbduction),
        CatalogExercise(name: "Hip Adduction Machine", pattern: .hipAdduction),
        CatalogExercise(name: "Standing Calf Raise", pattern: .calfRaise),
        CatalogExercise(name: "Seated Calf Raise", pattern: .calfRaise),
        // Core
        CatalogExercise(name: "Ab Crunch Machine", pattern: .crunch),
        CatalogExercise(name: "Cable Crunch", pattern: .crunch),
        CatalogExercise(name: "Hanging Leg Raise", pattern: .crunch),
        CatalogExercise(name: "Rotary Torso Machine", pattern: .obliqueTwist),
    ]

    static var names: [String] { all.map(\.name) }

    static func find(_ name: String) -> CatalogExercise? {
        let key = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return all.first { $0.name.caseInsensitiveCompare(key) == .orderedSame }
    }

    /// Catalog entries for a muscle group, in list order.
    static func of(_ group: MuscleGroup) -> [CatalogExercise] { all.filter { $0.group == group } }

    /// Closest catalog entry for an older free-text name, e.g. "Chest Press" → "Chest Press Machine".
    static func closest(to name: String) -> CatalogExercise? {
        if let exact = find(name) { return exact }
        let lower = name.lowercased()
        if let contained = all.first(where: { $0.name.lowercased().contains(lower) || lower.contains($0.name.lowercased()) }) {
            return contained
        }
        guard let pattern = MovementPattern.guess(name: name) else { return nil }
        return all.first { $0.pattern == pattern }
    }
}
