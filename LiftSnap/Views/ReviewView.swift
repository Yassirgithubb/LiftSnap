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
    @State private var showPicker = false

    init(media: CapturedMedia) {
        _model = State(initialValue: ReviewViewModel(media: media))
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

                if let last = model.lastTime {
                    LastTimeSection(lastTime: last, twoSided: model.twoSided, onUse: model.useSuggestedStart)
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
                if model.media.isManual && model.trimmedName.isEmpty { showPicker = true }
                if !model.media.isManual && model.phase == .done && model.trimmedName.isEmpty && model.choices.isEmpty { showPicker = true }
            }
            .sheet(isPresented: $showPicker) {
                ExercisePickerView(selected: model.trimmedName) { name in
                    withAnimation { model.select(name, context: context) }
                }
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
            Button("Something else: choose from the list") {
                model.choices = []
                showPicker = true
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
            Button { showPicker = true } label: {
                HStack(spacing: 12) {
                    Image(systemName: model.isListedName ? model.muscleGroup.symbol : "magnifyingglass")
                        .font(.title3)
                        .foregroundStyle(Color.brandInk)
                        .frame(width: 40, height: 40)
                        .background(Color.brand, in: RoundedRectangle(cornerRadius: 12))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.isListedName ? model.trimmedName : "Choose exercise")
                            .font(.headline)
                            .foregroundStyle(.primary)
                        Text(model.isListedName ? "Tap to change" : "Pick from the list so nothing is logged twice")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if model.fromGymMemory {
                        Image(systemName: "brain.head.profile")
                            .foregroundStyle(Color.brand)
                            .accessibilityLabel("From your gym memory")
                    }
                    if model.isMachineLowConfidence { checkBadge }
                    Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.secondary)
                }
            }
            .lowConfidence(model.isMachineLowConfidence)

            if model.isListedName {
                if ExerciseCatalog.find(model.trimmedName) != nil {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Each set counts for").font(.caption).foregroundStyle(.secondary)
                        CreditChips(credits: MuscleCredit.credits(pattern: model.effectivePattern, group: model.muscleGroup))
                        if let pattern = model.effectivePattern {
                            Text(pattern.credit.note).font(.caption).foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.vertical, 4)
                } else {
                    MovementPicker(selection: Binding(get: { model.effectivePattern }, set: { model.pattern = $0 }),
                                   fallback: model.muscleGroup)
                }
            }

            TextField("Setup notes (seat 4, pin 2…)", text: $model.setupNotes, axis: .vertical)
                .font(.callout)
                .focused($nameFocused)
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
