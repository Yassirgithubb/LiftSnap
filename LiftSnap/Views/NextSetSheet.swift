import SwiftUI
import SwiftData

/// "Next set": the coach's weight and reps prefilled, adjust and save. No photo needed.
struct NextSetSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var allSets: [SetRecord]

    let previous: SetRecord
    let suggestion: CoachSuggestion?

    @State private var weight: Double = 0
    @State private var reps: Int = 10
    @State private var rir: Int?
    @State private var loaded = false

    private var exercise: Exercise? { previous.exercise }
    private var twoSided: Bool { exercise?.isTwoSided ?? false }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 12) {
                        Image(systemName: exercise?.muscleGroup.symbol ?? "dumbbell")
                            .font(.title2)
                            .foregroundStyle(Color.brandInk)
                            .frame(width: 48, height: 48)
                            .background(Color.brand, in: RoundedRectangle(cornerRadius: 14))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(exercise?.name ?? "Next set").font(.title3.bold())
                            Text("Last set: \(previous.summary)")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    if let suggestion {
                        Label(changeText(suggestion), systemImage: "sparkles")
                            .font(.callout)
                            .foregroundStyle(Color.brand)
                    }
                }

                Section {
                    ValueStepper(title: twoSided ? "Per side" : "Weight", value: $weight,
                                 step: previous.unit.step / (twoSided ? 2 : 1),
                                 unit: previous.unit.rawValue, editable: true)
                    if twoSided {
                        Text("Total \((weight * 2).weightString) \(previous.unit.rawValue)")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    ValueStepper(title: "Reps", value: $reps.asDouble, step: 1, range: 1...100)
                    RIRPicker(rir: $rir)
                } header: {
                    Text("New set")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.black)
            .navigationTitle("Next set")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).buttonStyle(BrandButtonStyle())
                }
            }
            .onAppear(perform: prefill)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func changeText(_ s: CoachSuggestion) -> String {
        let reps = "\(s.repRange.lowerBound)–\(s.repRange.upperBound) reps"
        if s.weightChange > 0 { return "Coach: up \(s.weightChange.weightString) \(s.unitSymbol), aim for \(reps)" }
        if s.weightChange < 0 { return "Coach: down \(abs(s.weightChange).weightString) \(s.unitSymbol), aim for \(reps)" }
        return "Coach: same weight, aim for \(reps)"
    }

    private func prefill() {
        guard !loaded else { return }
        loaded = true
        let total = suggestion?.nextWeight ?? previous.weight
        weight = twoSided ? total / 2 : total
        if let previousReps = previous.reps, let s = suggestion, s.weightChange == 0 {
            reps = min(max(previousReps, s.repRange.lowerBound), s.repRange.upperBound)
        } else if let s = suggestion {
            reps = (s.repRange.lowerBound + s.repRange.upperBound) / 2
        } else {
            reps = previous.reps ?? 10
        }
    }

    private func save() {
        let record = SetRecord(weight: twoSided ? weight * 2 : weight, unit: previous.unit,
                               reps: reps, rir: rir, photo: nil, confidence: 1)
        context.insert(record)
        record.exercise = exercise
        try? context.save()
        dismiss()
    }
}
