import SwiftUI
import SwiftData

struct ReviewView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var model: ReviewViewModel
    @State private var saveError: String?
    @State private var frameIndex = 0

    init(media: CapturedMedia) {
        _model = State(initialValue: ReviewViewModel(media: media))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    preview
                    status
                    Label(model.sessionText, systemImage: "clock.arrow.circlepath")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("Exercise") {
                    HStack {
                        TextField("Machine, e.g. Chest Press", text: $model.machineName)
                            .textInputAutocapitalization(.words)
                        if model.fromGymMemory {
                            Image(systemName: "brain.head.profile")
                                .foregroundStyle(Color.brand)
                                .accessibilityLabel("From your gym memory")
                        }
                        if model.isMachineLowConfidence { checkBadge }
                    }
                    .lowConfidence(model.isMachineLowConfidence)

                    Picker("Muscle group", selection: $model.muscleGroup) {
                        ForEach(MuscleGroup.allCases) { group in
                            Label(group.displayName, systemImage: group.symbol).tag(group)
                        }
                    }
                    .lowConfidence(model.isMachineLowConfidence)

                    TextField("Setup (seat 4, pin 2…)", text: $model.setupNotes, axis: .vertical)
                        .font(.callout)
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
                            .font(.title3.bold().monospacedDigit())
                            .frame(width: 80)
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
                    Text("Reps left in the tank: how many more reps you could have done with good form. The coach uses it to pick your next weight.")
                }
                .disabled(model.phase == .analyzing)

                if let plan = model.plan {
                    Section("Coach") {
                        Label(plan, systemImage: "sparkles")
                            .font(.callout)
                    }
                }

                if !model.notes.isEmpty {
                    Section("What LiftSnap saw") {
                        Text(model.notes).font(.callout)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.black)
            .navigationTitle("Log set")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .buttonStyle(BrandButtonStyle())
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

    @ViewBuilder
    private var preview: some View {
        let images = model.media.images
        ZStack(alignment: .topLeading) {
            TabView(selection: $frameIndex) {
                ForEach(images.indices, id: \.self) { index in
                    Image(uiImage: images[index])
                        .resizable()
                        .scaledToFill()
                        .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: images.count > 1 ? .automatic : .never))
            .frame(height: 280)
            .clipShape(RoundedRectangle(cornerRadius: 18))

            if model.media.isVideo {
                Label("\(images.count) frames", systemImage: "video.fill")
                    .font(.caption.bold())
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(.ultraThinMaterial, in: Capsule())
                    .padding(10)
            }
        }
        .listRowInsets(EdgeInsets())
        .listRowBackground(Color.clear)
        .onAppear { frameIndex = images.count / 2 }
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
                ProgressView().tint(Color.brand)
                Text(model.fromGymMemory ? "Found it in your gym memory, reading the weight…" : "Reading the machine and the weight…")
                    .foregroundStyle(.secondary)
            }
        case .done:
            if model.hasLowConfidence {
                Label("Double-check the fields in orange.", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            } else {
                Label("Recognised. Add your reps and save.", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(Color.brand)
            }
        case .needsAPIKey:
            Label("New machine. Add an Anthropic API key in Settings to recognise new machines automatically, or fill it in by hand. Next time LiftSnap will remember it.",
                  systemImage: "key.fill")
                .foregroundStyle(.secondary)
        case .failed(let message):
            VStack(alignment: .leading, spacing: 8) {
                Label(message, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)
                Text("Fill in the set by hand, or try again.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("Try again") {
                    Task { await model.analyze(context: context, force: true) }
                }
                .tint(Color.brand)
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
