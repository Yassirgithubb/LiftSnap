import Foundation

/// One logged set, in the engine's own terms (no SwiftData), so it can be tested anywhere.
struct CoachSet: Equatable {
    var weight: Double
    /// Weight unit symbol, "kg" or "lb". Only used for display.
    var unitSymbol: String
    var reps: Int
    /// Reps in reserve as logged by the lifter. 5 means "5 or more". nil if not logged.
    var rir: Int?
}

/// What the lifter has done recently, used for set counts and volume.
struct CoachContext: Equatable {
    /// Sets of this exercise already done today, including the one just logged.
    var setsOfExerciseToday: Int
    /// Sets for this muscle group today, including the one just logged.
    /// Fractional: sets where this muscle is a secondary mover count as 0.5.
    var setsOfMuscleToday: Double
    /// Sets for this muscle group in the last 7 days, including today.
    var setsOfMuscleThisWeek: Double
    var muscleName: String
    /// Smallest weight change the machine allows (e.g. 5 kg on many stacks).
    var increment: Double
    /// Learned from your history: extra (or fewer) reps you get vs the research curve.
    var repBias: Double = 0
    var biasSamples: Int = 0
    /// Estimated max on this exercise hasn't improved for 3 sessions.
    var plateau: Bool = false
}

struct CoachReason: Equatable, Identifiable {
    var text: String
    var evidence: EvidenceLevel
    /// Short source tags matching docs/EVIDENCE.md, e.g. "ACSM 2026".
    var sources: [String]
    /// The same point in a few plain words, shown first. `text` is the detail behind a tap.
    var short: String = ""
    var id: String { text }
    var headline: String { short.isEmpty ? text : short }
}

struct CoachSuggestion: Equatable {
    enum Action: Equatable {
        /// Do another set at `nextWeight`.
        case nextSet
        /// The planned sets are done. Another set is fine; `nextWeight` is for it (or next time).
        case exerciseDone
    }

    var action: Action
    var nextWeight: Double
    var weightChange: Double
    var unitSymbol: String
    var repRange: ClosedRange<Int>
    var rirRange: ClosedRange<Int>
    var restSeconds: ClosedRange<Int>
    var nextSetNumber: Int
    var setsPerExercise: Int
    var headline: String
    var detail: String
    /// One plain sentence on why, before any research detail.
    var why: String
    var reasons: [CoachReason]
    var volumeNote: String?
    var needsRIR: Bool
}

enum SetCoach {
    // MARK: Reps-to-failure vs. load

    /// Approximate % of 1RM at which a set to failure lasts `reps` reps.
    ///
    /// Anchored on the meta-regression of 269 studies / ~7,000 people by Nuzzo et al. 2024
    /// (Sports Med): ~5 reps at 90 % and ~15 reps at 70 % 1RM, little effect of sex, age or
    /// training status. Between anchors we interpolate linearly. Above 15 reps the data are
    /// sparser, so we use a flatter 1 %-per-rep slope (an assumption, flagged as limited).
    static func percentOf1RM(repsToFailure reps: Double) -> Double {
        let r = max(1, reps)
        let pct: Double
        if r <= 5 {
            pct = 100 - (r - 1) * 2.5          // 1 rep = 100 %, 5 reps = 90 %
        } else if r <= 15 {
            pct = 90 - (r - 5) * 2.0           // 15 reps = 70 %
        } else {
            pct = 70 - (r - 15) * 1.0          // flatter beyond 15 reps (extrapolation)
        }
        return max(pct, 30)
    }

    /// Weight that should give `targetReps` with `targetRIR` reps left, given a set
    /// of `reps` with `rir` reps left at `weight`.
    /// `bias` is your personal offset from `PersonalModel.repBias`.
    static func equivalentWeight(weight: Double, reps: Int, rir: Int, targetReps: Int, targetRIR: Int, bias: Double = 0) -> Double {
        let observed = percentOf1RM(repsToFailure: Double(reps + rir))
        let desired = percentOf1RM(repsToFailure: max(1, Double(targetReps + targetRIR) - bias))
        return weight * desired / observed
    }

    static func round(_ weight: Double, to increment: Double) -> Double {
        guard increment > 0 else { return weight }
        return (weight / increment).rounded() * increment
    }

    // MARK: Suggestion

    static func suggest(after set: CoachSet, context: CoachContext, prescription p: Prescription) -> CoachSuggestion {
        var reasons: [CoachReason] = []
        let increment = context.increment > 0 ? context.increment : 2.5
        let needsRIR = set.rir == nil
        let personal = context.biasSamples >= PersonalModel.minimumSamples ? context.repBias : 0
        let rir = min(set.rir ?? p.targetRIR, 5)

        let repsInRange = p.repRange.contains(set.reps)
        let rirInRange = p.rirRange.contains(rir) || (set.rir == nil)

        // 1. Weight for the next set.
        var next = set.weight
        if repsInRange && rirInRange {
            reasons.append(CoachReason(
                text: "That set was in your target zone (\(p.repRange.lowerBound)–\(p.repRange.upperBound) reps, \(rirText(p.rirRange)) left), so keep the weight.",
                evidence: .moderate,
                sources: ["Nuzzo 2024", "ACSM 2026"],
                short: "Right in your target zone, so keep the weight."))
        } else {
            let raw = equivalentWeight(weight: set.weight, reps: set.reps, rir: rir,
                                       targetReps: p.targetReps, targetRIR: p.targetRIR, bias: personal)
            // Never jump more than +10 % or drop more than 15 % in one step.
            let capped = min(max(raw, set.weight * 0.85), set.weight * 1.10)
            next = round(capped, to: increment)

            let tooEasy = set.reps > p.repRange.upperBound || rir > p.rirRange.upperBound
            if next == set.weight {
                // The change is smaller than the machine allows: progress reps instead.
                reasons.append(CoachReason(
                    text: tooEasy
                        ? "The right increase is smaller than one step on this machine, so keep the weight and add 1–2 reps instead. Adding reps grows muscle as well as adding weight does."
                        : "Slightly too hard, but less than one weight step. Keep the weight and stop a rep earlier.",
                    evidence: .limited,
                    sources: ["Plotkin 2022"],
                    short: tooEasy ? "Too small a jump for this machine: add a rep or two instead." : "A bit hard: same weight, stop a rep earlier."))
            } else {
                reasons.append(CoachReason(
                    text: tooEasy
                        ? "You had more in the tank than your target, so the weight goes up. The change is estimated from how many reps people can do at each % of their max."
                        : "That was harder than your target, so the weight comes down to keep you in the zone.",
                    evidence: .moderate,
                    sources: ["Nuzzo 2024"],
                    short: tooEasy ? "You had reps left over, so go heavier." : "That was too hard, so go lighter."))
            }
            if p.targetReps + p.targetRIR > 15 {
                reasons.append(CoachReason(
                    text: "For sets over about 15 reps the reps-to-weight link is less precise, so treat the number as a starting point.",
                    evidence: .limited,
                    sources: ["Nuzzo 2024"],
                    short: "High reps: treat the weight as a rough guide."))
            }
        }

        if abs(personal) >= 0.5 {
            let n = Int(abs(personal).rounded())
            reasons.append(CoachReason(
                text: "Personalised: across \(context.biasSamples) of your sets you usually get about \(n) \(personal > 0 ? "more" : "fewer") rep\(n == 1 ? "" : "s") on your next set than the research average predicts, so weight changes are tuned to you.",
                evidence: .moderate,
                sources: ["Your history", "Nuzzo 2024"],
                short: "Tuned to you: you usually get \(n) \(personal > 0 ? "more" : "fewer") rep\(n == 1 ? "" : "s") than average."))
        }

        if context.plateau {
            reasons.append(CoachReason(
                text: "Plateau: your estimated max here hasn't improved in 3 sessions. Adding 1–2 weekly sets for this muscle is the best-supported fix; changing the rep range for a few weeks or a lighter week may also help.",
                evidence: .moderate,
                sources: ["Pelland 2024", "Your history"],
                short: "Stuck for 3 sessions: add 1–2 sets a week for this muscle."))
        }

        if needsRIR {
            reasons.append(CoachReason(
                text: "Log how many reps you had left (reps in reserve) to get weight changes. People misjudge this by about 1 rep on average, which is close enough.",
                evidence: .moderate,
                sources: ["Halperin 2022"],
                short: "Log reps left in the tank to get weight advice."))
        }

        // 2. Effort target.
        reasons.append(effortReason(p))

        // 3. Sets for this exercise.
        let done = context.setsOfExerciseToday >= p.setsPerExercise
        reasons.append(setsReason(p))

        // 4. Rest.
        reasons.append(restReason(p))

        // 5. Weekly and per-session volume for the muscle.
        let volumeNote = volumeNote(context: context, prescription: p, reasons: &reasons)

        let change = next - set.weight
        let unit = set.unitSymbol
        let n = context.setsOfExerciseToday
        let headline: String
        let detail: String
        let verb = change > 0 ? "Go up to" : (change < 0 ? "Go down to" : "Stay at")
        if done {
            // Never assume you stop here: say the plan is met and still give the next weight.
            headline = "\(n) set\(n == 1 ? "" : "s") done: plan met"
            detail = "Another set? \(verb) \(next.weightString) \(unit) for \(p.repRange.lowerBound)–\(p.repRange.upperBound) reps. Each extra set adds a little less."
        } else {
            headline = "\(verb) \(next.weightString) \(unit)"
            detail = "Set \(n + 1): \(p.repRange.lowerBound)–\(p.repRange.upperBound) reps, stop with \(rirText(p.rirRange)) left."
        }
        let why = reasons.first?.headline ?? ""

        return CoachSuggestion(
            action: done ? .exerciseDone : .nextSet,
            nextWeight: next,
            weightChange: change,
            unitSymbol: unit,
            repRange: p.repRange,
            rirRange: p.rirRange,
            restSeconds: p.restSeconds,
            nextSetNumber: context.setsOfExerciseToday + 1,
            setsPerExercise: p.setsPerExercise,
            headline: headline,
            detail: detail,
            why: why,
            reasons: reasons,
            volumeNote: volumeNote,
            needsRIR: needsRIR
        )
    }

    /// Starting weight for the first set of a new session, from the last set logged before today.
    static func startingWeight(from last: CoachSet, prescription p: Prescription, increment: Double) -> Double {
        let rir = min(last.rir ?? p.targetRIR, 5)
        if p.repRange.contains(last.reps) && p.rirRange.contains(rir) && last.reps < p.repRange.upperBound {
            return last.weight
        }
        let raw = equivalentWeight(weight: last.weight, reps: last.reps, rir: rir,
                                   targetReps: p.targetReps, targetRIR: p.targetRIR)
        let capped = min(max(raw, last.weight * 0.85), last.weight * 1.10)
        return round(capped, to: increment > 0 ? increment : 2.5)
    }

    // MARK: Reasons

    static func rirText(_ range: ClosedRange<Int>) -> String {
        range.lowerBound == range.upperBound
            ? "\(range.lowerBound) reps"
            : "\(range.lowerBound)–\(range.upperBound) reps"
    }

    private static func effortReason(_ p: Prescription) -> CoachReason {
        if p.repRange.upperBound <= 6 {
            return CoachReason(
                text: "For strength, how close you go to failure barely matters, so stopping with \(rirText(p.rirRange)) left costs nothing and keeps fatigue down. Heavy loads (about 80 % of your max or more) build strength best.",
                evidence: .strong,
                sources: ["Robinson 2024", "Lopez 2021", "ACSM 2026"],
                short: "Strength: lift heavy, no need to grind to failure.")
        }
        if p.repRange.lowerBound >= 15 {
            return CoachReason(
                text: "Lighter, higher-rep sets taken close to failure train muscular endurance. The evidence that light loads beat moderate loads for endurance is weaker than for strength or size.",
                evidence: .limited,
                sources: ["Schoenfeld 2021"],
                short: "Endurance: lighter weight, take sets close to failure.")
        }
        return CoachReason(
            text: "Muscle growth is similar anywhere from about 30 % to 100 % of your max if sets end close to failure. Stopping with \(rirText(p.rirRange)) left is enough; going all the way to failure adds little.",
            evidence: .strong,
            sources: ["ACSM 2026", "Lopez 2021", "Robinson 2024", "Refalo 2023"],
            short: "Stop \(rirText(p.rirRange)) before failure: same growth, less fatigue.")
    }

    private static func setsReason(_ p: Prescription) -> CoachReason {
        if p.repRange.upperBound <= 6 {
            return CoachReason(
                text: "\(p.setsPerExercise) sets per exercise: strength gains level off after about 2–3 sets per session. Training each muscle more often in the week helps strength more than extra sets.",
                evidence: .moderate,
                sources: ["ACSM 2026", "Remmert 2025", "Pelland 2024"],
                short: "\(p.setsPerExercise) sets is the sweet spot; more adds little for strength.")
        }
        return CoachReason(
            text: "\(p.setsPerExercise) sets per exercise. More weekly sets mean more growth, with smaller gains for each extra set.",
            evidence: .strong,
            sources: ["Pelland 2024", "Schoenfeld 2017"],
            short: "Plan: \(p.setsPerExercise) sets. More sets = more growth, with shrinking returns.")
    }

    private static func restReason(_ p: Prescription) -> CoachReason {
        let lo = p.restSeconds.lowerBound, hi = p.restSeconds.upperBound
        let text = "Rest \(minutesText(lo))–\(minutesText(hi)) min."
        if p.repRange.upperBound <= 6 {
            return CoachReason(text: text + " Longer rest may help strength a little, but the trials are small and uncertain.",
                               evidence: .limited, sources: ["Grgic 2018", "Men 2026"], short: text)
        }
        if p.repRange.lowerBound >= 15 {
            return CoachReason(text: text + " Short rest is the usual advice for endurance; there's little trial data on it.",
                               evidence: .limited, sources: ["ACSM 2009"], short: text)
        }
        return CoachReason(text: text + " Resting more than 60 s gives slightly more growth; beyond 90 s there's no clear extra benefit.",
                           evidence: .moderate, sources: ["Singer 2024"], short: text)
    }

    private static func volumeNote(context c: CoachContext, prescription p: Prescription, reasons: inout [CoachReason]) -> String? {
        var notes: [String] = []
        if c.plateau { notes.append("Plateau on this exercise: see Why") }
        if let weekly = p.weeklySetsPerMuscle {
            notes.append("\(c.muscleName) this week: \(setCount(c.setsOfMuscleThisWeek)) of \(weekly)+ sets")
            reasons.append(CoachReason(
                text: "Aim for at least \(weekly) hard sets per muscle per week, split over \(p.sessionsPerMusclePerWeek) or more sessions.",
                evidence: .strong,
                sources: ["ACSM 2026", "Schoenfeld 2017", "Pelland 2024"],
                short: "Goal: \(weekly)+ hard sets per muscle each week."))
        }
        if let cap = p.sessionSetsPerMuscleCap, c.setsOfMuscleToday >= Double(cap) {
            notes.append("\(setCount(c.setsOfMuscleToday)) \(c.muscleName.lowercased()) sets today: extra sets add little now")
            reasons.append(CoachReason(
                text: "Beyond about \(cap) sets for one muscle in a session, extra growth was too small to detect. Spread the rest over the week.",
                evidence: .moderate,
                sources: ["Remmert 2025"],
                short: "Enough for this muscle today: more sets add little now."))
        }
        return notes.isEmpty ? nil : notes.joined(separator: " · ")
    }

    /// "14" or "12.5".
    static func setCount(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(format: "%.1f", value)
    }

    private static func minutesText(_ seconds: Int) -> String {
        let minutes = Double(seconds) / 60
        return minutes.formatted(.number.precision(.fractionLength(0...1)))
    }
}
