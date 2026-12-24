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

    /// Sets for a muscle group, using research-based credit per exercise (1, 0.5 or 0;
    /// see MuscleMap). A drop set counts as part of the set before it, not as a new set.
    static func fractionalSets(_ sets: [SetRecord], _ group: MuscleGroup) -> Double {
        sets.reduce(0) { $0 + ($1.isDropSet ? 0 : ($1.exercise?.setWeight(for: group) ?? 0)) }
    }

    /// Credited sets per muscle group over the last 7 days.
    static func weeklyVolume(_ sets: [SetRecord], now: Date = .now) -> [MuscleGroup: Double] {
        let recent = sets.filter { $0.date > now.addingTimeInterval(-7 * 24 * 3600) }
        var result: [MuscleGroup: Double] = [:]
        for group in MuscleGroup.allCases {
            let value = fractionalSets(recent, group)
            if value > 0 { result[group] = value }
        }
        return result
    }

    /// Credited sets per muscle part over the last 7 days, for the body.
    static func weeklyRegionVolume(_ sets: [SetRecord], now: Date = .now) -> [MuscleRegion: Double] {
        var result: [MuscleRegion: Double] = [:]
        for set in sets where !set.isDropSet && set.date > now.addingTimeInterval(-7 * 24 * 3600) {
            for (region, credit) in set.exercise?.credits ?? [:] where credit > 0 {
                result[region, default: 0] += credit
            }
        }
        return result
    }

    /// For each muscle part trained in the last few days: when it was trained and when it's ready
    /// again (MuscleRecovery). Parts past their recovery time are left out.
    static func recovering(_ sets: [SetRecord], now: Date = .now) -> [MuscleRegion: MuscleRecovery.Status] {
        var trainings: [MuscleRegion: [(date: Date, toFailure: Bool)]] = [:]
        for set in sets where set.date > now.addingTimeInterval(-5 * 24 * 3600) && set.date <= now {
            for (region, credit) in set.exercise?.credits ?? [:] where credit > 0 {
                trainings[region, default: []].append((set.date, set.rir == 0 || set.isDropSet))
            }
        }
        var result: [MuscleRegion: MuscleRecovery.Status] = [:]
        for (region, list) in trainings {
            if let status = MuscleRecovery.status(for: region, trainings: list), status.isRecovering(at: now) {
                result[region] = status
            }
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
        guard let exercise = set.exercise else { return nil }
        let upToNow = allSets.filter { $0.date <= set.date }
        let weekStart = set.date.addingTimeInterval(-7 * 24 * 3600)
        let session = SessionGrouping.group(upToNow, date: \.date).first?.items ?? [set]
        // After a drop set, plan the next set from the full set it dropped from.
        let base = set.isDropSet
            ? session.last { $0.exercise == exercise && !$0.isDropSet && $0.date <= set.date } ?? set
            : set
        guard let input = coachSet(base) else { return nil }
        let group = exercise.muscleGroup
        let bias = personalBias(allSets: upToNow)

        let context = CoachContext(
            setsOfExerciseToday: session.filter { $0.exercise == exercise && !$0.isDropSet }.count,
            setsOfMuscleToday: fractionalSets(session, group),
            setsOfMuscleThisWeek: fractionalSets(upToNow.filter { $0.date > weekStart }, group),
            muscleName: group.displayName,
            increment: increment(for: exercise, unit: base.unit),
            repBias: bias.bias,
            biasSamples: bias.samples,
            plateau: isPlateau(exercise, prescription: prescription)
        )
        return SetCoach.suggest(after: input, context: context, prescription: prescription)
    }

    /// What you did on this exercise in your last session before the current one.
    struct LastTime {
        var date: Date
        /// Oldest first, drops included.
        var sets: [SetRecord]
        var workingSets: Int
        /// Weight to start with today, from your best set last time.
        var startWeight: Double?
        var unit: WeightUnit
        var advice: String
    }

    static func lastTime(for exercise: Exercise, prescription: Prescription = AppSettings.prescription,
                         now: Date = .now) -> LastTime? {
        let sessions = SessionGrouping.group(exercise.sets, date: \.date)
        let open = sessions.first.flatMap {
            SessionGrouping.continues(sessionStart: $0.start, lastSet: $0.end, next: now, breaks: SessionBreaks.all) ? $0 : nil
        }
        guard let previous = sessions.first(where: { open == nil || $0.start != open!.start }),
              let last = previous.items.last else { return nil }
        let working = previous.items.filter { !$0.isDropSet }
        let range = "\(prescription.repRange.lowerBound)–\(prescription.repRange.upperBound) reps"
        let unit = last.unit
        guard let best = working.max(by: { e1RM($0, prescription) < e1RM($1, prescription) }),
              let input = coachSet(best) else {
            return LastTime(date: previous.start, sets: previous.items, workingSets: working.count,
                            startWeight: last.weight, unit: unit, advice: "Start where you left off.")
        }
        let start = SetCoach.startingWeight(from: input, prescription: prescription,
                                            increment: increment(for: exercise, unit: best.unit))
        var advice: String
        if start > best.weight {
            advice = "You beat your target last time, so go up to \(start.weightString) \(unit.rawValue) for \(range)."
        } else if start < best.weight {
            advice = "Last time was too hard, so start at \(start.weightString) \(unit.rawValue) for \(range)."
        } else {
            advice = "Keep \(start.weightString) \(unit.rawValue) and try to beat \(best.reps ?? 0) reps."
        }
        if isPlateau(exercise, prescription: prescription) {
            advice += " No progress in 3 sessions: add 1–2 sets a week for this muscle or change the rep range."
        }
        return LastTime(date: previous.start, sets: previous.items, workingSets: working.count,
                        startWeight: start, unit: unit, advice: advice)
    }

    /// One-line plan for the next set of `exercise`, for the review screen.
    static func plan(for exercise: Exercise, allSets: [SetRecord],
                     prescription: Prescription = AppSettings.prescription, now: Date = .now) -> String? {
        let sessions = SessionGrouping.group(exercise.sets, date: \.date)
        if let open = sessions.first,
           SessionGrouping.continues(sessionStart: open.start, lastSet: open.end, next: now, breaks: SessionBreaks.all),
           let last = open.items.last,
           let suggestion = suggestion(after: last, allSets: allSets, prescription: prescription) {
            return "\(suggestion.headline). \(suggestion.detail)"
        }
        return lastTime(for: exercise, prescription: prescription, now: now)?.advice
    }

    private static func e1RM(_ set: SetRecord, _ p: Prescription) -> Double {
        guard let reps = set.reps else { return 0 }
        return PersonalModel.e1RM(weight: set.weight, reps: reps, rir: set.rir, defaultRIR: p.targetRIR)
    }
}
