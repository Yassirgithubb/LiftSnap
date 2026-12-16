import Foundation

/// What the lifter picked when setting up the app.
enum TrainingGoal: String, CaseIterable, Identifiable, Codable {
    case hypertrophy, strength, endurance, general

    var id: String { rawValue }

    var title: String {
        switch self {
        case .hypertrophy: "Build muscle"
        case .strength: "Get stronger"
        case .endurance: "Muscular endurance"
        case .general: "General fitness"
        }
    }

    var subtitle: String {
        switch self {
        case .hypertrophy: "Hypertrophy: more muscle size."
        case .strength: "Lift heavier for 1 to 6 reps."
        case .endurance: "More reps before your muscles tire."
        case .general: "Health, function and a bit of everything."
        }
    }

    var symbol: String {
        switch self {
        case .hypertrophy: "figure.strengthtraining.traditional"
        case .strength: "scalemass.fill"
        case .endurance: "repeat"
        case .general: "heart.fill"
        }
    }
}

enum ExperienceLevel: String, CaseIterable, Identifiable, Codable {
    case beginner, intermediate, advanced

    var id: String { rawValue }

    var title: String { rawValue.capitalized }

    var subtitle: String {
        switch self {
        case .beginner: "Less than 6 months of regular lifting"
        case .intermediate: "6 months to 2 years"
        case .advanced: "More than 2 years"
        }
    }
}

/// How much weight to give a recommendation.
enum EvidenceLevel: String {
    /// Several meta-analyses or a position stand built on them agree.
    case strong
    /// One good meta-analysis or meta-regression, or consistent but imprecise results.
    case moderate
    /// Few trials, uncertain estimates, or expert consensus filling a gap.
    case limited

    var label: String {
        switch self {
        case .strong: "Strong evidence"
        case .moderate: "Moderate evidence"
        case .limited: "Limited evidence"
        }
    }
}

/// The training targets for one goal and experience level.
/// Every number comes from docs/EVIDENCE.md, which cites the research behind it.
struct Prescription: Equatable {
    var repRange: ClosedRange<Int>
    /// Reps in reserve: how many more reps you could have done at the end of the set.
    var rirRange: ClosedRange<Int>
    var setsPerExercise: Int
    var restSeconds: ClosedRange<Int>
    /// Minimum hard sets per muscle group per week, when the research gives one.
    var weeklySetsPerMuscle: Int?
    /// Sets per muscle in one session beyond which extra gains were undetectable.
    var sessionSetsPerMuscleCap: Int?
    var sessionsPerMusclePerWeek: Int

    var targetReps: Int { (repRange.lowerBound + repRange.upperBound) / 2 }
    var targetRIR: Int { (rirRange.lowerBound + rirRange.upperBound) / 2 }

    static func make(goal: TrainingGoal, experience: ExperienceLevel) -> Prescription {
        let beginner = experience == .beginner
        switch goal {
        case .hypertrophy:
            return Prescription(
                repRange: 6...15,
                rirRange: experience == .advanced ? 0...2 : 1...3,
                setsPerExercise: beginner ? 2 : 3,
                restSeconds: 90...150,
                weeklySetsPerMuscle: 10,
                sessionSetsPerMuscleCap: 11,
                sessionsPerMusclePerWeek: 2
            )
        case .strength:
            return Prescription(
                repRange: 3...6,
                rirRange: 1...3,
                setsPerExercise: beginner ? 2 : 3,
                restSeconds: 120...180,
                weeklySetsPerMuscle: nil,
                sessionSetsPerMuscleCap: nil,
                sessionsPerMusclePerWeek: 2
            )
        case .endurance:
            return Prescription(
                repRange: 15...25,
                rirRange: 1...3,
                setsPerExercise: beginner ? 2 : 3,
                restSeconds: 45...90,
                weeklySetsPerMuscle: nil,
                sessionSetsPerMuscleCap: nil,
                sessionsPerMusclePerWeek: 2
            )
        case .general:
            return Prescription(
                repRange: 8...12,
                rirRange: 2...4,
                setsPerExercise: 2,
                restSeconds: 60...120,
                weeklySetsPerMuscle: nil,
                sessionSetsPerMuscleCap: nil,
                sessionsPerMusclePerWeek: 2
            )
        }
    }
}
