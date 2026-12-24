import UIKit

/// A multiple-choice question Claude asks when the photo leaves something uncertain
/// that changes the calories (cooking oil, sauce, a hidden portion…).
struct FoodQuestion: Identifiable, Equatable {
    var id = UUID()
    var text: String
    var options: [String]
    var answer: String?
}

struct FoodResult: Equatable {
    var isFood: Bool
    var mealName: String
    var items: [FoodEstimate]
    var questions: [FoodQuestion]
    var notes: String
    /// The model's answer as JSON, sent back with your answers so it can refine its estimate.
    var rawJSON: String
}

/// Estimates calories and macros from a photo (or a description) with Claude vision.
/// Prioritises accuracy: it reasons about portion size and hidden fats, and asks up to three
/// quick questions when an answer would change the total noticeably.
struct FoodRecognitionService {
    var model: String = AppSettings.currentModel
    var apiKeyProvider: () -> String? = { KeychainService.load(.anthropicAPIKey) }
    var session: URLSession = .shared
    var timeout: TimeInterval = 120

    /// First estimate. `description` is optional extra text ("half portion", or a meal with no photo).
    func estimate(images: [UIImage], description: String) async throws -> FoodResult {
        let content = userContent(images: images, text: firstPrompt(description: description, hasImage: !images.isEmpty))
        return try await send(messages: [["role": "user", "content": content]])
    }

    /// Second pass with your answers (and any correction you typed).
    func refine(images: [UIImage], description: String, previous: FoodResult, answers: [FoodQuestion], correction: String) async throws -> FoodResult {
        var reply = "My answers:\n"
        for q in answers {
            reply += "- \(q.text) → \(q.answer ?? "not sure")\n"
        }
        let extra = correction.trimmingCharacters(in: .whitespacesAndNewlines)
        if !extra.isEmpty { reply += "Also: \(extra)\n" }
        reply += "Update the estimate with this. Only ask another question if something would still change the total by more than about 15 %. Return the JSON."
        let messages: [[String: Any]] = [
            ["role": "user", "content": userContent(images: images, text: firstPrompt(description: description, hasImage: !images.isEmpty))],
            ["role": "assistant", "content": [["type": "text", "text": previous.rawJSON]]],
            ["role": "user", "content": [["type": "text", "text": reply]]],
        ]
        return try await send(messages: messages)
    }

    // MARK: Request

    private func firstPrompt(description: String, hasImage: Bool) -> String {
        var text = hasImage ? "Here is a photo of what I'm about to eat." : "I'm logging a meal without a photo."
        let extra = description.trimmingCharacters(in: .whitespacesAndNewlines)
        if !extra.isEmpty { text += " Details from me: \(extra)" }
        return text + " Estimate it as accurately as you can and return the JSON."
    }

    private func userContent(images: [UIImage], text: String) -> [[String: Any]] {
        var content: [[String: Any]] = images.prefix(3).compactMap { ImageProcessing.jpegData(for: $0) }.map { jpeg in
            ["type": "image", "source": ["type": "base64", "media_type": "image/jpeg", "data": jpeg.base64EncodedString()]]
        }
        content.append(["type": "text", "text": text])
        return content
    }

    private func send(messages: [[String: Any]]) async throws -> FoodResult {
        guard let apiKey = apiKeyProvider()?.trimmingCharacters(in: .whitespacesAndNewlines), !apiKey.isEmpty else {
            throw RecognitionError.missingAPIKey
        }
        var request = URLRequest(url: ClaudeRecognitionService.endpoint, timeoutInterval: timeout)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue(ClaudeRecognitionService.apiVersion, forHTTPHeaderField: "anthropic-version")
        let fallback = ClaudeRecognitionService.supportsServerFallback(model)
        if fallback { request.setValue("server-side-fallback-2026-07-01", forHTTPHeaderField: "anthropic-beta") }

        var body: [String: Any] = [
            "model": model,
            "max_tokens": 16000,
            "system": Self.systemPrompt,
            "output_config": [
                "effort": "high",
                "format": ["type": "json_schema", "schema": Self.schema],
            ],
            "messages": messages,
        ]
        if fallback { body["fallbacks"] = "default" }
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch let error as URLError where error.code == .timedOut {
            throw RecognitionError.timeout
        } catch let error as URLError where error.code == .notConnectedToInternet || error.code == .networkConnectionLost {
            throw RecognitionError.offline
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw RecognitionError.network(error.localizedDescription)
        }
        guard let http = response as? HTTPURLResponse else { throw RecognitionError.invalidResponse("no HTTP response") }
        guard (200..<300).contains(http.statusCode) else {
            throw RecognitionError.http(status: http.statusCode, message: ClaudeRecognitionService.apiErrorMessage(from: data))
        }
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw RecognitionError.invalidResponse("not JSON")
        }
        switch root["stop_reason"] as? String {
        case "refusal": throw RecognitionError.refused
        case "max_tokens": throw RecognitionError.invalidResponse("answer was cut off")
        default: break
        }
        let text = (root["content"] as? [[String: Any]] ?? [])
            .filter { $0["type"] as? String == "text" }
            .compactMap { $0["text"] as? String }
            .joined()
        return try Self.parse(text)
    }

    // MARK: Prompt and schema

    static let systemPrompt = """
    You are the nutrition engine of a fitness app. The user photographs a meal (or describes it) \
    and you estimate its calories and macros. Accuracy matters more than speed.

    How to estimate:
    1. List every visible component separately (e.g. grilled chicken breast, white rice, \
    broccoli, olive-oil dressing). Include drinks, sauces, dressings, butter, cheese and oil.
    2. Estimate each portion in grams of the food as served (cooked weight). Use size cues: \
    a dinner plate is about 26 cm across, a fork about 19 cm, a can 12 cm tall, a hand about \
    18 cm long. Think about depth and hidden food under other items.
    3. Use standard food-composition values (USDA FoodData Central style) for that food as \
    cooked. Include cooking fat when food looks fried, sautéed, roasted or glossy: \
    restaurant and home cooking usually add 5–15 g of oil per portion.
    4. Calories must match the macros: protein 4, carbs 4, fat 9 kcal per gram (alcohol 7).
    5. Never round to suspiciously neat numbers; give your best estimate.

    Questions: if something you cannot see would change the total by more than about 15 %, \
    ask up to 3 short multiple-choice questions, each with 2–4 concrete options (for example \
    "How was the chicken cooked?" with "Grilled, no oil" / "Pan-fried in oil" / "Breaded and fried", \
    or "How much rice is under the curry?" with "About 150 g" / "About 250 g" / "About 350 g"). \
    Don't ask about anything clearly visible. Still give your best full estimate now, assuming \
    the most likely answer. If you're confident, questions is empty.

    is_food: false if the photo shows no food or drink; then items and questions are empty.
    meal_name: a short name, e.g. "Chicken, rice and broccoli".
    confidence per item: 0 to 1.
    notes: one sentence on what drives the estimate, e.g. "Assumed 1 tbsp olive oil on the salad."
    """

    static let schema: [String: Any] = [
        "type": "object",
        "additionalProperties": false,
        "required": ["is_food", "meal_name", "items", "questions", "notes"],
        "properties": [
            "is_food": ["type": "boolean"],
            "meal_name": ["type": "string"],
            "items": [
                "type": "array",
                "items": [
                    "type": "object",
                    "additionalProperties": false,
                    "required": ["name", "grams", "kcal", "protein_g", "carbs_g", "fat_g", "confidence"],
                    "properties": [
                        "name": ["type": "string"],
                        "grams": ["type": "number"],
                        "kcal": ["type": "number"],
                        "protein_g": ["type": "number"],
                        "carbs_g": ["type": "number"],
                        "fat_g": ["type": "number"],
                        "confidence": ["type": "number"],
                    ],
                ],
            ],
            "questions": [
                "type": "array",
                "items": [
                    "type": "object",
                    "additionalProperties": false,
                    "required": ["question", "options"],
                    "properties": [
                        "question": ["type": "string"],
                        "options": ["type": "array", "items": ["type": "string"]],
                    ],
                ],
            ],
            "notes": ["type": "string"],
        ],
    ]

    private struct Payload: Decodable {
        struct Item: Decodable {
            var name: String?
            var grams: Double?
            var kcal: Double?
            var protein_g: Double?
            var carbs_g: Double?
            var fat_g: Double?
            var confidence: Double?
        }
        struct Question: Decodable {
            var question: String?
            var options: [String]?
        }
        var is_food: Bool?
        var meal_name: String?
        var items: [Item]?
        var questions: [Question]?
        var notes: String?
    }

    static func parse(_ text: String) throws -> FoodResult {
        guard let start = text.firstIndex(of: "{"), let end = text.lastIndex(of: "}"), start < end else {
            throw RecognitionError.invalidResponse("no JSON object in reply")
        }
        let json = String(text[start...end])
        guard let payload = try? JSONDecoder().decode(Payload.self, from: Data(json.utf8)) else {
            throw RecognitionError.invalidResponse("malformed JSON")
        }
        let items: [FoodEstimate] = (payload.items ?? []).compactMap { item in
            guard let name = item.name?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty else { return nil }
            func clean(_ v: Double?, max limit: Double) -> Double { min(max(v ?? 0, 0), limit) }
            let protein = clean(item.protein_g, max: 500), carbs = clean(item.carbs_g, max: 1000), fat = clean(item.fat_g, max: 500)
            var kcal = clean(item.kcal, max: 10000)
            if kcal == 0 { kcal = Nutrition.calories(protein: protein, carbs: carbs, fat: fat) }
            return FoodEstimate(name: name, grams: clean(item.grams, max: 5000), kcal: kcal,
                                protein: protein, carbs: carbs, fat: fat,
                                confidence: min(max(item.confidence ?? 0.5, 0), 1))
        }
        let questions: [FoodQuestion] = (payload.questions ?? []).prefix(3).compactMap { q in
            guard let text = q.question, !text.isEmpty else { return nil }
            let options = (q.options ?? []).filter { !$0.isEmpty }.prefix(4)
            return options.count >= 2 ? FoodQuestion(text: text, options: Array(options)) : nil
        }
        return FoodResult(isFood: payload.is_food ?? !items.isEmpty,
                          mealName: payload.meal_name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "",
                          items: items, questions: questions, notes: payload.notes ?? "", rawJSON: json)
    }
}
