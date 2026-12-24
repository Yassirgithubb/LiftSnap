import SwiftUI
import SwiftData
import Observation
import Vision

/// What the camera produced: one photo, a few frames from a short clip, or nothing
/// (a set added by hand).
struct CapturedMedia: Identifiable {
    let id = UUID()
    let images: [UIImage]
    let isVideo: Bool
    let date: Date

    static func manual(date: Date = .now) -> CapturedMedia {
        CapturedMedia(images: [], isVideo: false, date: date)
    }

    var isManual: Bool { images.isEmpty }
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

    /// One possible exercise when LiftSnap isn't sure.
    struct Choice: Identifiable, Hashable {
        var name: String
        var muscleGroup: MuscleGroup
        var fromMemory: Bool
        var id: String { name.lowercased() }
    }

    static let lowConfidenceThreshold = 0.7

    let media: CapturedMedia
    var phase: Phase = .idle

    var machineName = ""
    var muscleGroup: MuscleGroup = .other
    /// The movement, which decides which muscle parts the set counts for. nil = guess from the name.
    var pattern: MovementPattern?
    /// Per side when `twoSided`, otherwise the total.
    var weight: Double = 0
    var twoSided = false
    var unit: WeightUnit
    var reps: Int
    var rir: Int?
    var setupNotes = ""
    var machineConfidence: Double = 1
    var weightConfidence: Double = 1
    var notes = ""
    var plan: String?
    /// Your last session on this exercise, when it's one you've done before.
    var lastTime: CoachAdapter.LastTime?
    var fromGymMemory = false
    var sessionText = ""
    /// Shown as "Which one is it?" when the exercise is ambiguous.
    var choices: [Choice] = []

    @ObservationIgnored private let service: any MachineRecognitionService
    @ObservationIgnored private var photoPrints: [VNFeaturePrintObservation] = []

    init(media: CapturedMedia, service: (any MachineRecognitionService)? = nil) {
        self.media = media
        self.unit = AppSettings.defaultUnit
        self.reps = AppSettings.prescription.targetReps
        self.service = service ?? ClaudeRecognitionService()
    }

    /// The frame shown and stored with the set.
    var image: UIImage? { media.images.isEmpty ? nil : media.images[media.images.count / 2] }

    var totalWeight: Double { twoSided ? weight * 2 : weight }

    var isMachineLowConfidence: Bool { phase == .done && machineConfidence < Self.lowConfidenceThreshold }
    var isWeightLowConfidence: Bool { phase == .done && weightConfidence < Self.lowConfidenceThreshold }
    var hasLowConfidence: Bool { isMachineLowConfidence || isWeightLowConfidence }

    var trimmedName: String { machineName.trimmingCharacters(in: .whitespacesAndNewlines) }
    /// Names you've logged before, loaded when the screen opens.
    var existingNames: [String] = []
    /// Only exercises from the list (or ones you already have) can be saved: no duplicates.
    var isListedName: Bool {
        ExerciseCatalog.find(trimmedName) != nil
            || existingNames.contains { $0.caseInsensitiveCompare(trimmedName) == .orderedSame }
    }
    var canSave: Bool { phase != .analyzing && isListedName && weight >= 0 }

    // MARK: Analysis

    func analyze(context: ModelContext, force: Bool = false) async {
        guard force || phase == .idle else { return }
        let exercises = (try? context.fetch(FetchDescriptor<Exercise>())) ?? []
        let allSets = (try? context.fetch(FetchDescriptor<SetRecord>())) ?? []
        existingNames = exercises.map(\.name)
        describeSession(allSets)

        guard let image else {
            // Added by hand: start from your last exercise this session, if any.
            phase = .done
            if let last = SessionGrouping.openSession(allSets, date: \.date, now: media.date)?.items.last?.exercise {
                choose(last, allSets: allSets)
                machineConfidence = 1
            }
            return
        }

        phase = .analyzing

        // 1. Gym memory: on the phone, instant, free.
        if photoPrints.isEmpty {
            photoPrints = await GymMemory.featurePrints(for: [image])
        }
        if !fromGymMemory {
            if let match = GymMemory.bestMatch(for: photoPrints, among: exercises) {
                applyMemory(match, allSets: allSets)
            } else {
                let near = GymMemory.candidates(for: photoPrints, among: exercises)
                choices = near.map { Choice(name: $0.name, muscleGroup: $0.muscleGroup, fromMemory: true) }
            }
        }

        // 2. Claude reads the weight (and the machine, if it's new).
        do {
            let result = try await service.analyze(images: media.images, knownMachines: exercises.map(\.name))
            apply(result, exercises: exercises, allSets: allSets)
            phase = .done
        } catch RecognitionError.missingAPIKey {
            phase = (fromGymMemory || !choices.isEmpty) ? .done : .needsAPIKey
            if !fromGymMemory, !choices.isEmpty { machineConfidence = 0.5 }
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
            let minutes = max(0, Int(media.date.timeIntervalSince(open.start) / 60))
            sessionText = "Adds to your session: \(open.items.count) set\(open.items.count == 1 ? "" : "s") so far, started \(minutes) min ago"
        } else {
            sessionText = "Starts a new session"
        }
    }

    private func applyMemory(_ match: GymMemory.Match, allSets: [SetRecord]) {
        fromGymMemory = true
        choose(match.exercise, allSets: allSets)
        machineConfidence = match.confidence
        weightConfidence = 0
        notes = "Recognised from your gym memory."
    }

    private func apply(_ result: RecognitionResult, exercises: [Exercise], allSets: [SetRecord]) {
        let named = Self.findExercise(named: result.machineName, in: exercises)
        if let named {
            if !fromGymMemory { choose(named, allSets: allSets) }
            machineConfidence = max(result.machineConfidence, fromGymMemory ? machineConfidence : 0)
        } else if fromGymMemory {
            // The photo matched your own photos of this machine: keep your name for it.
            machineConfidence = min(machineConfidence, 0.69)
        } else if let entry = ExerciseCatalog.find(result.machineName) {
            applyCatalog(entry)
            machineConfidence = result.machineConfidence
        } else {
            machineName = ""
            muscleGroup = result.muscleGroup
            pattern = result.movement
            machineConfidence = 0
        }
        if let resultUnit = result.unit { unit = resultUnit }

        // Ambiguity: the model's best guess, its alternatives, and look-alikes from your gym.
        var options = choices
        let aiOptions = [RecognitionResult.Alternative(machineName: result.machineName, muscleGroup: result.muscleGroup)]
            + result.alternatives
        for alt in aiOptions where alt.machineName != "Unknown" {
            let known = Self.findExercise(named: alt.machineName, in: exercises)
            let choice = Choice(name: known?.name ?? alt.machineName, muscleGroup: known?.muscleGroup ?? alt.muscleGroup, fromMemory: false)
            if !options.contains(where: { $0.id == choice.id }) { options.append(choice) }
        }
        let ambiguous = !result.alternatives.isEmpty || machineConfidence < Self.lowConfidenceThreshold
        choices = ambiguous && options.count > 1 ? Array(options.prefix(4)) : []

        let known = Self.findExercise(named: machineName, in: exercises)
        let previous = known?.latestSet

        var seen = fromGymMemory ? "Recognised from your gym memory. " : ""
        seen += result.notes
        twoSided = result.twoSided || (known?.isTwoSided ?? false)
        if let total = result.weight {
            weight = twoSided ? (result.perSideWeight ?? total / 2) : total
            weightConfidence = result.weightConfidence
        } else if let previous {
            twoSided = known?.isTwoSided ?? twoSided
            weight = twoSided ? previous.weight / 2 : previous.weight
            unit = previous.unit
            weightConfidence = 0
            seen += " Weight not readable, prefilled from your last set."
        } else {
            weightConfidence = 0
        }
        notes = seen.trimmingCharacters(in: .whitespaces)
    }

    // MARK: Choosing an exercise

    /// Fill everything from an exercise you've logged before.
    func choose(_ exercise: Exercise, allSets: [SetRecord]) {
        machineName = exercise.name
        muscleGroup = exercise.muscleGroup
        pattern = exercise.pattern
        setupNotes = exercise.setupNotes
        twoSided = exercise.isTwoSided
        if let last = exercise.latestSet {
            weight = exercise.isTwoSided ? last.weight / 2 : last.weight
            unit = last.unit
            if let lastReps = last.reps { reps = lastReps }
        }
        plan = CoachAdapter.plan(for: exercise, allSets: allSets, now: media.date)
        let inSession = SessionGrouping.openSession(exercise.sets, date: \.date, now: media.date) != nil
        lastTime = inSession ? nil : CoachAdapter.lastTime(for: exercise, now: media.date)
        if lastTime != nil { plan = nil }
        machineConfidence = 1
    }

    /// The movement shown and saved: the one picked, else a guess from the name.
    var effectivePattern: MovementPattern? { pattern ?? MovementPattern.guess(name: trimmedName) }

    /// Use the weight the coach suggests from last time.
    func useSuggestedStart() {
        guard let start = lastTime?.startWeight else { return }
        weight = twoSided ? start / 2 : start
        if let u = lastTime?.unit { unit = u }
        weightConfidence = 1
    }

    /// The user tapped one of the "Which one is it?" options.
    func pick(_ choice: Choice, context: ModelContext) {
        select(choice.name, context: context)
    }

    /// Picks an exercise by name: one you've logged before, or one from the list.
    func select(_ name: String, context: ModelContext) {
        let exercises = (try? context.fetch(FetchDescriptor<Exercise>())) ?? []
        let allSets = (try? context.fetch(FetchDescriptor<SetRecord>())) ?? []
        let keepWeight = (!media.isManual && weightConfidence >= Self.lowConfidenceThreshold) ? (weight, twoSided) : nil
        if let known = Self.findExercise(named: name, in: exercises) {
            choose(known, allSets: allSets)
        } else if let entry = ExerciseCatalog.find(name) {
            applyCatalog(entry)
        }
        if let keepWeight { (weight, twoSided) = keepWeight }
        machineConfidence = 1
        choices = []
    }

    /// Fill in a list exercise you haven't logged yet.
    func applyCatalog(_ entry: CatalogExercise) {
        machineName = entry.name
        muscleGroup = entry.group
        pattern = entry.pattern
        setTwoSided(entry.twoSided)
        setupNotes = ""
        plan = nil
        lastTime = nil
    }

    /// Switching two-sided keeps the total the same.
    func setTwoSided(_ value: Bool) {
        guard value != twoSided else { return }
        weight = value ? weight / 2 : weight * 2
        twoSided = value
    }

    // MARK: Saving

    func save(context: ModelContext) throws {
        let exercises = (try? context.fetch(FetchDescriptor<Exercise>())) ?? []
        let name = trimmedName
        let exercise: Exercise
        if let existing = Self.findExercise(named: name, in: exercises) {
            exercise = existing
            exercise.muscleGroup = muscleGroup
        } else {
            let entry = ExerciseCatalog.find(name)
            exercise = Exercise(name: entry?.name ?? name, muscleGroup: entry?.group ?? muscleGroup, machineName: name)
            exercise.pattern = entry?.pattern
            context.insert(exercise)
        }
        if let chosen = effectivePattern { exercise.pattern = chosen }
        exercise.isTwoSided = twoSided
        exercise.setupNotes = setupNotes.trimmingCharacters(in: .whitespacesAndNewlines)
        GymMemory.remember(photoPrints, for: exercise)

        let record = SetRecord(
            date: media.date,
            weight: totalWeight,
            unit: unit,
            reps: reps,
            rir: rir,
            photo: image.flatMap { ImageProcessing.jpegData(for: $0) },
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
