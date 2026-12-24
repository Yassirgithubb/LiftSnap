import SwiftUI
import SwiftData

@main
struct LiftSnapApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(for: [Exercise.self, SetRecord.self, Meal.self, FoodItem.self])
    }
}
