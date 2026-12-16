import SwiftUI
import SwiftData

struct ReviewView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var model: ReviewViewModel
    @State private var saveError: String?

    init(image: UIImage) {
        _model = State(initialValue: ReviewViewModel(image: image))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Image(uiImage: model.image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: 260)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    status
                }

                Section("Exercise") {
                    HStack {
                        TextField("Machine, e.g. Chest Press", text: $model.machineName)
                            .textInputAutocapitalization(.words)
                        if model.isMachineLowConfidence { checkBadge }
                    }
                    .lowConfidence(model.isMachineLowConfidence)

                    Picker("Muscle group", selection: $model.muscleGroup) {
                        ForEach(MuscleGroup.allCases) { group in
                            Label(group.displayName, systemImage: group.symbol).tag(group)
                        }
                    }
                    .lowConfidence(model.isMachineLowConfidence)
                }
                .disabled(model.phase == .analyzing)

                Section {
                    HStack {
                        Text("Weight")
                        if model.isWeightLowConfidence { checkBadge }
                        Spacer()
                        TextField("0", value: $model.weight, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 70)
                        Text(model.unit.rawValue).foregroundStyle(.secondary)
                        Stepper("Weight", value: $model.weight, in: 0...2000, step: model.unit.step)
                            .labelsHidden()
                    }
                    .lowConfidence(model.isWeightLowConfidence)

                    Picker("Unit", selection: $model.unit) {
                        ForEach(WeightUnit.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    Stepper("Reps: \(model.reps)", value: $model.reps, in: 1...100)
                    RIRPicker(rir: $model.rir)
                } header: {
                    Text("Set")
                } footer: {
                    Text("Reps left in the tank: how many more reps you could have done with good form. LiftSnap uses it to suggest your next weight.")
                }
                .disabled(model.phase == .analyzing)

                if let plan = model.plan {
                    Section("Coach") {
                        Label(plan, systemImage: "lightbulb.fill")
                            .font(.callout)
                    }
                }

                if !model.notes.isEmpty {
                    Section("What Claude saw") {
                        Text(model.notes).font(.callout)
                    }
                }
            }
            .navigationTitle("Review set")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .bold()
                        .disabled(!model.canSave)
                }
            }
            .task { await model.analyze(context: context) }
            .alert("Couldn't save", isPresented: Binding(get: { saveError != nil }, set: { if !$0 { saveError = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(saveError ?? "")
            }
        }
        .interactiveDismissDisabled(model.phase == .analyzing)
    }

    private var checkBadge: some View {
        Image(systemName: "exclamationmark.circle.fill")
            .foregroundStyle(.orange)
            .accessibilityLabel("Low confidence, please check")
    }

    @ViewBuilder
    private var status: some View {
        switch model.phase {
        case .idle, .analyzing:
            HStack(spacing: 12) {
                ProgressView()
                Text("Reading the machine and the weight…")
                    .foregroundStyle(.secondary)
            }
        case .done:
            if model.hasLowConfidence {
                Label("Double-check the fields in orange.", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            } else {
                Label("Recognised. Check the reps and save.", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            }
        case .needsAPIKey:
            Label("Add your Anthropic API key in Settings to recognise machines automatically. You can still fill in this set by hand.",
                  systemImage: "key.fill")
                .foregroundStyle(.secondary)
        case .failed(let message):
            VStack(alignment: .leading, spacing: 8) {
                Label(message, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)
                Text("You can fill in the set by hand, or try again.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("Try again") {
                    Task { await model.analyze(context: context, force: true) }
                }
            }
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

private extension View {
    func lowConfidence(_ isLow: Bool) -> some View {
        listRowBackground(isLow ? Color.orange.opacity(0.18) : nil)
    }
}
