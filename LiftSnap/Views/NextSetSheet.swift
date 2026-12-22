import SwiftUI
import SwiftData

/// The next set of the same exercise, no photo needed. Starts from what you actually did last
/// set; the coach's numbers are one tap away. Can also log a drop set.
struct NextSetSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let previous: SetRecord
    let suggestion: CoachSuggestion?

    enum Kind: String, CaseIterable, Identifiable {
        case normal = "Next set"
        case drop = "Drop set"
        var id: String { rawValue }
    }

    @State private var kind: Kind = .normal
    /// Per side when the exercise is two-sided.
    @State private var weight: Double = 0
    @State private var reps: Int = 10
    @State private var rir: Int?
    @State private var loaded = false

    private var exercise: Exercise? { previous.exercise }
    private var twoSided: Bool { exercise?.isTwoSided ?? false }
    private var unit: WeightUnit { previous.unit }
    private var step: Double { CoachAdapter.increment(for: exercise, unit: unit) }
    private var lastWeightShown: Double { twoSided ? previous.weight / 2 : previous.weight }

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
                            Text("You just did \(previous.summary)")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Picker("Kind", selection: $kind) {
                        ForEach(Kind.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: kind) { _, _ in applyKind() }
                }

                if kind == .normal, let suggestion, suggestion.nextWeight != previous.weight || !suggestion.repRange.contains(reps) {
                    Section {
                        HStack {
                            Label(coachText(suggestion), systemImage: "sparkles")
                                .font(.callout)
                                .labelStyle(TintedIconLabelStyle())
                            Spacer(minLength: 8)
                            Button("Use") { useCoach(suggestion) }
                                .buttonStyle(BrandButtonStyle())
                        }
                    } footer: {
                        Text("Filled in with what you just did. Tap Use for the coach's numbers.")
                    }
                }

                Section {
                    ValueStepper(title: twoSided ? "Per side" : "Weight", value: $weight,
                                 step: step / (twoSided ? 2 : 1), unit: unit.rawValue, editable: true)
                    if twoSided {
                        Text("Total \((weight * 2).weightString) \(unit.rawValue)")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    ValueStepper(title: "Reps", value: $reps.asDouble, step: 1, range: 1...100)
                    RIRPicker(rir: $rir)
                } header: {
                    Text(kind == .drop ? "Drop" : "Set")
                } footer: {
                    if kind == .drop {
                        Text("Drop about 20–25 % straight away, no rest, and go close to failure. In trials drop sets grew muscle as well as normal sets in about half the time (Sødal 2023). It counts as part of the set before, not as an extra set.")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.black)
            .navigationTitle(kind == .drop ? "Drop set" : "Next set")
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

    private func coachText(_ s: CoachSuggestion) -> String {
        "Coach: \(s.nextWeight.weightString) \(s.unitSymbol), \(s.repRange.lowerBound)–\(s.repRange.upperBound) reps"
    }

    private func prefill() {
        guard !loaded else { return }
        loaded = true
        weight = lastWeightShown
        reps = previous.reps ?? suggestion.map { ($0.repRange.lowerBound + $0.repRange.upperBound) / 2 } ?? 10
        rir = previous.rir
    }

    private func applyKind() {
        switch kind {
        case .normal:
            weight = lastWeightShown
            reps = previous.reps ?? reps
            rir = previous.rir
        case .drop:
            let dropped = SetCoach.round(previous.weight * 0.775, to: step)
            let total = dropped < previous.weight ? dropped : max(0, previous.weight - step)
            weight = twoSided ? total / 2 : total
            reps = previous.reps ?? reps
            rir = 0
        }
    }

    private func useCoach(_ s: CoachSuggestion) {
        weight = twoSided ? s.nextWeight / 2 : s.nextWeight
        if !s.repRange.contains(reps) { reps = (s.repRange.lowerBound + s.repRange.upperBound) / 2 }
    }

    private func save() {
        let record = SetRecord(weight: twoSided ? weight * 2 : weight, unit: unit,
                               reps: reps, rir: rir, photo: nil, confidence: 1)
        record.isDropSet = kind == .drop
        context.insert(record)
        record.exercise = exercise
        try? context.save()
        dismiss()
    }
}
