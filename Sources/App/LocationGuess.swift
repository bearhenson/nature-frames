// A best guess at where a photo was taken, for photos whose photographer
// gave no location. Only when the viewer asks (the "Guess where this was
// taken" link in the credit): nothing is ever sent automatically, so the
// viewer controls what the Anthropic API costs. Claude (Haiku, the small fast
// model) looks at the photo and its title, and answers only when it's
// reasonably sure; a close-up of a flower or a starry sky gets no guess.
//
// Answers (including "no guess") are kept in
// ~/Library/Caches/Nature Frames/guesses.json, so a photo is never paid for
// twice. Needs ANTHROPIC_API_KEY in the project's .env; without it, the link
// doesn't appear.

import Foundation

final class LocationGuesser {
    static let shared = LocationGuesser()

    struct Guess: Codable {
        let place: String
    }

    /// Posted on the main thread with the photo id as `object` when a
    /// photo's guess starts, arrives or fails, so the credit can update.
    static let guessed = Notification.Name("NatureFramesLocationGuessed")

    /// What the credit shows for a photo with no location.
    enum State {
        case unavailable          // no Anthropic key: show nothing
        case canAsk               // offer "Guess where this was taken"
        case asking
        case guessed(UPhoto.Location)
        case noGuess              // asked; Claude couldn't tell
        case failed(String)       // asked; it didn't work (can try again)
    }

    private var failures: [String: String] = [:]   // photo id -> why the last try failed

    private let model = "claude-haiku-5-5"
    private var answers: [String: Guess?] = [:]      // photo id -> guess, or nil for "no guess"
    private var asking: Set<String> = []
    private var disabled = false                     // set after the key is refused
    private let session: URLSession = {
        let c = URLSessionConfiguration.default
        c.timeoutIntervalForRequest = 40
        return URLSession(configuration: c)
    }()

    private static var file: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Nature Frames/guesses.json")
    }

    private init() {
        if let data = try? Data(contentsOf: Self.file),
           let saved = try? JSONDecoder().decode([String: Guess?].self, from: data) {
            answers = saved
        }
    }

    var key: String? { Unsplash.envValue("ANTHROPIC_API_KEY") }

    /// The saved guess for a photo, if there is one.
    func guess(for photo: UPhoto) -> UPhoto.Location? {
        guard photo.location == nil, let g = answers[photo.id] ?? nil else { return nil }
        return UPhoto.Location(guessed: g.place)
    }

    /// The state for a photo with no location (nil if it has one).
    func state(for photo: UPhoto) -> State? {
        guard photo.location == nil else { return nil }
        if let answer = answers[photo.id] {
            return answer.map { .guessed(UPhoto.Location(guessed: $0.place)) } ?? .noGuess
        }
        if asking.contains(photo.id) { return .asking }
        if let why = failures[photo.id] { return .failed(why) }
        if disabled { return .failed("the Anthropic key wasn't accepted") }
        return key == nil ? .unavailable : .canAsk
    }

    /// Asks Claude about a photo with no location, unless it was asked before.
    /// Only call this when the viewer asked. Call on the main thread.
    func request(_ photo: UPhoto) {
        guard photo.location == nil, answers[photo.id] == nil, !asking.contains(photo.id),
              !disabled, let key, let body = requestBody(photo) else { return }
        asking.insert(photo.id)
        failures[photo.id] = nil
        NotificationCenter.default.post(name: Self.guessed, object: photo.id)

        var req = URLRequest(url: URL(string: "https://api.anthropic.com/v1/messages")!)
        req.httpMethod = "POST"
        req.setValue(key, forHTTPHeaderField: "x-api-key")
        req.setValue("2026-10-21", forHTTPHeaderField: "anthropic-version")
        req.setValue("application/json", forHTTPHeaderField: "content-type")
        req.httpBody = body

        session.dataTask(with: req) { [weak self] data, resp, _ in
            let status = (resp as? HTTPURLResponse)?.statusCode ?? 0
            let result = (status == 200) ? Self.parse(data) : nil
            DispatchQueue.main.async {
                guard let self else { return }
                self.asking.remove(photo.id)
                switch status {
                case 200:
                    // Keep the answer, even "no guess", so the photo isn't asked about again.
                    self.answers[photo.id] = .some(result)
                    self.save()
                case 401, 403:
                    self.disabled = true   // bad key: stop asking until the next launch
                case 0:
                    self.failures[photo.id] = "couldn't reach Claude"
                default:
                    self.failures[photo.id] = "Claude was busy"
                }
                NotificationCenter.default.post(name: Self.guessed, object: photo.id)
            }
        }.resume()
    }

    private func requestBody(_ photo: UPhoto) -> Data? {
        let raw = (photo.json["urls"] as? [String: Any])?["raw"] as? String
        guard let raw else { return nil }
        let image = raw + (raw.contains("?") ? "&" : "?") + "w=1024&q=75&fm=jpg&fit=max"
        let described = [photo.json["description"] as? String, photo.json["alt_description"] as? String]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        var prompt = """
            Where was this photo taken? The photographer didn't give a location.
            Name the most specific place you can recognise with reasonable confidence, \
            such as a landmark, national park, mountain, lake, city or region, followed by its country \
            (for example "Moraine Lake, Banff National Park, Canada" or "Lofoten, Norway").
            If you can't tell with reasonable confidence, for example a close-up, a plain sky, \
            an animal, an interior, or scenery that could be in many places, set confident to false. \
            Don't guess a place just because it's plausible.
            """
        if !described.isEmpty {
            prompt += "\nThe photo's title and description on Unsplash (may help): " + described.joined(separator: " / ")
        }
        let schema: [String: Any] = [
            "type": "object",
            "properties": [
                "confident": ["type": "boolean"],
                "place": ["type": "string"],
            ],
            "required": ["confident", "place"],
            "additionalProperties": false,
        ]
        let body: [String: Any] = [
            "model": model,
            "max_tokens": 4000,
            "output_config": [
                "effort": "low",
                "format": ["type": "json_schema", "schema": schema],
            ],
            "messages": [[
                "role": "user",
                "content": [
                    ["type": "image", "source": ["type": "url", "url": image]],
                    ["type": "text", "text": prompt],
                ],
            ]],
        ]
        return try? JSONSerialization.data(withJSONObject: body)
    }

    /// The guess in a Messages API response, or nil for "no confident guess".
    static func parse(_ data: Data?) -> Guess? {
        guard let data,
              let j = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              (j["stop_reason"] as? String) == "end_turn",
              let content = j["content"] as? [[String: Any]],
              let text = content.first(where: { $0["type"] as? String == "text" })?["text"] as? String,
              let answer = try? JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any],
              answer["confident"] as? Bool == true,
              let place = (answer["place"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !place.isEmpty, place.count <= 80
        else { return nil }
        return Guess(place: place)
    }

    private func save() {
        // Keep the file small: the most recent 2,000 answers is plenty.
        if answers.count > 2000 { answers = Dictionary(uniqueKeysWithValues: Array(answers).suffix(1500)) }
        let url = Self.file
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(answers) { try? data.write(to: url, options: .atomic) }
    }
}
