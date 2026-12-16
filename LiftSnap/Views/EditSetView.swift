import SwiftUI
import SwiftData

struct EditSetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Bindable var set: SetRecord
    @Query(sort: \Exercise.name) private var exercises: [Exercise]

    private var repsBinding: Binding<Int> {
        Binding(get: { set.reps ?? 0 }, set: { set.reps = $0 == 0 ? nil : $0 })
    }

    var body: some View {
        NavigationStack {
            Form {
                if let data = set.photo, let image = UIImage(data: data) {
                    Section {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: .infinity, maxHeight: 220)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                }

                Section("Exercise") {
                    Picker("Exercise", selection: $set.exercise) {
                        Text("None").tag(Exercise?.none)
                        ForEach(exercises) { exercise in
                            Text(exercise.name).tag(Optional(exercise))
                        }
                    }
                    DatePicker("Date", selection: $set.date)
                }

                Section("Set") {
                    HStack {
                        Text("Weight")
                        Spacer()
                        TextField("0", value: $set.weight, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 70)
                        Stepper("Weight", value: $set.weight, in: 0...2000, step: set.unit.step)
                            .labelsHidden()
                    }
                    Picker("Unit", selection: $set.unit) {
                        ForEach(WeightUnit.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    Stepper(set.reps.map { "Reps: \($0)" } ?? "Reps: not set", value: repsBinding, in: 0...100)
                    RIRPicker(rir: $set.rir)
                }
            }
            .navigationTitle("Edit set")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        try? context.save()
                        dismiss()
                    }
                }
            }
        }
    }
}
