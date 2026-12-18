import Foundation
import SwiftData

/// Bridges SwiftData records to the pure coaching engine.
enum CoachAdapter {
    static func increment(for exercise: Exercise?, unit: WeightUnit) -> Double {
        if let step = exercise?.loadIncrement, step > 0 { return step }
        return unit.step
    }

    static func coachSet(_ set: SetRecord) -> CoachSet? {
        guard let reps = set.reps, reps > 0 else { return nil }
        return CoachSet(weight: set.weight, unitSymbol: set.unit.rawValue, reps: reps, rir: set.rir)
    }

    static func historySet(_ set: SetRecord) -> HistorySet? {
        guard let reps = set.reps, reps > 0 else { return nil }
        return HistorySet(date: set.date, weight: set.weight, reps: reps, rir: set.rir)
    }

    /// For one exercise: its sets split into sessions, oldest session first, sets oldest first.
    static func sessionsOf(_ sets: [SetRecord]) -> [[HistorySet]] {
        SessionGrouping.group(sets, date: \.date)
            .reversed()
            .map { $0.items.compactMap(historySet) }
            .filter { !$0.isEmpty }
    }

    /// Sets for a muscle: 1 per set where it's the main muscle, 0.5 where it helps
    /// ("fractional" counting, which fit hypertrophy best in Remmert 2025).
    static func fractionalSets(_ sets: [SetRecord], _ group: MuscleGroup) -> Double {
        sets.reduce(0) { $0 + ($1.exercise?.setWeight(for: group) ?? 0) }
    }

    /// Fractional sets per muscle over the last 7 days.
    static func weeklyVolume(_ sets: [SetRecord], now: Date = .now) -> [MuscleGroup: Double] {
        let recent = sets.filter { $0.date > now.addingTimeInterval(-7 * 24 * 3600) }
        var result: [MuscleGroup: Double] = [:]
        for group in MuscleGroup.allCases {
            let value = fractionalSets(recent, group)
            if value > 0 { result[group] = value }
        }
        return result
    }

    /// Your personal rep offset, learned across all exercises.
    static func personalBias(allSets: [SetRecord]) -> (bias: Double, samples: Int) {
        let byExercise = Dictionary(grouping: allSets.filter { $0.exercise != nil }) { $0.exercise!.persistentModelID }
        let sessions = byExercise.values.flatMap { sessionsOf($0) }
        return PersonalModel.repBias(sessions: sessions)
    }

    static func isPlateau(_ exercise: Exercise, prescription: Prescription) -> Bool {
        let bests = PersonalModel.sessionBests(sessionsOf(exercise.sets), defaultRIR: prescription.targetRIR)
        return PersonalModel.isPlateau(sessionBests: bests)
    }

    /// Suggestion shown right after `set` was logged. `allSets` is your whole history.
    static func suggestion(after set: SetRecord, allSets: [SetRecord],
                           prescription: Prescription = AppSettings.prescription) -> CoachSuggestion? {
        guard let input = coachSet(set), let exercise = set.exercise else { return nil }
        let upToNow = allSets.filter { $0.date <= set.date }
        let weekStart = set.date.addingTimeInterval(-7 * 24 * 3600)
        let session = SessionGrouping.group(upToNow, date: \.date).first?.items ?? [set]
        let group = exercise.muscleGroup
        let bias = personalBias(allSets: upToNow)

        let context = CoachContext(
            setsOfExerciseToday: session.filter { $0.exercise == exercise }.count,
            setsOfMuscleToday: fractionalSets(session, group),
            setsOfMuscleThisWeek: fractionalSets(upToNow.filter { $0.date > weekStart }, group),
            muscleName: group.displayName,
            increment: increment(for: exercise, unit: set.unit),
            repBias: bias.bias,
            biasSamples: bias.samples,
            plateau: isPlateau(exercise, prescription: prescription)
        )
        return SetCoach.suggest(after: input, context: context, prescription: prescription)
    }

    /// One-line plan for the next set of `exercise`, for the review screen.
    static func plan(for exercise: Exercise, allSets: [SetRecord],
                     prescription: Prescription = AppSettings.prescription, now: Date = .now) -> String? {
        let range = "\(prescription.repRange.lowerBound)–\(prescription.repRange.upperBound) reps"
        let sessions = SessionGrouping.group(exercise.sets, date: \.date)
        let open = sessions.first.flatMap {
            SessionGrouping.continues(sessionStart: $0.start, lastSet: $0.end, next: now, breaks: SessionBreaks.all) ? $0 : nil
        }

        if let open, let last = open.items.last,
           let suggestion = suggestion(after: last, allSets: allSets, prescription: prescription) {
            return "\(suggestion.headline). \(suggestion.detail)"
        }

        // New session: start from the best set of the last session on this machine.
        guard let previous = sessions.first(where: { open == nil || $0.start != open!.start }),
              let best = previous.items.max(by: { e1RM($0, prescription) < e1RM($1, prescription) }),
              let input = coachSet(best) else { return nil }
        let start = SetCoach.startingWeight(from: input, prescription: prescription,
                                            increment: increment(for: exercise, unit: best.unit))
        let unit = best.unit.rawValue
        var text = "Best set last time: \(best.summary)."
        if start > best.weight {
            text += " Go up to \(start.weightString) \(unit) for \(range)."
        } else if start < best.weight {
            text += " Start at \(start.weightString) \(unit) for \(range)."
        } else {
            text += " Stay at \(start.weightString) \(unit) and aim for one more rep."
        }
        if isPlateau(exercise, prescription: prescription) {
            text += " Plateau: no progress in 3 sessions, so add 1–2 weekly sets for this muscle or try a new rep range."
        }
        return text
    }

    private static func e1RM(_ set: SetRecord, _ p: Prescription) -> Double {
        guard let reps = set.reps else { return 0 }
        return PersonalModel.e1RM(weight: set.weight, reps: reps, rir: set.rir, defaultRIR: p.targetRIR)
    }
}
