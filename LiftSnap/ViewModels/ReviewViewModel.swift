import SwiftUI
import SwiftData
import Observation
import Vision

/// What the camera produced: one photo, or a few frames from a short clip.
struct CapturedMedia: Identifiable {
    let id = UUID()
    let images: [UIImage]
    let isVideo: Bool
    let date: Date
}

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

    let media: CapturedMedia
    var phase: Phase = .idle

    var machineName = ""
    var muscleGroup: MuscleGroup = .other
    var weight: Double = 0
    var unit: WeightUnit
    var reps: Int
    var rir: Int?
    var setupNotes = ""
    var machineConfidence: Double = 1
    var weightConfidence: Double = 1
    var notes = ""
    var plan: String?
    var fromGymMemory = false
    /// "Continues your session…" or "Starts a new session".
    var sessionText = ""

    @ObservationIgnored private let service: any MachineRecognitionService
    @ObservationIgnored private var photoPrints: [VNFeaturePrintObservation] = []

    init(media: CapturedMedia, service: (any MachineRecognitionService)? = nil) {
        self.media = media
        self.unit = AppSettings.defaultUnit
        self.reps = AppSettings.prescription.targetReps
        self.service = service ?? ClaudeRecognitionService()
    }

    /// The frame shown and stored with the set.
    var image: UIImage { media.images[media.images.count / 2] }

    var isMachineLowConfidence: Bool { phase == .done && machineConfidence < Self.lowConfidenceThreshold }
    var isWeightLowConfidence: Bool { phase == .done && weightConfidence < Self.lowConfidenceThreshold }
    var hasLowConfidence: Bool { isMachineLowConfidence || isWeightLowConfidence }

    var trimmedName: String { machineName.trimmingCharacters(in: .whitespacesAndNewlines) }
    var canSave: Bool { phase != .analyzing && !trimmedName.isEmpty && weight >= 0 }

    func analyze(context: ModelContext, force: Bool = false) async {
        guard force || phase == .idle else { return }
        phase = .analyzing
        let exercises = (try? context.fetch(FetchDescriptor<Exercise>())) ?? []
        let allSets = (try? context.fetch(FetchDescriptor<SetRecord>())) ?? []
        describeSession(allSets)

        // 1. Gym memory: on the phone, instant, free.
        if photoPrints.isEmpty {
            photoPrints = await GymMemory.featurePrints(for: [image])
        }
        if !fromGymMemory, let match = GymMemory.bestMatch(for: photoPrints, among: exercises) {
            applyMemory(match, allSets: allSets)
        }

        // 2. Claude reads the weight (and the machine, if it's new).
        do {
            let result = try await service.analyze(images: media.images, knownMachines: exercises.map(\.name))
            apply(result, exercises: exercises, allSets: allSets)
            phase = .done
        } catch RecognitionError.missingAPIKey {
            phase = fromGymMemory ? .done : .needsAPIKey
        } catch is CancellationError {
            phase = .idle
        } catch {
            if fromGymMemory {
                notes = "Recognised from your gym memory. Couldn't read the weight: \(error.localizedDescription)"
                phase = .done
            } else {
                phase = .failed(error.localizedDescription)
            }
        }
    }

    private func describeSession(_ allSets: [SetRecord]) {
        if let open = SessionGrouping.openSession(allSets, date: \.date, now: media.date) {
            let minutes = Int(media.date.timeIntervalSince(open.start) / 60)
            sessionText = "Continues your session: \(open.items.count) set\(open.items.count == 1 ? "" : "s"), started \(minutes) min ago"
        } else {
            sessionText = "Starts a new session"
        }
    }

    private func applyMemory(_ match: GymMemory.Match, allSets: [SetRecord]) {
        let exercise = match.exercise
        fromGymMemory = true
        machineName = exercise.name
        muscleGroup = exercise.muscleGroup
        machineConfidence = match.confidence
        setupNotes = exercise.setupNotes
        if let last = exercise.latestSet {
            weight = last.weight
            unit = last.unit
            if let lastReps = last.reps { reps = lastReps }
        }
        weightConfidence = 0
        notes = "Recognised from your gym memory."
        plan = CoachAdapter.plan(for: exercise, allSets: allSets, now: media.date)
    }

    private func apply(_ result: RecognitionResult, exercises: [Exercise], allSets: [SetRecord]) {
        let named = exercises.first { $0.name.caseInsensitiveCompare(result.machineName) == .orderedSame }
        if let named {
            machineName = named.name
            muscleGroup = named.muscleGroup
            machineConfidence = max(result.machineConfidence, fromGymMemory ? machineConfidence : 0)
        } else if fromGymMemory {
            // The photo matched your own photos of this machine: keep your name for it.
            machineConfidence = min(machineConfidence, 0.69)
        } else {
            machineName = result.machineName == "Unknown" ? "" : result.machineName
            muscleGroup = result.muscleGroup
            machineConfidence = result.machineConfidence
        }
        if let resultUnit = result.unit { unit = resultUnit }

        let known = Self.findExercise(named: machineName, in: exercises)
        if let known {
            setupNotes = known.setupNotes
            plan = CoachAdapter.plan(for: known, allSets: allSets, now: media.date)
        }
        let previous = known?.latestSet
        if let previousReps = previous?.reps, !fromGymMemory { reps = previousReps }

        var seen = fromGymMemory ? "Recognised from your gym memory. " : ""
        seen += result.notes
        if let readWeight = result.weight {
            weight = readWeight
            weightConfidence = result.weightConfidence
        } else if let previous {
            weight = previous.weight
            unit = previous.unit
            weightConfidence = 0
            seen += " Weight not readable, prefilled from your last set."
        } else {
            weightConfidence = 0
        }
        notes = seen.trimmingCharacters(in: .whitespaces)
    }

    func save(context: ModelContext) throws {
        let exercises = (try? context.fetch(FetchDescriptor<Exercise>())) ?? []
        let name = trimmedName
        let exercise: Exercise
        if let existing = Self.findExercise(named: name, in: exercises) {
            exercise = existing
            exercise.muscleGroup = muscleGroup
        } else {
            exercise = Exercise(name: name, muscleGroup: muscleGroup, machineName: name)
            context.insert(exercise)
        }
        exercise.setupNotes = setupNotes.trimmingCharacters(in: .whitespacesAndNewlines)
        GymMemory.remember(photoPrints, for: exercise)

        let record = SetRecord(
            date: media.date,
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

    static func findExercise(named name: String, in exercises: [Exercise]) -> Exercise? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return exercises.first { $0.name.caseInsensitiveCompare(trimmed) == .orderedSame }
    }
}
