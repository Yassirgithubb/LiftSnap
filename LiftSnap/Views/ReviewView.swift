import SwiftUI
import SwiftData

/// Confirm (or fill in) a set: from a photo, a clip, or by hand.
struct ReviewView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Exercise.name) private var exercises: [Exercise]
    @Query private var allSets: [SetRecord]
    @State private var model: ReviewViewModel
    @State private var saveError: String?
    @State private var frameIndex = 0
    @FocusState private var nameFocused: Bool

    init(media: CapturedMedia) {
        _model = State(initialValue: ReviewViewModel(media: media))
    }

    /// Known exercises matching what's typed, for one-tap picking.
    private var suggestions: [Exercise] {
        let text = model.trimmedName
        let pool = exercises.filter { $0.name.caseInsensitiveCompare(text) != .orderedSame }
        guard !text.isEmpty else { return Array(pool.sorted { ($0.latestSet?.date ?? .distantPast) > ($1.latestSet?.date ?? .distantPast) }.prefix(8)) }
        return Array(pool.filter { $0.name.localizedCaseInsensitiveContains(text) }.prefix(8))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if model.media.isManual {
                        Label("Adding a set by hand", systemImage: "square.and.pencil")
                            .font(.headline)
                    } else {
                        preview
                        status
                    }
                    Label(model.sessionText, systemImage: "clock.arrow.circlepath")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                if !model.choices.isEmpty {
                    choicesSection
                }

                exerciseSection
                setSection

                if let plan = model.plan {
                    Section("Coach") {
                        Label(plan, systemImage: "sparkles").font(.callout)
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
            .scrollDismissesKeyboard(.interactively)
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
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { nameFocused = false; hideKeyboard() }
                }
            }
            .task {
                await model.analyze(context: context)
                if model.media.isManual && model.trimmedName.isEmpty { nameFocused = true }
            }
            .alert("Couldn't save", isPresented: Binding(get: { saveError != nil }, set: { if !$0 { saveError = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(saveError ?? "")
            }
        }
        .interactiveDismissDisabled(model.phase == .analyzing)
    }

    // MARK: Sections

    private var choicesSection: some View {
        Section {
            ForEach(model.choices) { choice in
                Button {
                    withAnimation { model.pick(choice, context: context) }
                } label: {
                    HStack {
                        Image(systemName: choice.muscleGroup.symbol)
                            .foregroundStyle(Color.brand)
                            .frame(width: 28)
                        VStack(alignment: .leading) {
                            Text(choice.name).foregroundStyle(.primary)
                            Text(choice.muscleGroup.displayName + (choice.fromMemory ? " · looks like one from your gym" : ""))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if choice.name.caseInsensitiveCompare(model.trimmedName) == .orderedSame {
                            Image(systemName: "checkmark").foregroundStyle(Color.brand)
                        }
                    }
                }
            }
            Button("Something else: type it below") {
                model.choices = []
                model.machineName = ""
                nameFocused = true
            }
            .font(.subheadline)
        } header: {
            Text("Which exercise is it?")
        } footer: {
            Text("LiftSnap isn't sure from the photo. Tap the right one.")
        }
    }

    private var exerciseSection: some View {
        Section("Exercise") {
            HStack {
                TextField("Exercise, e.g. Chest Press", text: $model.machineName)
                    .textInputAutocapitalization(.words)
                    .focused($nameFocused)
                    .font(.headline)
                if model.fromGymMemory {
                    Image(systemName: "brain.head.profile")
                        .foregroundStyle(Color.brand)
                        .accessibilityLabel("From your gym memory")
                }
                if model.isMachineLowConfidence { checkBadge }
            }
            .lowConfidence(model.isMachineLowConfidence)

            if !suggestions.isEmpty && (nameFocused || model.trimmedName.isEmpty) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(suggestions) { exercise in
                            Chip(title: exercise.name, systemImage: exercise.muscleGroup.symbol) {
                                model.choose(exercise, allSets: allSets)
                                nameFocused = false
                            }
                        }
                    }
                }
                .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
            }

            Picker("Main muscle", selection: $model.muscleGroup) {
                ForEach(MuscleGroup.allCases) { group in
                    Label(group.displayName, systemImage: group.symbol).tag(group)
                }
            }
            .onChange(of: model.muscleGroup) { _, main in model.secondaryMuscles.remove(main) }

            VStack(alignment: .leading, spacing: 8) {
                Text("Also works").font(.subheadline).foregroundStyle(.secondary)
                FlowLayout(spacing: 6) {
                    ForEach(MuscleGroup.allCases.filter { $0 != model.muscleGroup && $0 != .other }) { group in
                        Chip(title: group.displayName, selected: model.secondaryMuscles.contains(group)) {
                            model.toggleSecondary(group)
                        }
                    }
                }
            }
            .padding(.vertical, 4)

            TextField("Setup notes (seat 4, pin 2…)", text: $model.setupNotes, axis: .vertical)
                .font(.callout)
        }
        .disabled(model.phase == .analyzing)
    }

    private var setSection: some View {
        Section {
            ValueStepper(title: model.twoSided ? "Per side" : "Weight",
                         value: $model.weight,
                         step: model.unit.step / (model.twoSided ? 2 : 1),
                         unit: model.unit.rawValue,
                         editable: true,
                         highlight: model.isWeightLowConfidence)
                .lowConfidence(model.isWeightLowConfidence)

            Toggle(isOn: Binding(get: { model.twoSided }, set: { model.setTwoSided($0) })) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Loaded on both sides")
                    Text(model.twoSided
                         ? "Total \(model.totalWeight.weightString) \(model.unit.rawValue) (same weight each side)"
                         : "For plate-loaded machines and barbells")
                        .font(.caption)
                        .foregroundStyle(model.twoSided ? Color.brand : .secondary)
                }
            }
            .tint(Color.brand)

            Picker("Unit", selection: $model.unit) {
                ForEach(WeightUnit.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)

            ValueStepper(title: "Reps", value: $model.reps.asDouble, step: 1, range: 1...100)

            RIRPicker(rir: $model.rir)
        } header: {
            Text("Set")
        } footer: {
            Text("Reps left in the tank: how many more you could have done with good form. The coach uses it to pick your next weight.")
        }
        .disabled(model.phase == .analyzing)
    }

    // MARK: Pieces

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
            .frame(height: 260)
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
            if !model.choices.isEmpty {
                Label("Not sure which exercise this is: pick one below.", systemImage: "questionmark.circle.fill")
                    .foregroundStyle(.orange)
            } else if model.hasLowConfidence {
                Label("Double-check the fields in orange.", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            } else {
                Label("Recognised. Add your reps and save.", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(Color.brand)
            }
        case .needsAPIKey:
            Label("New machine. Add an Anthropic API key in Settings to recognise new machines automatically, or fill it in below. Next time LiftSnap will remember it.",
                  systemImage: "key.fill")
                .foregroundStyle(.secondary)
        case .failed(let message):
            VStack(alignment: .leading, spacing: 8) {
                Label(message, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)
                Text("Fill in the set below, or try again.")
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

func hideKeyboard() {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
}

private extension View {
    func lowConfidence(_ isLow: Bool) -> some View {
        listRowBackground(isLow ? Color.orange.opacity(0.18) : nil)
    }
}
