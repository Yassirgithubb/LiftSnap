import SwiftUI
import SwiftData

struct ExerciseHistoryView: View {
    @Environment(\.modelContext) private var context
    @Bindable var exercise: Exercise
    @State private var editing: SetRecord?

    private var unitSymbol: String { exercise.latestSet?.unit.rawValue ?? AppSettings.defaultUnit.rawValue }
    private var defaultStep: Double { (exercise.latestSet?.unit ?? AppSettings.defaultUnit).step }

    private var sortedSets: [SetRecord] {
        exercise.sets.sorted { $0.date > $1.date }
    }

    var body: some View {
        List {
            Section {
                TextField("Name", text: $exercise.name)
                Picker("Muscle group", selection: $exercise.muscleGroup) {
                    ForEach(MuscleGroup.allCases) { Text($0.displayName).tag($0) }
                }
                MovementPicker(selection: Binding(get: { exercise.pattern }, set: { exercise.pattern = $0; try? context.save() }),
                               fallback: exercise.muscleGroup)
                Toggle("Loaded on both sides", isOn: $exercise.isTwoSided)
                HStack {
                    Text("Weight step on this machine")
                    Spacer()
                    TextField(String(defaultStep.weightString), value: $exercise.loadIncrement, format: .number)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 60)
                    Text(unitSymbol).foregroundStyle(.secondary)
                }
                TextField("Setup (seat 4, pin 2…)", text: $exercise.setupNotes, axis: .vertical)
                if exercise.featurePrintData != nil {
                    Button("Forget what this machine looks like", role: .destructive) {
                        exercise.featurePrintData = nil
                        try? context.save()
                    }
                }
            } footer: {
                Text("\"Loaded on both sides\" lets you enter the weight of one side. ") + Text("The weight step is used to round suggestions, e.g. 5 kg on many weight stacks. Gym memory recognises this machine from your past photos, on the phone.")
            }

            if let best = exercise.bestSet {
                Section("Personal best") {
                    HStack {
                        Image(systemName: "trophy.fill").foregroundStyle(.yellow)
                        Text(best.summary).font(.title3.bold().monospacedDigit())
                        Spacer()
                        Text(best.date, format: .dateTime.day().month().year())
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section("All sets") {
                if sortedSets.isEmpty {
                    Text("No sets for this exercise.").foregroundStyle(.secondary)
                }
                ForEach(sortedSets) { set in
                    let isBest = set.id == exercise.bestSet?.id
                    VStack(alignment: .leading, spacing: 2) {
                        Text(set.date, format: .dateTime.weekday(.abbreviated).day().month())
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        SetRow(set: set, isBest: isBest)
                    }
                    .listRowBackground(isBest ? Color.yellow.opacity(0.15) : nil)
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) {
                            context.delete(set)
                            try? context.save()
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                        Button { editing = set } label: {
                            Label("Edit", systemImage: "pencil")
                        }
                        .tint(.blue)
                    }
                }
            }
        }
        .navigationTitle(exercise.name)
        .sheet(item: $editing) { set in
            EditSetView(set: set)
        }
    }
}
