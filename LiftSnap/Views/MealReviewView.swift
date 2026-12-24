import SwiftUI
import SwiftData

extension Color {
    static let protein = Color(red: 74 / 255, green: 211 / 255, blue: 204 / 255)
    static let carbs = Color(red: 1.0, green: 0.72, blue: 0.30)
    static let fat = Color(red: 0.98, green: 0.45, blue: 0.55)
}

/// Check a meal estimate: answer Claude's questions, adjust portions, add or remove foods.
struct MealReviewView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var model: MealReviewViewModel
    @State private var addingFood = false
    @State private var saveError: String?
    @FocusState private var typing: Bool

    init(media: CapturedMedia) {
        _model = State(initialValue: MealReviewViewModel(media: media))
    }

    init(meal: Meal) {
        _model = State(initialValue: MealReviewViewModel(meal: meal))
    }

    var body: some View {
        NavigationStack {
            Form {
                header
                statusSection
                if !model.questions.isEmpty && model.phase != .analyzing { questionsSection }
                if !model.items.isEmpty { totalsSection }
                if model.phase == .done || model.phase == .refining || !model.items.isEmpty { foodsSection }
                if model.lastEstimateExists { correctionSection }
                detailsSection
            }
            .scrollContentBackground(.hidden)
            .background(Color.black)
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(model.existing == nil ? "Log meal" : "Edit meal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .buttonStyle(BrandButtonStyle())
                        .disabled(!model.canSave)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { typing = false; hideKeyboard() }
                }
            }
            .task { await model.start() }
            .sheet(isPresented: $addingFood) {
                AddFoodSheet { model.add($0) }
            }
            .alert("Couldn't save", isPresented: Binding(get: { saveError != nil }, set: { if !$0 { saveError = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(saveError ?? "")
            }
        }
        .tint(Color.brand)
        .preferredColorScheme(.dark)
        .interactiveDismissDisabled(model.isBusy)
    }

    // MARK: Sections

    @ViewBuilder
    private var header: some View {
        Section {
            if let image = model.image {
                ZStack(alignment: .bottomLeading) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity)
                        .frame(height: 230)
                        .clipped()
                    LinearGradient(colors: [.clear, .black.opacity(0.75)], startPoint: .center, endPoint: .bottom)
                    if !model.items.isEmpty {
                        VStack(alignment: .leading, spacing: 0) {
                            Text("\(Int(model.total.kcal.rounded()))")
                                .font(.system(size: 44, weight: .bold, design: .rounded).monospacedDigit())
                                .contentTransition(.numericText(value: model.total.kcal))
                            Text("kcal estimated").font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.8))
                        }
                        .foregroundStyle(.white)
                        .padding(14)
                        .animation(.snappy, value: model.total.kcal)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .listRowInsets(EdgeInsets())
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    Label("Describe what you ate", systemImage: "text.bubble")
                        .font(.headline)
                    TextField("e.g. 2 eggs scrambled in butter, 2 slices of toast, a latte", text: $model.details, axis: .vertical)
                        .lineLimit(2...5)
                        .focused($typing)
                    Button {
                        typing = false
                        Task { await model.estimate() }
                    } label: {
                        Label("Estimate", systemImage: "sparkles").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(BrandButtonStyle())
                    .disabled(model.details.trimmingCharacters(in: .whitespaces).isEmpty || model.isBusy)
                }
                .padding(.vertical, 4)
            }
        }
    }

    @ViewBuilder
    private var statusSection: some View {
        switch model.phase {
        case .analyzing, .refining:
            Section {
                HStack(spacing: 12) {
                    ProgressView()
                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.phase == .refining ? "Updating with your answers…" : "Estimating portions and calories…")
                        Text("Checking each food, portion size and hidden oils").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        case .needsAPIKey:
            Section {
                Label("Add your Anthropic API key in Settings to estimate calories. You can still add foods by hand below.", systemImage: "key.fill")
                    .font(.callout)
            }
        case .notFood:
            Section {
                Label("This doesn't look like food. Retake the photo from above, or add foods by hand.", systemImage: "fork.knife")
                    .font(.callout)
            }
        case .failed(let message):
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Label(message, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    Button("Try again") { Task { await model.estimate() } }
                }
            }
        case .idle, .done:
            EmptyView()
        }
    }

    private var questionsSection: some View {
        Section {
            ForEach(model.questions) { question in
                VStack(alignment: .leading, spacing: 8) {
                    Text(question.text).font(.subheadline.weight(.semibold))
                    FlowLayout(spacing: 6) {
                        ForEach(question.options, id: \.self) { option in
                            Chip(title: option, selected: question.answer == option) {
                                withAnimation(.snappy) { model.answer(question, with: option) }
                            }
                        }
                    }
                }
                .padding(.vertical, 4)
            }
            Button {
                Task { await model.refine() }
            } label: {
                Label(model.unanswered == 0 ? "Update estimate" : "Update with \(model.questions.count - model.unanswered) answer\(model.questions.count - model.unanswered == 1 ? "" : "s")",
                      systemImage: "arrow.triangle.2.circlepath")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(BrandButtonStyle())
            .disabled(model.unanswered == model.questions.count || model.isBusy)
        } header: {
            Text("Quick questions for accuracy")
        } footer: {
            Text("Until you answer, the estimate assumes the most likely option.")
        }
    }

    private var totalsSection: some View {
        Section {
            MacroSummary(kcal: model.total.kcal, protein: model.total.protein,
                         carbs: model.total.carbs, fat: model.total.fat)
            if !model.notes.isEmpty {
                Label(model.notes, systemImage: "info.circle")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .labelStyle(TintedIconLabelStyle())
            }
        }
    }

    private var foodsSection: some View {
        Section {
            ForEach(model.items) { item in
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(item.name).font(.subheadline.weight(.semibold))
                        if item.confidence < 0.6 {
                            Image(systemName: "questionmark.circle").foregroundStyle(.orange).font(.caption)
                                .accessibilityLabel("Less sure about this one")
                        }
                        Spacer()
                        Text("\(Int(item.kcal.rounded())) kcal").font(.subheadline.monospacedDigit())
                    }
                    ValueStepper(title: "Portion", value: Binding(get: { item.grams }, set: { model.setGrams($0, for: item) }),
                                 step: item.grams >= 200 ? 25 : 10, range: 0...3000, unit: "g")
                    Text("P \(Int(item.protein.rounded())) g · C \(Int(item.carbs.rounded())) g · F \(Int(item.fat.rounded())) g")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 2)
                .swipeActions {
                    Button(role: .destructive) { model.remove(item) } label: { Label("Remove", systemImage: "trash") }
                }
            }
            Button { addingFood = true } label: {
                Label("Add a food", systemImage: "plus.circle.fill")
            }
        } header: {
            Text("Foods")
        } footer: {
            Text("Change a portion and its calories and macros follow. Swipe left to remove.")
        }
    }

    private var correctionSection: some View {
        Section {
            TextField("Something off? e.g. \"no sauce\", \"I ate half\"", text: $model.correction, axis: .vertical)
                .focused($typing)
            if !model.correction.trimmingCharacters(in: .whitespaces).isEmpty {
                Button {
                    typing = false
                    Task { await model.refine() }
                } label: {
                    Label("Re-estimate", systemImage: "sparkles")
                }
                .disabled(model.isBusy)
            }
        }
    }

    private var detailsSection: some View {
        Section("Details") {
            TextField("Meal name", text: $model.name)
                .focused($typing)
            DatePicker("When", selection: $model.date)
        }
    }

    private func save() {
        do {
            try model.save(context: context)
            dismiss()
        } catch {
            saveError = error.localizedDescription
        }
    }
}

extension MealReviewViewModel {
    /// There's an estimate Claude can refine with a correction.
    var lastEstimateExists: Bool { !items.isEmpty && existing == nil && phase == .done }
}

/// Big calories number with protein, carbs and fat beside it.
struct MacroSummary: View {
    let kcal: Double
    let protein: Double
    let carbs: Double
    let fat: Double

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Text("\(Int(kcal.rounded()))")
                    .font(.system(size: 30, weight: .bold, design: .rounded).monospacedDigit())
                Text("kcal").font(.caption).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            macro("Protein", protein, .protein)
            macro("Carbs", carbs, .carbs)
            macro("Fat", fat, .fat)
        }
        .padding(.vertical, 4)
    }

    private func macro(_ title: String, _ grams: Double, _ color: Color) -> some View {
        let total = max(1, protein * 4 + carbs * 4 + fat * 9)
        let share = grams * (title == "Fat" ? 9 : 4) / total
        return VStack(spacing: 4) {
            Text("\(Int(grams.rounded())) g").font(.subheadline.bold().monospacedDigit())
            Capsule().fill(color.opacity(0.2))
                .frame(width: 44, height: 5)
                .overlay(alignment: .leading) { Capsule().fill(color).frame(width: 44 * share, height: 5) }
            Text(title).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(width: 64)
    }
}

/// Add a food by hand: name, portion, calories and macros.
struct AddFoodSheet: View {
    @Environment(\.dismiss) private var dismiss
    let onAdd: (FoodEstimate) -> Void
    @State private var name = ""
    @State private var grams: Double = 100
    @State private var kcal: Double = 0
    @State private var protein: Double = 0
    @State private var carbs: Double = 0
    @State private var fat: Double = 0

    var body: some View {
        NavigationStack {
            Form {
                TextField("Food, e.g. Banana", text: $name)
                ValueStepper(title: "Portion", value: $grams, step: 10, range: 0...3000, unit: "g", editable: true)
                ValueStepper(title: "Calories", value: $kcal, step: 10, range: 0...5000, unit: "kcal", editable: true)
                ValueStepper(title: "Protein", value: $protein, step: 1, range: 0...500, unit: "g", editable: true)
                ValueStepper(title: "Carbs", value: $carbs, step: 1, range: 0...1000, unit: "g", editable: true)
                ValueStepper(title: "Fat", value: $fat, step: 1, range: 0...500, unit: "g", editable: true)
                if kcal == 0 && (protein + carbs + fat) > 0 {
                    Button("Calculate calories from macros (\(Int(Nutrition.calories(protein: protein, carbs: carbs, fat: fat))) kcal)") {
                        kcal = Nutrition.calories(protein: protein, carbs: carbs, fat: fat).rounded()
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.black)
            .navigationTitle("Add a food")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        onAdd(FoodEstimate(name: name.trimmingCharacters(in: .whitespaces), grams: grams, kcal: kcal,
                                           protein: protein, carbs: carbs, fat: fat))
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
