// Plain-Swift checks for the coaching engine. Run on a Mac:
//   swiftc LiftSnap/Coaching/*.swift LiftSnap/Models/WeightUnit.swift Tests/CoachingTests/main.swift -o /tmp/coach && /tmp/coach
import Foundation

var failures = 0
func check(_ condition: Bool, _ message: String, line: Int = #line) {
    if condition {
        print("ok   \(message)")
    } else {
        failures += 1
        print("FAIL \(message) (line \(line))")
    }
}

func context(sets: Int = 1, muscleToday: Double = 1, week: Double = 1, increment: Double = 2.5) -> CoachContext {
    CoachContext(setsOfExerciseToday: sets, setsOfMuscleToday: muscleToday, setsOfMuscleThisWeek: week,
                 muscleName: "Chest", increment: increment)
}

let hyp = Prescription.make(goal: .hypertrophy, experience: .intermediate)
let str = Prescription.make(goal: .strength, experience: .intermediate)

// Anchors from Nuzzo et al. 2024.
check(SetCoach.percentOf1RM(repsToFailure: 1) == 100, "1 rep = 100 %")
check(SetCoach.percentOf1RM(repsToFailure: 5) == 90, "5 reps = 90 %")
check(SetCoach.percentOf1RM(repsToFailure: 15) == 70, "15 reps = 70 %")
check(SetCoach.percentOf1RM(repsToFailure: 200) == 30, "floor at 30 %")

// In the zone: keep the weight.
var s = SetCoach.suggest(after: CoachSet(weight: 50, unitSymbol: "kg", reps: 10, rir: 2), context: context(), prescription: hyp)
check(s.nextWeight == 50 && s.action == .nextSet, "hypertrophy 50x10 @2 RIR keeps 50 (got \(s.nextWeight))")
check(s.headline == "Stay at 50 kg", "headline: \(s.headline)")

// Too easy: go up, capped at +10 %.
s = SetCoach.suggest(after: CoachSet(weight: 50, unitSymbol: "kg", reps: 15, rir: 4), context: context(), prescription: hyp)
check(s.nextWeight == 55, "50x15 @4 RIR goes up to 55 (got \(s.nextWeight))")

// Too hard: go down.
s = SetCoach.suggest(after: CoachSet(weight: 50, unitSymbol: "kg", reps: 5, rir: 0), context: context(), prescription: hyp)
check(s.nextWeight == 42.5, "50x5 to failure goes down to 42.5 (got \(s.nextWeight))")

// Strength in zone.
s = SetCoach.suggest(after: CoachSet(weight: 100, unitSymbol: "kg", reps: 5, rir: 2), context: context(), prescription: str)
check(s.nextWeight == 100, "strength 100x5 @2 keeps 100 (got \(s.nextWeight))")

// Change smaller than one machine step: keep weight, add reps.
s = SetCoach.suggest(after: CoachSet(weight: 40, unitSymbol: "kg", reps: 12, rir: 4), context: context(increment: 10), prescription: hyp)
check(s.nextWeight == 40 && s.reasons.contains { $0.sources.contains("Plotkin 2022") }, "small change keeps 40 and suggests reps (got \(s.nextWeight))")

// Planned sets done.
s = SetCoach.suggest(after: CoachSet(weight: 50, unitSymbol: "kg", reps: 15, rir: 4), context: context(sets: 3), prescription: hyp)
check(s.action == .exerciseDone && s.nextWeight == 55, "after 3 sets: done, next time 55 (got \(s.action), \(s.nextWeight))")
check(s.headline.contains("plan met") && s.detail.contains("Another set?"), "done keeps going: \(s.headline) / \(s.detail)")
check(!s.why.isEmpty, "a plain one-line why")

// Missing RIR: asks for it and keeps weight when reps are in range.
s = SetCoach.suggest(after: CoachSet(weight: 50, unitSymbol: "kg", reps: 10, rir: nil), context: context(), prescription: hyp)
check(s.needsRIR && s.nextWeight == 50, "no RIR logged: asks for it, keeps 50")

// Volume notes.
s = SetCoach.suggest(after: CoachSet(weight: 50, unitSymbol: "kg", reps: 10, rir: 2), context: context(muscleToday: 12, week: 14), prescription: hyp)
check(s.volumeNote?.contains("14 of 10+") == true && s.volumeNote?.contains("add little") == true, "volume note: \(s.volumeNote ?? "nil")")
s = SetCoach.suggest(after: CoachSet(weight: 100, unitSymbol: "kg", reps: 5, rir: 2), context: context(), prescription: str)
check(s.volumeNote == nil, "no weekly floor for strength")

// Next-session start: top of range at target effort progresses.
check(SetCoach.startingWeight(from: CoachSet(weight: 50, unitSymbol: "kg", reps: 15, rir: 2), prescription: hyp, increment: 2.5) > 50,
      "top of the rep range progresses next session")
check(SetCoach.startingWeight(from: CoachSet(weight: 50, unitSymbol: "kg", reps: 10, rir: 2), prescription: hyp, increment: 2.5) == 50,
      "mid range keeps the weight next session")

// Sessions: within 2 h of start, or within 30 min of the last set.
let t0 = Date(timeIntervalSince1970: 1_000_000)
func at(_ minutes: Double) -> Date { t0.addingTimeInterval(minutes * 60) }
var groups = SessionGrouping.group([at(0), at(20), at(110), at(135), at(300)], date: { $0 })
check(groups.count == 2 && groups[1].items.count == 4 && groups[0].items.count == 1,
      "sessions split after a long break (got \(groups.map { $0.items.count }))")
groups = SessionGrouping.group([at(0), at(130)], date: { $0 })
check(groups.count == 2, "130 min after start with a 130 min gap is a new session")
check(SessionGrouping.openSession([at(0), at(30)], date: { $0 }, now: at(60)) != nil, "session still open after 60 min")
check(SessionGrouping.openSession([at(0), at(30)], date: { $0 }, now: at(200)) == nil, "session closed after 200 min")

// Inverse curve.
for reps in [1.0, 5, 10, 15, 25] {
    let back = PersonalModel.repsToFailure(atPercent: SetCoach.percentOf1RM(repsToFailure: reps))
    check(abs(back - reps) < 0.001, "inverse curve at \(reps) reps (got \(back))")
}

// Personal bias: someone who always gets 2 more reps than predicted at the same weight.
func hs(_ m: Double, _ w: Double, _ r: Int, _ rir: Int) -> HistorySet { HistorySet(date: at(m), weight: w, reps: r, rir: rir) }
let strong = [[hs(0, 50, 10, 2), hs(3, 50, 12, 2), hs(6, 50, 14, 2), hs(9, 50, 16, 2)]]
let bias = PersonalModel.repBias(sessions: strong)
check(bias.samples == 3 && abs(bias.bias - 2) < 0.01, "learns +2 reps bias (got \(bias))")
check(PersonalModel.repBias(sessions: [[hs(0, 50, 10, 2), hs(3, 50, 9, 2)]]).bias == 0, "no bias with too few samples")

// The bias makes the next weight heavier.
let plain = SetCoach.suggest(after: CoachSet(weight: 50, unitSymbol: "kg", reps: 16, rir: 3), context: context(), prescription: hyp)
var biased = context(); biased.repBias = 3; biased.biasSamples = 5
let tuned = SetCoach.suggest(after: CoachSet(weight: 50, unitSymbol: "kg", reps: 16, rir: 3), context: biased, prescription: hyp)
check(tuned.nextWeight >= plain.nextWeight && tuned.reasons.contains { $0.text.hasPrefix("Personalised") },
      "positive bias suggests at least as heavy (\(plain.nextWeight) -> \(tuned.nextWeight))")

// Plateau detection.
check(PersonalModel.isPlateau(sessionBests: [100, 104, 105, 105, 104.5]), "flat for 3 sessions is a plateau")
check(!PersonalModel.isPlateau(sessionBests: [100, 104, 105, 107, 108]), "still improving is not a plateau")
check(!PersonalModel.isPlateau(sessionBests: [100, 100, 100]), "too few sessions is not a plateau")


// Movements and muscle-part credit.
check(MovementPattern.guess(name: "Seated Leg Curl") == .legCurl, "leg curl guessed")
check(MovementPattern.guess(name: "Chest Press Machine") == .flatPress, "chest press machine is a flat press, not a pulldown")
check(MovementPattern.guess(name: "Incline Chest Press") == .inclinePress, "incline press guessed")
check(MovementPattern.guess(name: "Lat Pulldown") == .pulldown, "pulldown guessed")
check(MovementPattern.guess(name: "Leg Press") == .legPress, "leg press guessed")
check(MovementPattern.guess(name: "Hip Abductor") == .hipAbduction, "abductor guessed")
check(MovementPattern.guess(name: "Overhead Triceps Extension") == .overheadTricepsExtension, "overhead triceps guessed")
let squat = MovementPattern.squat.credit.credits
check((squat[.hamstrings] ?? 0) == 0 && (squat[.rectusFemoris] ?? 0) == 0 && squat[.quads] == 1, "squats don't credit hamstrings (Kubo 2019)")
let bench = MovementPattern.flatPress.credit.credits
check((bench[.tricepsLong] ?? 0) == 0 && bench[.tricepsOuter] == 0.51, "bench credits outer triceps at the measured 51 % (Brandão 2020)")
check((bench[.frontDelts] ?? 0) == 0, "no growth study for delts from bench: 0")
check(MuscleCredit.groupCredit(bench, .triceps) == 0.51 && MuscleCredit.groupCredit(bench, .legs) == 0, "group credit")
check(MovementPattern.allCases.allSatisfy { p in p.credit.credits.values.contains(1) && MuscleCredit.groupCredit(p.credit.credits, p.group) == 1 },
      "every movement fully credits its own group")

// Exercise list: unique names, every entry recognisable.
check(Set(ExerciseCatalog.names.map { $0.lowercased() }).count == ExerciseCatalog.all.count, "catalog names are unique")
check(ExerciseCatalog.find("lat pulldown")?.pattern == .pulldown, "catalog lookup ignores case")
check(ExerciseCatalog.closest(to: "Chest Press")?.name == "Chest Press Machine", "old free-text names map to the list")

// Recovery: legs 72 h, arms 48 h, +24 h after failure.
check(MuscleRecovery.hours(for: .quads, toFailure: false) == 72 && MuscleRecovery.hours(for: .biceps, toFailure: false) == 48,
      "recovery hours by muscle")
check(MuscleRecovery.hours(for: .biceps, toFailure: true) == 72, "failure adds a day")
let trained = Date(timeIntervalSince1970: 2_000_000)
let rs = MuscleRecovery.status(for: .midChest, trainings: [(trained, false)])!
check(rs.isRecovering(at: trained.addingTimeInterval(47 * 3600)) && !rs.isRecovering(at: trained.addingTimeInterval(49 * 3600)),
      "chest clears after 48 h")

// Nutrition.
check(Nutrition.restingCalories(sex: .male, weightKg: 80, heightCm: 180, age: 30) == 1780, "Mifflin-St Jeor male")
check(Nutrition.dailyCalories(sex: .male, weightKg: 80, heightCm: 180, age: 30, activity: .moderate, goal: .maintain) == 2760,
      "maintenance calories")
check(Nutrition.dailyProtein(weightKg: 80) == 128, "1.6 g/kg protein")
let rice = FoodEstimate(name: "Rice", grams: 200, kcal: 260, protein: 5, carbs: 56, fat: 0.6)
let bigger = rice.scaled(to: 300)
check(abs(bigger.kcal - 390) < 0.001 && abs(bigger.carbs - 84) < 0.001, "portion change scales calories and macros")

// "Finish session" splits sessions even inside the 2-hour window.
let f0 = Date(timeIntervalSince1970: 1_000_000)
let times = [f0, f0.addingTimeInterval(600), f0.addingTimeInterval(1800), f0.addingTimeInterval(2400)]
check(SessionGrouping.group(times, date: { $0 }, breaks: []).count == 1, "sets 40 min apart are one session")
check(SessionGrouping.group(times, date: { $0 }, breaks: [f0.addingTimeInterval(900)]).count == 2,
      "a finish between sets starts a new session")
check(SessionGrouping.openSession(times, date: { $0 }, now: f0.addingTimeInterval(2500),
                                  breaks: [f0.addingTimeInterval(2450)]) == nil,
      "after finishing, no session is open")

// Fractional volume shows halves.
check(SetCoach.setCount(12.5) == "12.5" && SetCoach.setCount(14) == "14", "set counts: \(SetCoach.setCount(12.5))")

print(failures == 0 ? "\nAll coaching checks passed." : "\n\(failures) coaching check(s) failed.")
exit(failures == 0 ? 0 : 1)
