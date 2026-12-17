import Foundation

/// A logged set as the personal model sees it.
struct HistorySet: Equatable {
    var date: Date
    var weight: Double
    var reps: Int
    var rir: Int?
}

/// Learns how *you* respond, on top of the research averages in `SetCoach`.
enum PersonalModel {
    /// Pairs needed before the personal adjustment is used.
    static let minimumSamples = 3

    /// Inverse of `SetCoach.percentOf1RM`: reps to failure at a given % of 1RM.
    static func repsToFailure(atPercent p: Double) -> Double {
        if p >= 90 { return 1 + (100 - p) / 2.5 }
        if p >= 70 { return 5 + (90 - p) / 2.0 }
        return 15 + (70 - p) / 1.0
    }

    /// Estimated one-rep max from one set (same curve as the coach: Nuzzo 2024).
    static func e1RM(weight: Double, reps: Int, rir: Int?, defaultRIR: Int) -> Double {
        let toFailure = Double(reps + min(rir ?? defaultRIR, 5))
        return weight * 100 / SetCoach.percentOf1RM(repsToFailure: toFailure)
    }

    /// How many more (positive) or fewer (negative) reps you get on your next set than the
    /// research curve predicts, from consecutive sets of the same exercise in a session.
    /// Includes your usual set-to-set fatigue. Only sets with reps in reserve logged count.
    ///
    /// - Parameter sessions: per exercise and session, the sets oldest first.
    static func repBias(sessions: [[HistorySet]], maxPairs: Int = 30) -> (bias: Double, samples: Int) {
        var errors: [(Date, Double)] = []
        for sets in sessions {
            for (a, b) in zip(sets, sets.dropFirst()) {
                guard let rirA = a.rir, let rirB = b.rir, a.weight > 0, b.weight > 0, a.reps > 0, b.reps > 0 else { continue }
                let pctA = SetCoach.percentOf1RM(repsToFailure: Double(a.reps + rirA))
                let predicted = repsToFailure(atPercent: pctA * b.weight / a.weight)
                errors.append((b.date, Double(b.reps + rirB) - predicted))
            }
        }
        let recent = errors.sorted { $0.0 > $1.0 }.prefix(maxPairs).map(\.1)
        guard recent.count >= minimumSamples else { return (0, recent.count) }
        let mean = recent.reduce(0, +) / Double(recent.count)
        return (min(max(mean, -4), 4), recent.count)
    }

    /// Best estimated 1RM of each session, oldest first.
    static func sessionBests(_ sessions: [[HistorySet]], defaultRIR: Int) -> [Double] {
        sessions.compactMap { sets in
            sets.map { e1RM(weight: $0.weight, reps: $0.reps, rir: $0.rir, defaultRIR: defaultRIR) }.max()
        }
    }

    /// True when the best estimated 1RM of the last `window` sessions is no more than 1 %
    /// above the best before them. Needs at least `window + 2` sessions.
    static func isPlateau(sessionBests bests: [Double], window: Int = 3) -> Bool {
        guard bests.count >= window + 2 else { return false }
        let before = bests.dropLast(window).max() ?? 0
        let recent = bests.suffix(window).max() ?? 0
        return before > 0 && recent <= before * 1.01
    }
}
