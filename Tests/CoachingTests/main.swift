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

func context(sets: Int = 1, muscleToday: Int = 1, week: Int = 1, increment: Double = 2.5) -> CoachContext {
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

print(failures == 0 ? "\nAll coaching checks passed." : "\n\(failures) coaching check(s) failed.")
exit(failures == 0 ? 0 : 1)
