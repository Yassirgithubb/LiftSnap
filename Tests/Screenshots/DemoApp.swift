// Entry point used only to take the README screenshots (.github/workflows/screenshots.yml).
// The workflow copies it over LiftSnapApp.swift in a throwaway checkout, so none of this ships.
// It shows the app's real screens, filled with made-up sample data kept in memory.
import SwiftUI
import SwiftData

@main
struct DemoApp: App {
    private let container: ModelContainer
    private let screen: String

    @MainActor
    init() {
        screen = UserDefaults.standard.string(forKey: "demoScreen") ?? "body"
        let defaults = UserDefaults.standard
        defaults.set(true, forKey: AppSettings.onboardedKey)
        defaults.set(TrainingGoal.hypertrophy.rawValue, forKey: AppSettings.goalKey)
        defaults.set(ExperienceLevel.intermediate.rawValue, forKey: AppSettings.experienceKey)
        defaults.set(2500, forKey: AppSettings.calorieGoalKey)
        defaults.set(130, forKey: AppSettings.proteinGoalKey)
        container = try! ModelContainer(
            for: Exercise.self, SetRecord.self, Meal.self, FoodItem.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        SampleData.fill(container.mainContext)
    }

    var body: some Scene {
        WindowGroup {
            DemoScreen(name: screen)
                .tint(Color.brand)
                .preferredColorScheme(.dark)
        }
        .modelContainer(container)
    }
}

private struct DemoScreen: View {
    let name: String
    @Query(sort: \SetRecord.date, order: .reverse) private var sets: [SetRecord]
    @Query private var exercises: [Exercise]

    var body: some View {
        switch name {
        case "session": SessionView()
        case "history": HistoryView()
        case "food": HistoryView(food: true)
        case "nextset":
            if let last = sets.first {
                NextSetSheet(previous: last, suggestion: CoachAdapter.suggestion(after: last, allSets: sets))
            }
        case "exercise":
            if let bench = exercises.first(where: { $0.name == "Chest Press Machine" }) {
                NavigationStack { ExerciseHistoryView(exercise: bench) }
            }
        case "research": NavigationStack { EvidenceView() }
        default:
            NavigationStack {
                ScrollView { BodyProgressView().padding() }
                    .navigationTitle("Your week")
                    .navigationBarTitleDisplayMode(.inline)
            }
        }
    }
}

@MainActor
private enum SampleData {
    static func fill(_ context: ModelContext) {
        var known: [String: Exercise] = [:]
        func exercise(_ name: String) -> Exercise {
            if let found = known[name] { return found }
            let entry = ExerciseCatalog.find(name)!
            let new = Exercise(name: name, muscleGroup: entry.group, machineName: name)
            new.pattern = entry.pattern
            new.isTwoSided = entry.twoSided
            context.insert(new)
            known[name] = new
            return new
        }
        // minutesAgo is when the first set was done; sets are 3 minutes apart.
        func log(_ name: String, minutesAgo: Double, _ sets: [(weight: Double, reps: Int, rir: Int)]) {
            for (i, s) in sets.enumerated() {
                let record = SetRecord(date: .now.addingTimeInterval(-(minutesAgo - Double(i) * 3) * 60),
                                       weight: s.weight, unit: .kg, reps: s.reps, rir: s.rir, photo: nil, confidence: 1)
                context.insert(record)
                record.exercise = exercise(name)
            }
        }
        let day = 24.0 * 60
        for week in [3.0, 2, 1] {
            let push = 55 - week * 2.5
            log("Chest Press Machine", minutesAgo: week * 7 * day + 50, [(push, 12, 2), (push, 11, 2), (push, 10, 1)])
            log("Lat Pulldown", minutesAgo: week * 7 * day + 35, [(60 - week * 2.5, 11, 2), (60 - week * 2.5, 10, 2)])
            log("Seated Leg Press Machine", minutesAgo: (week * 7 - 2) * day + 60, [(120 - week * 5, 12, 2), (120 - week * 5, 11, 2), (120 - week * 5, 10, 1)])
            log("Seated Leg Curl", minutesAgo: (week * 7 - 2) * day + 45, [(45 - week * 2.5, 12, 2), (45 - week * 2.5, 11, 1)])
        }
        // This week: legs two days ago, back and biceps yesterday, chest and triceps now.
        log("Back Squat", minutesAgo: 2 * day + 70, [(80, 10, 2), (80, 9, 2), (80, 8, 1)])
        log("Seated Leg Curl", minutesAgo: 2 * day + 55, [(45, 12, 2), (45, 11, 2), (45, 10, 1)])
        log("Seated Cable Row", minutesAgo: day + 70, [(55, 12, 2), (55, 11, 2), (55, 10, 2)])
        log("Lat Pulldown", minutesAgo: day + 55, [(60, 11, 2), (60, 10, 2), (60, 9, 1)])
        log("Biceps Curl Machine", minutesAgo: day + 40, [(30, 12, 2), (30, 11, 1)])
        log("Pec Deck", minutesAgo: 24, [(45, 12, 2), (45, 11, 2)])
        log("Triceps Pushdown", minutesAgo: 16, [(25, 13, 2), (25, 12, 2)])
        log("Chest Press Machine", minutesAgo: 4, [(55, 12, 2), (55, 15, 4)])

        func meal(_ name: String, hoursAgo: Double, _ items: [FoodItem]) {
            let now = Date.now
            let date = max(Calendar.current.startOfDay(for: now).addingTimeInterval(60), now.addingTimeInterval(-hoursAgo * 3600))
            let meal = Meal(date: date, name: name)
            context.insert(meal)
            meal.items = items
        }
        meal("Oats with banana and milk", hoursAgo: 7, [
            FoodItem(name: "Oats, dry", grams: 80, kcal: 303, protein: 10.5, carbs: 54, fat: 5.5),
            FoodItem(name: "Banana", grams: 120, kcal: 107, protein: 1.3, carbs: 27, fat: 0.4),
            FoodItem(name: "Semi-skimmed milk", grams: 250, kcal: 118, protein: 8.5, carbs: 12, fat: 4),
        ])
        meal("Chicken, rice and broccoli", hoursAgo: 3, [
            FoodItem(name: "Chicken breast", grams: 180, kcal: 297, protein: 56, carbs: 0, fat: 6.5),
            FoodItem(name: "White rice, cooked", grams: 250, kcal: 325, protein: 6.8, carbs: 70, fat: 0.7),
            FoodItem(name: "Broccoli", grams: 120, kcal: 42, protein: 2.9, carbs: 8.6, fat: 0.5),
            FoodItem(name: "Olive oil", grams: 10, kcal: 88, protein: 0, carbs: 0, fat: 10),
        ])
        meal("Greek yoghurt with honey", hoursAgo: 1, [
            FoodItem(name: "Greek yoghurt", grams: 200, kcal: 194, protein: 18, carbs: 8, fat: 10),
            FoodItem(name: "Honey", grams: 15, kcal: 46, protein: 0, carbs: 12, fat: 0),
        ])
        try? context.save()
    }
}
