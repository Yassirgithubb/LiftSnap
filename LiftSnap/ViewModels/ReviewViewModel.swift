import SwiftUI
import SwiftData
import Observation

@MainActor
@Observable
final class ReviewViewModel {
    enum Phase: Equatable {
        case idle
        case analyzing
        case done
        case needsAPIKey
        case failed(String)
    }

    static let lowConfidenceThreshold = 0.7

    let image: UIImage
    var phase: Phase = .idle

    var machineName = ""
    var muscleGroup: MuscleGroup = .other
    var weight: Double = 0
    var unit: WeightUnit
    var reps: Int = 10
    var rir: Int?
    /// Coach's plan for this machine, from your history.
    var plan: String?
    var machineConfidence: Double = 1
    var weightConfidence: Double = 1
    var notes = ""

    @ObservationIgnored private let service: any MachineRecognitionService

    init(image: UIImage, service: (any MachineRecognitionService)? = nil) {
        self.image = image
        self.unit = AppSettings.defaultUnit
        self.reps = AppSettings.prescription.targetReps
        self.service = service ?? ClaudeRecognitionService()
    }

    var isMachineLowConfidence: Bool { phase == .done && machineConfidence < Self.lowConfidenceThreshold }
    var isWeightLowConfidence: Bool { phase == .done && weightConfidence < Self.lowConfidenceThreshold }
    var hasLowConfidence: Bool { isMachineLowConfidence || isWeightLowConfidence }

    var trimmedName: String { machineName.trimmingCharacters(in: .whitespacesAndNewlines) }
    var canSave: Bool { phase != .analyzing && !trimmedName.isEmpty && weight >= 0 }

    func analyze(context: ModelContext, force: Bool = false) async {
        guard force || phase == .idle else { return }
        phase = .analyzing
        do {
            let result = try await service.analyze(image: image)
            apply(result, context: context)
            phase = .done
        } catch RecognitionError.missingAPIKey {
            phase = .needsAPIKey
        } catch is CancellationError {
            phase = .idle
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    private func apply(_ result: RecognitionResult, context: ModelContext) {
        machineName = result.machineName == "Unknown" ? "" : result.machineName
        muscleGroup = result.muscleGroup
        machineConfidence = result.machineConfidence
        notes = result.notes
        if let resultUnit = result.unit { unit = resultUnit }

        let known = Self.findExercise(named: machineName, in: context)
        let previous = known?.latestSet
        plan = known.flatMap { CoachAdapter.plan(for: $0) }
        if let previousReps = previous?.reps { reps = previousReps }

        if let readWeight = result.weight {
            weight = readWeight
            weightConfidence = result.weightConfidence
        } else if let previous {
            // Couldn't read the stack: start from the last weight used on this machine.
            weight = previous.weight
            unit = previous.unit
            weightConfidence = 0
            notes += notes.isEmpty ? "" : " "
            notes += "Weight not readable, prefilled from your last set."
        } else {
            weightConfidence = 0
        }
    }

    func save(context: ModelContext) throws {
        let name = trimmedName
        let exercise: Exercise
        if let existing = Self.findExercise(named: name, in: context) {
            exercise = existing
            exercise.muscleGroup = muscleGroup
        } else {
            exercise = Exercise(name: name, muscleGroup: muscleGroup, machineName: name)
            context.insert(exercise)
        }

        let record = SetRecord(
            weight: weight,
            unit: unit,
            reps: reps,
            rir: rir,
            photo: ImageProcessing.jpegData(for: image),
            confidence: phase == .done ? min(machineConfidence, weightConfidence) : 1
        )
        context.insert(record)
        record.exercise = exercise
        try context.save()
    }

    static func findExercise(named name: String, in context: ModelContext) -> Exercise? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let all = (try? context.fetch(FetchDescriptor<Exercise>())) ?? []
        return all.first { $0.name.caseInsensitiveCompare(trimmed) == .orderedSame }
    }
}
