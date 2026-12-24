import Foundation
import SwiftData

/// One meal or snack: a photo (optional), when, and the foods on the plate.
@Model
final class Meal {
    var id: UUID
    var date: Date
    var name: String
    @Attribute(.externalStorage) var photo: Data?
    var notes: String = ""
    /// 0...1, how sure the estimate was after your answers.
    var confidence: Double = 1

    @Relationship(deleteRule: .cascade, inverse: \FoodItem.meal)
    var items: [FoodItem] = []

    init(date: Date = .now, name: String, photo: Data? = nil, confidence: Double = 1) {
        self.id = UUID()
        self.date = date
        self.name = name
        self.photo = photo
        self.confidence = confidence
    }

    var kcal: Double { items.reduce(0) { $0 + $1.kcal } }
    var protein: Double { items.reduce(0) { $0 + $1.protein } }
    var carbs: Double { items.reduce(0) { $0 + $1.carbs } }
    var fat: Double { items.reduce(0) { $0 + $1.fat } }
}

@Model
final class FoodItem {
    var name: String
    var grams: Double
    var kcal: Double
    var protein: Double
    var carbs: Double
    var fat: Double
    var meal: Meal?

    init(name: String, grams: Double, kcal: Double, protein: Double, carbs: Double, fat: Double) {
        self.name = name
        self.grams = grams
        self.kcal = kcal
        self.protein = protein
        self.carbs = carbs
        self.fat = fat
    }

    convenience init(_ estimate: FoodEstimate) {
        self.init(name: estimate.name, grams: estimate.grams, kcal: estimate.kcal,
                  protein: estimate.protein, carbs: estimate.carbs, fat: estimate.fat)
    }

    var estimate: FoodEstimate {
        FoodEstimate(name: name, grams: grams, kcal: kcal, protein: protein, carbs: carbs, fat: fat)
    }
}

/// Totals for a set of meals (a day, say).
struct DayNutrition {
    var kcal: Double = 0
    var protein: Double = 0
    var carbs: Double = 0
    var fat: Double = 0

    init(_ meals: [Meal]) {
        for meal in meals {
            kcal += meal.kcal
            protein += meal.protein
            carbs += meal.carbs
            fat += meal.fat
        }
    }
}
