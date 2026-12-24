import SwiftUI

struct SettingsView: View {
    @AppStorage(AppSettings.modelKey) private var model = AppSettings.defaultModel
    @AppStorage(AppSettings.unitKey) private var defaultUnit: WeightUnit = .kg

    @AppStorage(AppSettings.goalKey) private var goal: TrainingGoal = .hypertrophy
    @AppStorage(AppSettings.experienceKey) private var experience: ExperienceLevel = .beginner
    @AppStorage(AppSettings.calorieGoalKey) private var calorieGoal = 0
    @AppStorage(AppSettings.proteinGoalKey) private var proteinGoal = 0
    @State private var showGoals = false

    @Environment(\.dismiss) private var dismiss
    @State private var apiKeyInput = ""
    @State private var hasKey = false
    @State private var message: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Goal", selection: $goal) {
                        ForEach(TrainingGoal.allCases) { Text($0.title).tag($0) }
                    }
                    Picker("Experience", selection: $experience) {
                        ForEach(ExperienceLevel.allCases) { Text($0.title).tag($0) }
                    }
                    PrescriptionSummary(prescription: Prescription.make(goal: goal, experience: experience))
                    NavigationLink("The research behind the suggestions") { EvidenceView() }
                } header: {
                    Text("Training")
                }

                Section {
                    if hasKey {
                        Label("API key saved on this device", systemImage: "checkmark.seal.fill")
                            .foregroundStyle(.green)
                    }
                    SecureField(hasKey ? "Paste a new key to replace it" : "sk-ant-…", text: $apiKeyInput)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button("Save key", action: saveKey)
                        .disabled(apiKeyInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    if hasKey {
                        Button("Remove key", role: .destructive) {
                            KeychainService.delete(.anthropicAPIKey)
                            refresh()
                            message = "Key removed."
                        }
                    }
                } header: {
                    Text("Anthropic API key")
                } footer: {
                    VStack(alignment: .leading, spacing: 4) {
                        if let message { Text(message) }
                        Text("Stored in the iOS Keychain on this device only, never in the code. Create a key at console.anthropic.com under API Keys. Machines you've already logged are recognised on the phone without a key.")
                    }
                }

                Section {
                    Picker("Model", selection: $model) {
                        ForEach(AppSettings.availableModels, id: \.id) { option in
                            Text(option.label).tag(option.id)
                        }
                    }
                } header: {
                    Text("Recognition")
                } footer: {
                    Text("Each photo is one request. Opus reads weight stacks best; Sonnet and Haiku are faster and cheaper.")
                }

                Section {
                    Button { showGoals = true } label: {
                        LabeledContent("Nutrition goals", value: calorieGoal > 0 ? "\(calorieGoal) kcal · \(proteinGoal) g protein" : "Not set")
                    }
                    .foregroundStyle(.primary)
                    .sheet(isPresented: $showGoals) { NutritionGoalsView() }
                } header: {
                    Text("Food")
                }

                Section("Units") {
                    Picker("Default unit", selection: $defaultUnit) {
                        ForEach(WeightUnit.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }

                Section("Privacy") {
                    Text("Photos are sent to the Anthropic API only when you snap a set or a meal. Your sets, meals and photos stay on this iPhone.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .onAppear(perform: refresh)
        }
    }

    private func saveKey() {
        let key = apiKeyInput.trimmingCharacters(in: .whitespacesAndNewlines)
        if KeychainService.save(key, for: .anthropicAPIKey) {
            apiKeyInput = ""
            message = "Key saved."
        } else {
            message = "Couldn't save the key to the Keychain."
        }
        refresh()
    }

    private func refresh() {
        hasKey = KeychainService.load(.anthropicAPIKey) != nil
    }
}
