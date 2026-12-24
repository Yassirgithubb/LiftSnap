import SwiftUI
import SwiftData
import Observation

/// Estimate, question-and-answer refinement, edits and saving for one meal.
@MainActor
@Observable
final class MealReviewViewModel {
    enum Phase: Equatable {
        case idle
        case analyzing
        case refining
        case done
        case needsAPIKey
        case notFood
        case failed(String)
    }

    let media: CapturedMedia
    /// Set when editing a meal you already saved.
    let existing: Meal?

    var phase: Phase = .idle
    var name = ""
    var date: Date
    var items: [FoodEstimate] = []
    var questions: [FoodQuestion] = []
    var notes = ""
    /// Optional words from you: "I only ate half", or the whole meal when there's no photo.
    var details = ""
    var correction = ""

    @ObservationIgnored private var lastResult: FoodResult?
    @ObservationIgnored private let service: FoodRecognitionService

    init(media: CapturedMedia, service: FoodRecognitionService = FoodRecognitionService()) {
        self.media = media
        self.existing = nil
        self.date = media.date
        self.service = service
    }

    init(meal: Meal, service: FoodRecognitionService = FoodRecognitionService()) {
        let image = meal.photo.flatMap(UIImage.init(data:))
        self.media = CapturedMedia(images: image.map { [$0] } ?? [], isVideo: false, date: meal.date)
        self.existing = meal
        self.date = meal.date
        self.name = meal.name
        self.notes = meal.notes
        self.items = meal.items.map(\.estimate)
        self.phase = .done
        self.service = service
    }

    var image: UIImage? { media.images.first }
    var isBusy: Bool { phase == .analyzing || phase == .refining }
    var total: FoodEstimate {
        items.reduce(FoodEstimate(name: "Total", grams: 0, kcal: 0, protein: 0, carbs: 0, fat: 0)) { sum, item in
            FoodEstimate(name: "Total", grams: sum.grams + item.grams, kcal: sum.kcal + item.kcal,
                         protein: sum.protein + item.protein, carbs: sum.carbs + item.carbs, fat: sum.fat + item.fat)
        }
    }
    var averageConfidence: Double {
        guard !items.isEmpty else { return 1 }
        return items.reduce(0) { $0 + $1.confidence } / Double(items.count)
    }
    var unanswered: Int { questions.filter { $0.answer == nil }.count }
    var canSave: Bool { !isBusy && !items.isEmpty }

    // MARK: Estimating

    func start() async {
        guard phase == .idle else { return }
        if media.isManual {
            phase = .done          // Describe it, or add foods by hand.
            return
        }
        await estimate()
    }

    func estimate() async {
        phase = .analyzing
        do {
            let result = try await service.estimate(images: media.images, description: details)
            apply(result)
        } catch {
            handle(error)
        }
    }

    func refine() async {
        guard let previous = lastResult else {
            await estimate()
            return
        }
        phase = .refining
        do {
            let result = try await service.refine(images: media.images, description: details,
                                                  previous: previous, answers: questions, correction: correction)
            correction = ""
            apply(result)
        } catch {
            handle(error)
        }
    }

    private func apply(_ result: FoodResult) {
        lastResult = result
        guard result.isFood else {
            phase = .notFood
            return
        }
        items = result.items
        questions = result.questions
        if name.isEmpty || existing == nil { name = result.mealName }
        notes = result.notes
        phase = .done
    }

    private func handle(_ error: Error) {
        if case RecognitionError.missingAPIKey = error {
            phase = .needsAPIKey
        } else if error is CancellationError {
            phase = .idle
        } else {
            phase = .failed(error.localizedDescription)
        }
    }

    // MARK: Editing

    func answer(_ question: FoodQuestion, with option: String) {
        guard let index = questions.firstIndex(where: { $0.id == question.id }) else { return }
        questions[index].answer = questions[index].answer == option ? nil : option
    }

    func setGrams(_ grams: Double, for item: FoodEstimate) {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[index] = items[index].scaled(to: grams)
    }

    func remove(_ item: FoodEstimate) {
        items.removeAll { $0.id == item.id }
    }

    func add(_ item: FoodEstimate) {
        items.append(item)
    }

    // MARK: Saving

    func save(context: ModelContext) throws {
        let meal: Meal
        if let existing {
            meal = existing
            for item in meal.items { context.delete(item) }
            meal.items = []
        } else {
            meal = Meal(date: date, name: "", photo: image.flatMap { ImageProcessing.jpegData(for: $0) })
            context.insert(meal)
        }
        meal.date = date
        meal.name = name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Meal" : name
        meal.notes = notes
        meal.confidence = averageConfidence
        for estimate in items {
            let item = FoodItem(estimate)
            context.insert(item)
            item.meal = meal
        }
        try context.save()
    }
}
