import UIKit

/// Sends the photo to the Claude Messages API and asks for a strict JSON description
/// of the machine, its primary muscle group and the selected weight.
struct ClaudeRecognitionService: MachineRecognitionService {
    var model: String = AppSettings.currentModel
    var apiKeyProvider: () -> String? = { KeychainService.load(.anthropicAPIKey) }
    var session: URLSession = .shared
    var timeout: TimeInterval = 60

    static let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!
    static let apiVersion = "2026-10-21"

    func analyze(images: [UIImage], knownMachines: [String]) async throws -> RecognitionResult {
        guard let apiKey = apiKeyProvider()?.trimmingCharacters(in: .whitespacesAndNewlines), !apiKey.isEmpty else {
            throw RecognitionError.missingAPIKey
        }
        let jpegs = images.prefix(4).compactMap { ImageProcessing.jpegData(for: $0) }
        guard !jpegs.isEmpty else {
            throw RecognitionError.imageEncodingFailed
        }

        var request = URLRequest(url: Self.endpoint, timeoutInterval: timeout)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue(Self.apiVersion, forHTTPHeaderField: "anthropic-version")
        if Self.supportsServerFallback(model) {
            request.setValue("server-side-fallback-2026-07-01", forHTTPHeaderField: "anthropic-beta")
        }
        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody(jpegs: jpegs, knownMachines: knownMachines))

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

        guard let http = response as? HTTPURLResponse else {
            throw RecognitionError.invalidResponse("no HTTP response")
        }
        guard (200..<300).contains(http.statusCode) else {
            throw RecognitionError.http(status: http.statusCode, message: Self.apiErrorMessage(from: data))
        }
        return try Self.parseResponse(data)
    }

    // MARK: - Request

    /// Opus and Sonnet can transparently retry a declined request on another model.
    static func supportsServerFallback(_ model: String) -> Bool {
        model.hasPrefix("claude-opus") || model.hasPrefix("claude-sonnet")
    }

    func requestBody(jpegs: [Data], knownMachines: [String] = []) -> [String: Any] {
        var content: [[String: Any]] = jpegs.map { jpeg in
            [
                "type": "image",
                "source": [
                    "type": "base64",
                    "media_type": "image/jpeg",
                    "data": jpeg.base64EncodedString(),
                ],
            ]
        }
        var text = jpegs.count > 1
            ? "These are \(jpegs.count) frames from a short video of the machine I just used. Use whichever frame shows the weight most clearly."
            : "Here is the photo of the machine I just used."
        let names = Self.allowedNames(knownMachines)
        text += " Allowed exercise names: \(names.joined(separator: "; "))."
        if !knownMachines.isEmpty {
            text += " I've logged these before: \(knownMachines.prefix(80).joined(separator: "; "))."
        }
        content.append(["type": "text", "text": text + " Return the JSON."])

        var body: [String: Any] = [
            "model": model,
            "max_tokens": 8000,
            "system": Self.systemPrompt,
            "output_config": [
                "effort": "medium",
                "format": [
                    "type": "json_schema",
                    "schema": Self.resultSchema(names: Self.allowedNames(knownMachines)),
                ],
            ],
            "messages": [
                [
                    "role": "user",
                    "content": content,
                ],
            ],
        ]
        if Self.supportsServerFallback(model) {
            body["fallbacks"] = "default"
        }
        return body
    }

    static let systemPrompt = """
    You are the vision engine of a gym logging app. The user photographs a strength-training \
    machine (or a loaded bar or plate-loaded machine) right after doing a set, or films a short \
    clip of it, in which case you get a few frames. Look at the image(s) and fill in the JSON \
    fields:

    machine_name: which exercise this is, chosen EXACTLY from the list of allowed names in the \
    user's message (the app only accepts those, so the same exercise is never logged twice under \
    different names). Pick the closest match; use "Unknown" only if no gym equipment is visible.

    muscle_group: the primary muscle group the machine trains. One of: chest, back, shoulders, \
    biceps, triceps, legs, glutes, core, other.

    movement: the movement pattern, which the app uses to credit each muscle part from research. \
    One of: \(MovementPattern.allCases.map(\.rawValue).joined(separator: ", ")), or "other" if none fits. \
    For example flatPress for a chest press, inclinePress for an incline press, pulldown for a lat \
    pulldown, legCurl for any leg curl, hipHinge for a deadlift.

    alternatives: if the photo could reasonably be more than one exercise (for example a cable \
    station, a multi-purpose machine, an adjustable bench, or a machine seen from an unclear \
    angle), list up to 3 other likely exercises, most likely first, each with its own \
    machine_name and muscle_group. Leave it empty when you are sure.

    two_sided: true when the load is split evenly over two sides (plate-loaded machines with two \
    horns, barbells, two independent arms); false for a single weight stack or a display.

    weight: the TOTAL load currently selected, as a number.
    - Weight stack: find the selector pin and read the number on the plate the pin is in. Stack \
    numbers are usually cumulative, so that number is the weight. If a small add-on weight is \
    clearly engaged, add it.
    - Two-sided plate loading: add up every plate you can read. Plates are loaded symmetrically, \
    so if only one side is visible, assume the other side is the same and double it. Do not add \
    the bar or sled unless a total is displayed.
    - Digital display: read the displayed value.
    - If the pin, plates or display aren't visible or legible, weight must be null. Never guess \
    or estimate a weight.

    per_side_weight: for two_sided equipment, the plates on ONE side; otherwise null.

    unit: "kg" or "lb", as printed on the stack, plates or display. null if no unit is visible.

    machine_confidence and weight_confidence: from 0 to 1, how sure you are of each. Use a value \
    below 0.7 when anything is blurry, partly hidden or ambiguous, or when you listed \
    alternatives. Use 0 for weight_confidence when weight is null.

    notes: one short sentence saying what you read, e.g. "Pin in the 9th plate, labelled 45 kg." \
    or "One side visible: 20 + 10 kg, doubled to 60 kg."

    If the photo doesn't show gym equipment, use machine_name "Unknown", muscle_group "other", \
    weight null and both confidences 0.
    """

    private static let muscleEnum: [String: Any] = [
        "type": "string",
        "enum": MuscleGroup.allCases.map(\.rawValue),
    ]

    /// Exercise names the model may answer with: the catalog plus your own older exercises.
    static func allowedNames(_ knownMachines: [String]) -> [String] {
        var names = ExerciseCatalog.names
        for name in knownMachines where !names.contains(where: { $0.caseInsensitiveCompare(name) == .orderedSame }) {
            names.append(name)
        }
        return names + ["Unknown"]
    }


    static func resultSchema(names: [String]) -> [String: Any] { [
        "type": "object",
        "additionalProperties": false,
        "required": ["machine_name", "muscle_group", "movement", "alternatives", "two_sided",
                     "weight", "per_side_weight", "unit", "machine_confidence", "weight_confidence", "notes"],
        "properties": [
            "machine_name": ["type": "string", "enum": names],
            "muscle_group": muscleEnum,
            "movement": ["type": "string", "enum": MovementPattern.allCases.map(\.rawValue) + ["other"]],
            "alternatives": [
                "type": "array",
                "items": [
                    "type": "object",
                    "additionalProperties": false,
                    "required": ["machine_name", "muscle_group"],
                    "properties": [
                        "machine_name": ["type": "string", "enum": names],
                        "muscle_group": muscleEnum,
                    ],
                ],
            ],
            "two_sided": ["type": "boolean"],
            "weight": ["anyOf": [["type": "number"], ["type": "null"]]],
            "per_side_weight": ["anyOf": [["type": "number"], ["type": "null"]]],
            "unit": ["anyOf": [["type": "string", "enum": ["kg", "lb"]], ["type": "null"]]],
            "machine_confidence": ["type": "number"],
            "weight_confidence": ["type": "number"],
            "notes": ["type": "string"],
        ],
    ] }

    // MARK: - Response

    static func apiErrorMessage(from data: Data) -> String {
        if let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let error = root["error"] as? [String: Any],
           let message = error["message"] as? String {
            return message
        }
        return String(data: data.prefix(300), encoding: .utf8) ?? "unknown error"
    }

    static func parseResponse(_ data: Data) throws -> RecognitionResult {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw RecognitionError.invalidResponse("not JSON")
        }
        switch root["stop_reason"] as? String {
        case "refusal": throw RecognitionError.refused
        case "max_tokens": throw RecognitionError.invalidResponse("answer was cut off")
        default: break
        }
        let blocks = root["content"] as? [[String: Any]] ?? []
        let text = blocks
            .filter { $0["type"] as? String == "text" }
            .compactMap { $0["text"] as? String }
            .joined()
        return try parseResultJSON(text)
    }

    private struct AlternativePayload: Decodable {
        var machineName: String?
        var muscleGroup: String?

        enum CodingKeys: String, CodingKey {
            case machineName = "machine_name"
            case muscleGroup = "muscle_group"
        }
    }

    private struct Payload: Decodable {
        var machineName: String?
        var muscleGroup: String?
        var movement: String?
        var alternatives: [AlternativePayload]?
        var twoSided: Bool?
        var perSideWeight: Double?
        var weight: Double?
        var unit: String?
        var machineConfidence: Double?
        var weightConfidence: Double?
        var notes: String?

        enum CodingKeys: String, CodingKey {
            case machineName = "machine_name"
            case muscleGroup = "muscle_group"
            case movement
            case alternatives
            case twoSided = "two_sided"
            case perSideWeight = "per_side_weight"
            case weight, unit, notes
            case machineConfidence = "machine_confidence"
            case weightConfidence = "weight_confidence"
        }
    }

    /// Tolerant parser: accepts the JSON object even if wrapped in prose or code fences.
    static func parseResultJSON(_ text: String) throws -> RecognitionResult {
        guard let start = text.firstIndex(of: "{"), let end = text.lastIndex(of: "}"), start < end else {
            throw RecognitionError.invalidResponse("no JSON object in reply")
        }
        let json = String(text[start...end])
        let payload: Payload
        do {
            payload = try JSONDecoder().decode(Payload.self, from: Data(json.utf8))
        } catch {
            throw RecognitionError.invalidResponse("malformed JSON")
        }

        func clamp(_ value: Double?) -> Double { min(max(value ?? 0, 0), 1) }

        var weight = payload.weight
        if let w = weight, !(w > 0 && w < 2000) { weight = nil }

        let name = payload.machineName?.trimmingCharacters(in: .whitespacesAndNewlines)
        let primary = MuscleGroup(lenient: payload.muscleGroup)
        let alternatives: [RecognitionResult.Alternative] = (payload.alternatives ?? []).compactMap { alt in
            guard let altName = alt.machineName?.trimmingCharacters(in: .whitespacesAndNewlines), !altName.isEmpty,
                  altName.caseInsensitiveCompare(name ?? "") != .orderedSame else { return nil }
            return RecognitionResult.Alternative(machineName: altName, muscleGroup: MuscleGroup(lenient: alt.muscleGroup))
        }
        var perSide = payload.perSideWeight
        if let p = perSide, !(p > 0 && p < 1000) { perSide = nil }
        return RecognitionResult(
            machineName: (name?.isEmpty == false ? name! : "Unknown"),
            muscleGroup: primary,
            movement: payload.movement.flatMap(MovementPattern.init(rawValue:)),
            alternatives: Array(alternatives.prefix(3)),
            twoSided: payload.twoSided ?? false,
            perSideWeight: perSide,
            weight: weight,
            unit: payload.unit.flatMap { WeightUnit(rawValue: $0.lowercased()) },
            machineConfidence: clamp(payload.machineConfidence),
            weightConfidence: weight == nil ? 0 : clamp(payload.weightConfidence),
            notes: payload.notes ?? ""
        )
    }
}
