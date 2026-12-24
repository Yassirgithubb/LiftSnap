import Foundation

enum AppSettings {
    static let modelKey = "claudeModel"
    static let unitKey = "defaultUnit"
    static let goalKey = "trainingGoal"
    static let experienceKey = "experienceLevel"
    static let onboardedKey = "hasCompletedOnboarding"
    static let calorieGoalKey = "dailyCalorieGoal"
    static let proteinGoalKey = "dailyProteinGoal"
    static let cameraModeKey = "cameraMode"

    static let defaultModel = "claude-opus-5-5"

    static let availableModels: [(id: String, label: String)] = [
        ("claude-opus-5-5", "Claude Opus 5.5 (most accurate)"),
        ("claude-sonnet-5-5", "Claude Sonnet 5.5 (faster, cheaper)"),
        ("claude-haiku-5-5", "Claude Haiku 5.5 (cheapest)"),
    ]

    static var currentModel: String {
        UserDefaults.standard.string(forKey: modelKey) ?? defaultModel
    }

    static var defaultUnit: WeightUnit {
        WeightUnit(rawValue: UserDefaults.standard.string(forKey: unitKey) ?? "") ?? .kg
    }

    static var goal: TrainingGoal {
        TrainingGoal(rawValue: UserDefaults.standard.string(forKey: goalKey) ?? "") ?? .hypertrophy
    }

    static var experience: ExperienceLevel {
        ExperienceLevel(rawValue: UserDefaults.standard.string(forKey: experienceKey) ?? "") ?? .beginner
    }

    static var prescription: Prescription {
        Prescription.make(goal: goal, experience: experience)
    }
}
