import Foundation

/// Daily calorie and protein targets.
///
/// Energy: Mifflin-St Jeor resting energy, the most accurate common equation in a systematic
/// review (Frankenfield 2005), times an activity factor. Protein: about 1.6 g per kg of body
/// weight per day, where extra protein stopped adding muscle in a meta-analysis of 49 trials
/// (Morton 2018).
enum Nutrition {
    enum Sex: String, CaseIterable, Identifiable, Codable {
        case male, female
        var id: String { rawValue }
        var label: String { rawValue.capitalized }
    }

    enum Activity: String, CaseIterable, Identifiable, Codable {
        case light, moderate, active, veryActive
        var id: String { rawValue }
        var label: String {
            switch self {
            case .light: "Desk job, lifting 2–3× a week"
            case .moderate: "On your feet some, lifting 3–4×"
            case .active: "Active job or lifting 5×+"
            case .veryActive: "Hard physical job and training"
            }
        }
        var factor: Double {
            switch self {
            case .light: 1.375
            case .moderate: 1.55
            case .active: 1.725
            case .veryActive: 1.9
            }
        }
    }

    enum Goal: String, CaseIterable, Identifiable, Codable {
        case lose, maintain, gain
        var id: String { rawValue }
        var label: String {
            switch self {
            case .lose: "Lose fat"
            case .maintain: "Maintain"
            case .gain: "Build muscle"
            }
        }
        /// Moderate changes: about −20 % to lose fat, +10 % for a lean gain.
        var factor: Double {
            switch self {
            case .lose: 0.8
            case .maintain: 1.0
            case .gain: 1.1
            }
        }
    }

    static func restingCalories(sex: Sex, weightKg: Double, heightCm: Double, age: Int) -> Double {
        10 * weightKg + 6.25 * heightCm - 5 * Double(age) + (sex == .male ? 5 : -161)
    }

    static func dailyCalories(sex: Sex, weightKg: Double, heightCm: Double, age: Int,
                              activity: Activity, goal: Goal) -> Int {
        let tdee = restingCalories(sex: sex, weightKg: weightKg, heightCm: heightCm, age: age) * activity.factor
        return Int((tdee * goal.factor / 10).rounded() * 10)
    }

    static func dailyProtein(weightKg: Double) -> Int { Int((weightKg * 1.6).rounded()) }

    /// Energy from macros (4 / 4 / 9 kcal per g), used to sanity-check estimates.
    static func calories(protein: Double, carbs: Double, fat: Double) -> Double {
        protein * 4 + carbs * 4 + fat * 9
    }
}

/// One food on a plate, in the engine's own terms so it can be tested anywhere.
struct FoodEstimate: Equatable, Identifiable, Codable {
    var id = UUID()
    var name: String
    var grams: Double
    var kcal: Double
    var protein: Double
    var carbs: Double
    var fat: Double
    var confidence: Double = 1

    /// The same food at a different portion: everything scales with the grams.
    func scaled(to newGrams: Double) -> FoodEstimate {
        guard grams > 0 else { return self }
        let f = max(0, newGrams) / grams
        var copy = self
        copy.grams = max(0, newGrams)
        copy.kcal = kcal * f
        copy.protein = protein * f
        copy.carbs = carbs * f
        copy.fat = fat * f
        return copy
    }
}
