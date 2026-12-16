import Foundation
import SwiftData

/// Bridges SwiftData records to the pure `SetCoach` engine.
enum CoachAdapter {
    static func increment(for exercise: Exercise?, unit: WeightUnit) -> Double {
        if let step = exercise?.loadIncrement, step > 0 { return step }
        return unit.step
    }

    static func coachSet(_ set: SetRecord) -> CoachSet? {
        guard let reps = set.reps, reps > 0 else { return nil }
        return CoachSet(weight: set.weight, unitSymbol: set.unit.rawValue, reps: reps, rir: set.rir)
    }

    /// Suggestion shown right after `set` was logged. `recentSets` should cover at least the last 7 days.
    static func suggestion(after set: SetRecord, recentSets: [SetRecord],
                           prescription: Prescription = AppSettings.prescription) -> CoachSuggestion? {
        guard let input = coachSet(set), let exercise = set.exercise else { return nil }
        let calendar = Calendar.current
        let weekStart = set.date.addingTimeInterval(-7 * 24 * 3600)
        let upToNow = recentSets.filter { $0.date <= set.date }
        let today = upToNow.filter { calendar.isDate($0.date, inSameDayAs: set.date) }
        let group = exercise.muscleGroup

        let context = CoachContext(
            setsOfExerciseToday: today.filter { $0.exercise == exercise }.count,
            setsOfMuscleToday: today.filter { $0.exercise?.muscleGroup == group }.count,
            setsOfMuscleThisWeek: upToNow.filter { $0.date > weekStart && $0.exercise?.muscleGroup == group }.count,
            muscleName: group.displayName,
            increment: increment(for: exercise, unit: set.unit)
        )
        return SetCoach.suggest(after: input, context: context, prescription: prescription)
    }

    /// A one-line plan for the next set of `exercise`, for the review screen.
    static func plan(for exercise: Exercise, prescription: Prescription = AppSettings.prescription) -> String? {
        let calendar = Calendar.current
        let sorted = exercise.sets.sorted { $0.date > $1.date }
        let range = "\(prescription.repRange.lowerBound)–\(prescription.repRange.upperBound) reps"

        if let lastToday = sorted.first(where: { calendar.isDateInToday($0.date) }),
           let suggestion = suggestion(after: lastToday, recentSets: exercise.sets, prescription: prescription) {
            return "\(suggestion.headline). \(suggestion.detail)"
        }
        guard let previous = sorted.first(where: { !calendar.isDateInToday($0.date) }),
              let input = coachSet(previous) else { return nil }
        let start = SetCoach.startingWeight(from: input, prescription: prescription,
                                            increment: increment(for: exercise, unit: previous.unit))
        let unit = previous.unit.rawValue
        let last = "Last time: \(previous.summary)."
        if start > previous.weight {
            return "\(last) Today go up to \(start.weightString) \(unit) for \(range)."
        } else if start < previous.weight {
            return "\(last) Today start at \(start.weightString) \(unit) for \(range)."
        }
        return "\(last) Today stay at \(start.weightString) \(unit) and aim for one more rep."
    }
}
