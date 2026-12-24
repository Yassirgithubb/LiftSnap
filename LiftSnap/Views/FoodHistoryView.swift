import SwiftUI
import SwiftData

/// Food history: today's calories against your goal, a month calendar, and each day's meals.
struct FoodHistoryContent: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Meal.date, order: .reverse) private var meals: [Meal]
    @AppStorage(AppSettings.calorieGoalKey) private var calorieGoal = 0
    @AppStorage(AppSettings.proteinGoalKey) private var proteinGoal = 0
    @Binding var month: Date
    @Binding var selectedDay: Date
    @State private var editing: Meal?
    @State private var showGoals = false

    private var mealsPerDay: [Date: Int] {
        Dictionary(grouping: meals) { Calendar.current.startOfDay(for: $0.date) }.mapValues(\.count)
    }

    private var dayMeals: [Meal] {
        meals.filter { Calendar.current.isDate($0.date, inSameDayAs: selectedDay) }.sorted { $0.date < $1.date }
    }

    var body: some View {
        let day = DayNutrition(dayMeals)
        Section {
            DayRing(day: day, calorieGoal: calorieGoal, proteinGoal: proteinGoal) { showGoals = true }
        } header: {
            Text(Calendar.current.isDateInToday(selectedDay) ? "Today" : selectedDay.formatted(.dateTime.weekday(.wide).day().month()))
        }

        Section {
            MonthCalendar(month: $month, selected: $selectedDay, sessionsPerDay: mealsPerDay, noun: "meal")
        }

        Section {
            if dayMeals.isEmpty {
                Text("No meals logged this day. Switch the camera to Food and snap your plate.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            ForEach(dayMeals) { meal in
                MealRow(meal: meal)
                    .contentShape(Rectangle())
                    .onTapGesture { editing = meal }
                    .swipeActions {
                        Button(role: .destructive) {
                            context.delete(meal)
                            try? context.save()
                        } label: { Label("Delete", systemImage: "trash") }
                    }
            }
        } header: {
            Text("Meals")
        } footer: {
            if !dayMeals.isEmpty { Text("Tap a meal to edit it, swipe left to delete.") }
        }
        .sheet(item: $editing) { meal in MealReviewView(meal: meal) }
        .sheet(isPresented: $showGoals) { NutritionGoalsView() }
    }
}

/// Calories ring with protein, carbs and fat for one day.
struct DayRing: View {
    let day: DayNutrition
    let calorieGoal: Int
    let proteinGoal: Int
    var onSetGoals: () -> Void = {}

    var body: some View {
        HStack(spacing: 20) {
            ZStack {
                Circle().stroke(Color.white.opacity(0.08), lineWidth: 12)
                Circle()
                    .trim(from: 0, to: calorieGoal > 0 ? min(1, day.kcal / Double(calorieGoal)) : 0)
                    .stroke(day.kcal > Double(calorieGoal) && calorieGoal > 0 ? Color.orange : Color.brand,
                            style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.snappy, value: day.kcal)
                VStack(spacing: 0) {
                    Text("\(Int(day.kcal.rounded()))")
                        .font(.system(size: 26, weight: .bold, design: .rounded).monospacedDigit())
                    Text(calorieGoal > 0 ? "of \(calorieGoal)" : "kcal").font(.caption2).foregroundStyle(.secondary)
                }
            }
            .frame(width: 112, height: 112)

            VStack(alignment: .leading, spacing: 10) {
                if calorieGoal > 0 {
                    let left = calorieGoal - Int(day.kcal.rounded())
                    Text(left >= 0 ? "\(left) kcal left" : "\(-left) kcal over")
                        .font(.headline)
                        .foregroundStyle(left >= 0 ? Color.primary : Color.orange)
                } else {
                    Button("Set a daily goal", action: onSetGoals).font(.subheadline.bold())
                }
                macroBar("Protein", day.protein, goal: proteinGoal > 0 ? Double(proteinGoal) : nil, color: .protein)
                macroBar("Carbs", day.carbs, goal: nil, color: .carbs)
                macroBar("Fat", day.fat, goal: nil, color: .fat)
            }
        }
        .padding(.vertical, 6)
    }

    private func macroBar(_ title: String, _ grams: Double, goal: Double?, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(title).font(.caption)
                Spacer()
                Text(goal.map { "\(Int(grams.rounded())) / \(Int($0)) g" } ?? "\(Int(grams.rounded())) g")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(color.opacity(0.18))
                    Capsule().fill(color)
                        .frame(width: geo.size.width * min(1, grams / max(1, goal ?? max(grams, 1) * 1.0)))
                        .opacity(goal == nil ? 0.6 : 1)
                }
            }
            .frame(height: 5)
        }
    }
}

struct MealRow: View {
    let meal: Meal

    var body: some View {
        HStack(spacing: 12) {
            Group {
                if let data = meal.photo, let image = UIImage(data: data) {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    Image(systemName: "fork.knife").foregroundStyle(Color.brand)
                }
            }
            .frame(width: 52, height: 52)
            .background(.quaternary)
            .clipShape(RoundedRectangle(cornerRadius: 12))

            VStack(alignment: .leading, spacing: 3) {
                Text(meal.name).font(.headline).lineLimit(1)
                Text("\(meal.date.formatted(date: .omitted, time: .shortened)) · P \(Int(meal.protein.rounded())) · C \(Int(meal.carbs.rounded())) · F \(Int(meal.fat.rounded()))")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 0) {
                Text("\(Int(meal.kcal.rounded()))").font(.headline.monospacedDigit())
                Text("kcal").font(.caption2).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}

/// Work out daily calories and protein from your body and goal, or type your own.
struct NutritionGoalsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(AppSettings.calorieGoalKey) private var calorieGoal = 0
    @AppStorage(AppSettings.proteinGoalKey) private var proteinGoal = 0
    @AppStorage("profileSex") private var sex: Nutrition.Sex = .male
    @AppStorage("profileAge") private var age = 25
    @AppStorage("profileHeight") private var height: Double = 175
    @AppStorage("profileWeight") private var weight: Double = 75
    @AppStorage("profileActivity") private var activity: Nutrition.Activity = .moderate
    @AppStorage("nutritionGoal") private var goal: Nutrition.Goal = .maintain

    private var suggestedCalories: Int {
        Nutrition.dailyCalories(sex: sex, weightKg: weight, heightCm: height, age: age, activity: activity, goal: goal)
    }
    private var suggestedProtein: Int { Nutrition.dailyProtein(weightKg: weight) }

    var body: some View {
        NavigationStack {
            Form {
                Section("You") {
                    Picker("Sex", selection: $sex) {
                        ForEach(Nutrition.Sex.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    ValueStepper(title: "Age", value: $age.asDouble, step: 1, range: 14...100)
                    ValueStepper(title: "Height", value: $height, step: 1, range: 120...230, unit: "cm", editable: true)
                    ValueStepper(title: "Weight", value: $weight, step: 0.5, range: 35...250, unit: "kg", editable: true)
                }
                Section("Activity") {
                    Picker("Activity", selection: $activity) {
                        ForEach(Nutrition.Activity.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                }
                Section("Goal") {
                    Picker("Goal", selection: $goal) {
                        ForEach(Nutrition.Goal.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
                Section {
                    HStack {
                        VStack(alignment: .leading) {
                            Text("\(suggestedCalories) kcal").font(.title2.bold().monospacedDigit())
                            Text("\(suggestedProtein) g protein").font(.subheadline).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Use") {
                            calorieGoal = suggestedCalories
                            proteinGoal = suggestedProtein
                        }
                        .buttonStyle(BrandButtonStyle())
                    }
                } header: {
                    Text("Suggested")
                } footer: {
                    Text("Calories: Mifflin-St Jeor, the most accurate common equation (Frankenfield 2005), × your activity, −20 % to lose fat or +10 % to build muscle. Protein: 1.6 g per kg, where extra protein stopped adding muscle in 49 trials (Morton 2018).")
                }
                Section("Your daily goal") {
                    ValueStepper(title: "Calories", value: $calorieGoal.asDouble, step: 50, range: 0...6000, unit: "kcal", editable: true)
                    ValueStepper(title: "Protein", value: $proteinGoal.asDouble, step: 5, range: 0...400, unit: "g", editable: true)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.black)
            .navigationTitle("Nutrition goals")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .tint(Color.brand)
        .preferredColorScheme(.dark)
    }
}
