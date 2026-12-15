// Talks to the Unsplash API: the access key, random photos (optionally for a
// category), and the list of Unsplash topics (the categories shown in Settings).
//
// Photos are hotlinked from images.unsplash.com, as the API guidelines ask;
// image loads don't count against the hourly API limit. One API request
// fetches 30 photos, so even short durations stay well under 50 requests/hour.

import Foundation

struct UPhoto {
    let id: String
    let title: String
    let width: Double
    let height: Double
    let rawURL: String
    let pageURL: String
    let photographer: String
    let username: String
    let profileURL: String
    let topicSlugs: [String]
    /// The category this photo was fetched from, when known.
    var sourceTopic: String?
    /// True when the slideshow picked this photo from Favorites.
    var fromFavorites = false
    /// Where the photo was taken, when the photographer added it.
    let location: Location?
    /// The photo as Unsplash sent it, kept for the offline cache.
    let json: [String: Any]

    struct Location {
        let name: String
        let latitude: Double?
        let longitude: Double?
        /// The country, when given ("Iceland"); helps find the local time.
        let country: String?
        /// True for a best guess (see LocationGuesser), not the photographer's own.
        let guessed: Bool

        /// A best guess; its map link searches for the place name.
        init(guessed place: String) {
            name = place; latitude = nil; longitude = nil; country = nil; guessed = true
        }

        /// Google Maps at the photo's coordinates, or a search for the place name.
        var mapsURL: URL? {
            var c = URLComponents(string: "https://www.google.com/maps/search/")!
            let query: String
            if let latitude, let longitude {
                query = String(format: "%.6f,%.6f", latitude, longitude)
            } else {
                query = name
            }
            c.queryItems = [URLQueryItem(name: "api", value: "1"), URLQueryItem(name: "query", value: query)]
            return c.url
        }

        init?(_ j: [String: Any]?) {
            guard let j else { return nil }
            let full = ((j["name"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let city = (j["city"] as? String)?.trimmingCharacters(in: .whitespaces) ?? ""
            let country = (j["country"] as? String)?.trimmingCharacters(in: .whitespaces) ?? ""
            let short = [city, country].filter { !$0.isEmpty }.joined(separator: ", ")
            // Some names are full street addresses; prefer "City, Country" then.
            let picked = (full.count > 48 && !short.isEmpty) || full.isEmpty ? short : full
            guard !picked.isEmpty else { return nil }
            name = picked
            guessed = false
            let lastPart = picked.split(separator: ",").last.map { $0.trimmingCharacters(in: .whitespaces) }
            self.country = country.isEmpty ? lastPart : country
            let pos = j["position"] as? [String: Any]
            let lat = pos?["latitude"] as? Double, lng = pos?["longitude"] as? Double
            // Unsplash sends 0,0 when there are no coordinates.
            if let lat, let lng, !(lat == 0 && lng == 0) {
                latitude = lat; longitude = lng
            } else {
                latitude = nil; longitude = nil
            }
        }
    }

    init?(_ j: [String: Any]) {
        guard let id = j["id"] as? String,
              let urls = j["urls"] as? [String: Any], let raw = urls["raw"] as? String,
              let links = j["links"] as? [String: Any], let page = links["html"] as? String,
              let user = j["user"] as? [String: Any],
              let name = user["name"] as? String, let username = user["username"] as? String,
              let ulinks = user["links"] as? [String: Any], let profile = ulinks["html"] as? String
        else { return nil }
        // Skip Unsplash+ (paid) photos; only freely licensed ones are shown.
        if (j["premium"] as? Bool) == true || (j["plus"] as? Bool) == true { return nil }
        self.id = id
        json = j
        let text = (j["alt_description"] as? String) ?? (j["description"] as? String) ?? ""
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        title = trimmed.isEmpty ? "Untitled" : trimmed.prefix(1).uppercased() + String(trimmed.dropFirst())
        width = (j["width"] as? Double) ?? Double(j["width"] as? Int ?? 3)
        height = (j["height"] as? Double) ?? Double(j["height"] as? Int ?? 2)
        rawURL = raw
        pageURL = page
        photographer = name
        self.username = username
        profileURL = profile
        location = Location(j["location"] as? [String: Any])
        topicSlugs = ((j["topic_submissions"] as? [String: Any]) ?? [:]).compactMap { slug, v in
            ((v as? [String: Any])?["status"] as? String) == "approved" ? slug : nil
        }
    }

    var aspect: Double { height > 0 ? width / height : 1.5 }

    /// Image URL sized for the screen: wide enough to fill `target` pixels
    /// (with room for the slow zoom), never larger than needed.
    func imageURL(filling target: CGSize) -> URL? {
        if isNASA { return URL(string: rawURL) }  // NASA's servers don't resize
        let needW = max(target.width, target.height * aspect) * 1.12
        let w = Int(min(max(needW, 1200), 4200).rounded())
        return URL(string: rawURL + (rawURL.contains("?") ? "&" : "?") + "w=\(w)&q=82&fm=jpg&fit=max")
    }
}

struct Topic: Codable {
    let id: String
    let slug: String
    let title: String
}

enum UnsplashError: Error {
    case noKey
    case badKey
    case rateLimited
    case network(String)
    case http(Int)
}

final class Unsplash {
    static let shared = Unsplash()
    private let api = "https://api.unsplash.com"
    private(set) var remaining: Int?
    private let session: URLSession = {
        let c = URLSessionConfiguration.default
        c.timeoutIntervalForRequest = 30
        c.urlCache = URLCache(memoryCapacity: 8 << 20, diskCapacity: 0)
        return URLSession(configuration: c)
    }()

    static let utm = "utm_source=nature_frames&utm_medium=referral"

    /// The link with Unsplash's referral tags; links elsewhere (NASA's)
    /// are left as they are.
    static func withUTM(_ link: String) -> URL? {
        guard let host = URL(string: link)?.host, host == "unsplash.com" || host.hasSuffix(".unsplash.com")
        else { return URL(string: link) }
        return URL(string: link + (link.contains("?") ? "&" : "?") + utm)
    }

    // MARK: Access key

    /// ~/Library/Application Support/Nature Frames/access_key
    static var keyFile: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("Nature Frames/access_key")
    }

    /// The key typed in Settings, or else UNSPLASH_ACCESS_KEY from the .env
    /// file install.sh pointed us at.
    var key: String? {
        if let s = try? String(contentsOf: Self.keyFile, encoding: .utf8) {
            let k = s.trimmingCharacters(in: .whitespacesAndNewlines)
            if !k.isEmpty { return k }
        }
        return Self.envValue("UNSPLASH_ACCESS_KEY")
    }

    /// A value such as UNSPLASH_ACCESS_KEY from the .env file install.sh
    /// pointed us at.
    static func envValue(_ name: String) -> String? {
        guard let env = UserDefaults.standard.string(forKey: "EnvFile"),
              let text = try? String(contentsOfFile: env, encoding: .utf8) else { return nil }
        for line in text.split(separator: "\n") {
            let l = line.trimmingCharacters(in: .whitespaces)
            if l.hasPrefix(name + "=") {
                let k = l.dropFirst(name.count + 1)
                    .trimmingCharacters(in: CharacterSet(charactersIn: "\"' \r"))
                if !k.isEmpty { return k }
            }
        }
        return nil
    }

    var keySource: String {
        if let s = try? String(contentsOf: Self.keyFile, encoding: .utf8),
           !s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "Saved in Settings" }
        return key == nil ? "Not set" : "From the project's .env file"
    }

    static func saveKey(_ k: String) {
        let url = keyFile
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                                 withIntermediateDirectories: true)
        let trimmed = k.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            try? FileManager.default.removeItem(at: url)
        } else {
            FileManager.default.createFile(atPath: url.path, contents: Data(trimmed.utf8),
                                           attributes: [.posixPermissions: 0o600])
        }
    }

    // MARK: Requests

    private func get(_ path: String, _ query: [URLQueryItem],
                     done: @escaping (Result<Any, UnsplashError>) -> Void) {
        getWithHeaders(path, query) { done($0.map { $0.json }) }
    }

    private func getWithHeaders(_ path: String, _ query: [URLQueryItem],
                                done: @escaping (Result<(json: Any, total: Int?), UnsplashError>) -> Void) {
        guard let key else { return DispatchQueue.main.async { done(.failure(.noKey)) } }
        var comps = URLComponents(string: api + path)!
        comps.queryItems = query
        var req = URLRequest(url: comps.url!)
        req.setValue("Client-ID \(key)", forHTTPHeaderField: "Authorization")
        req.setValue("v1", forHTTPHeaderField: "Accept-Version")
        session.dataTask(with: req) { data, resp, err in
            let result: Result<(json: Any, total: Int?), UnsplashError>
            if let err {
                result = .failure(.network(err.localizedDescription))
            } else if let http = resp as? HTTPURLResponse {
                if let r = http.value(forHTTPHeaderField: "X-Ratelimit-Remaining"), let n = Int(r) {
                    DispatchQueue.main.async { self.remaining = n }
                }
                let body = String(data: data ?? Data(), encoding: .utf8) ?? ""
                switch http.statusCode {
                case 200:
                    if let data, let json = try? JSONSerialization.jsonObject(with: data) {
                        let total = http.value(forHTTPHeaderField: "X-Total").flatMap { Int($0) }
                        result = .success((json, total))
                    } else {
                        result = .failure(.network("Unreadable response"))
                    }
                case 401: result = .failure(.badKey)
                case 403, 429:
                    result = .failure(body.lowercased().contains("rate limit") ? .rateLimited : .http(http.statusCode))
                default: result = .failure(.http(http.statusCode))
                }
            } else {
                result = .failure(.network("No response"))
            }
            DispatchQueue.main.async { done(result) }
        }.resume()
    }

    /// 30 random landscape photos, from a category when `topic` is given.
    ///
    /// The random endpoint ignores its `topics` filter, so a category is asked
    /// for by name (`query`). Unlike topic photo lists, random photos come with
    /// their location, which the credit shows. Still one request per 30 photos.
    func randomPhotos(topic slug: String? = nil, done: @escaping (Result<[UPhoto], UnsplashError>) -> Void) {
        var q = [URLQueryItem(name: "count", value: "30"),
                 URLQueryItem(name: "orientation", value: "landscape"),
                 URLQueryItem(name: "content_filter", value: "high")]
        if let slug {
            if let user = TopicStore.accounts[slug] {
                q.append(URLQueryItem(name: "username", value: user))   // NASA's own Unsplash photos
            } else {
                q.append(URLQueryItem(name: "query", value: TopicStore.shared.searchTerm(for: slug)))
            }
        }
        get("/photos/random", q) { r in
            done(r.map { json in
                ((json as? [[String: Any]]) ?? []).compactMap(UPhoto.init).map { p -> UPhoto in
                    var p = p
                    p.sourceTopic = slug
                    return p
                }
            })
        }
    }

    func topics(done: @escaping (Result<[Topic], UnsplashError>) -> Void) {
        get("/topics", [URLQueryItem(name: "per_page", value: "30"),
                        URLQueryItem(name: "order_by", value: "featured")]) { r in
            done(r.map { json in
                ((json as? [[String: Any]]) ?? []).compactMap { t in
                    guard let id = t["id"] as? String, let slug = t["slug"] as? String,
                          let title = t["title"] as? String else { return nil }
                    return Topic(id: id, slug: slug, title: title)
                }
            })
        }
    }

    /// Clues for a location guess (see LocationGuesser): the photo in full
    /// (with its tags and collections) and the photos Unsplash calls related.
    /// Two requests, made only when the viewer asks for a guess, and skipped
    /// when fewer than 10 requests are left this hour so the slideshow keeps
    /// enough for its photos. Either part is nil/empty if it couldn't be had.
    func locationClues(for id: String,
                       done: @escaping (_ photo: [String: Any]?, _ related: [[String: Any]]) -> Void) {
        if let remaining, remaining < 10 { return DispatchQueue.main.async { done(nil, []) } }
        guard let safe = id.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(["-", "_"])) else {
            return DispatchQueue.main.async { done(nil, []) }
        }
        get("/photos/\(safe)", []) { [weak self] r in
            let photo = (try? r.get()) as? [String: Any]
            guard let self else { return done(photo, []) }
            self.get("/photos/\(safe)/related", []) { r in
                let json = try? r.get()
                let related = ((json as? [String: Any])?["results"] as? [[String: Any]])
                    ?? (json as? [[String: Any]]) ?? []
                done(photo, related)
            }
        }
    }

    /// Tells Unsplash a photo was downloaded (saved), as the API guidelines
    /// require; this credits the photographer. One API request.
    func trackDownload(_ photo: UPhoto) {
        guard let key, let links = photo.json["links"] as? [String: Any],
              let loc = links["download_location"] as? String, let url = URL(string: loc) else { return }
        var req = URLRequest(url: url)
        req.setValue("Client-ID \(key)", forHTTPHeaderField: "Authorization")
        req.setValue("v1", forHTTPHeaderField: "Accept-Version")
        session.dataTask(with: req) { _, _, _ in }.resume()
    }

    func downloadImage(_ url: URL, done: @escaping (Data?) -> Void) {
        session.dataTask(with: url) { data, resp, _ in
            let ok = (resp as? HTTPURLResponse)?.statusCode == 200
            done(ok ? data : nil)
        }.resume()
    }
}

/// Unsplash topics, cached for a week so Settings opens instantly.
final class TopicStore {
    static let shared = TopicStore()
    private(set) var topics: [Topic] = []

    init() {
        if let data = UserDefaults.standard.data(forKey: "TopicsCache2"),
           let t = try? JSONDecoder().decode([Topic].self, from: data) { topics = Self.merge(t) }
        if topics.isEmpty { topics = Self.merge([]) }  // usable before the first fetch
    }

    var isStale: Bool {
        let when = UserDefaults.standard.double(forKey: "TopicsCacheDate2")
        return Date().timeIntervalSince1970 - when > 7 * 86400
    }

    /// Photo topics that exist on Unsplash but aren't in its featured list.
    static let extras: [Topic] = [
        Topic(id: "Jpg6Kidl-Hk", slug: "animals", title: "Animals"),
        Topic(id: "S4MKLAsBB74", slug: "fashion-beauty", title: "Fashion & Beauty"),
        Topic(id: "xjPR4hlkBGA", slug: "food-drink", title: "Food & Drink"),
        Topic(id: "Bn-DjrcBrwo", slug: "sports", title: "Sports"),
        Topic(id: "_8zFHuhRhyo", slug: "spirituality", title: "Spirituality"),
        Topic(id: "aeu6rL-j6ew", slug: "business-work", title: "Business & Work"),
        Topic(id: "R_Fyn-Gwtlw", slug: "interiors", title: "Interiors"),
        Topic(id: "BJJMtteDJA4", slug: "current-events", title: "Current Events"),
        // NASA's own imagery, from NASA's APIs rather than Unsplash (see NASA);
        // it can't be removed from the list.
        Topic(id: "account-nasa", slug: NASA.slug, title: "NASA (NASA sites)"),
        // NASA's account on Unsplash.
        Topic(id: "account-nasa-unsplash", slug: "nasa-unsplash", title: "NASA (Unsplash)"),
    ]

    /// Categories that are an Unsplash account's own photos rather than a
    /// topic: category slug -> Unsplash username.
    static let accounts: [String: String] = ["nasa-unsplash": "nasa"]

    /// Where "More … photos" links go: the topic page, or NASA's library.
    func pageURL(for slug: String) -> String {
        if let words = Self.searchWords(slug) {
            let q = words.split(separator: " ").joined(separator: "-")
            return "https://unsplash.com/s/photos/\(q.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? q)"
        }
        if slug == NASA.slug { return NASA.moreURL }
        if let user = Self.accounts[slug] { return "https://unsplash.com/@\(user)" }
        return "https://unsplash.com/t/\(slug)"
    }

    /// "More nature photos", "More NASA images"
    func moreTitle(for slug: String) -> String {
        if slug == NASA.slug { return "More NASA images" }
        if Self.accounts[slug] != nil { return "More NASA photos" }
        let t = title(for: slug) ?? slug
        return "More \(t.lowercased()) photos"
    }

    /// Featured photo topics (illustration topics left out) plus the extras.
    private static func merge(_ featured: [Topic]) -> [Topic] {
        var out: [Topic] = []
        // The extras' own names win over older saved copies of them.
        let mine = Set(extras.map(\.slug))
        for t in featured.filter({ !mine.contains($0.slug) }) + extras where !t.slug.contains("illustration") && !out.contains(where: { $0.slug == t.slug }) {
            out.append(t)
        }
        return out
    }

    func refresh(done: @escaping ([Topic]) -> Void) {
        guard isStale else { return done(topics) }
        Unsplash.shared.topics { r in
            if case .success(let featured) = r, !featured.isEmpty {
                let t = Self.merge(featured)
                self.topics = t
                UserDefaults.standard.set(try? JSONEncoder().encode(t), forKey: "TopicsCache2")
                UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: "TopicsCacheDate2")
            }
            done(self.topics)
        }
    }

    /// The words of a category the viewer added ("search:foxes" -> "foxes").
    static func searchWords(_ slug: String) -> String? {
        slug.hasPrefix(Settings.searchPrefix) ? String(slug.dropFirst(Settings.searchPrefix.count)) : nil
    }

    /// A search shown like the built-in categories: "misty forests" -> "Misty Forests".
    /// Only first letters change; searches are saved (and searched) in lowercase.
    static func titleCase(_ words: String) -> String {
        words.split(separator: " ").map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
    }

    /// Words to search for a category ("Fashion & Beauty" -> "fashion beauty").
    func searchTerm(for slug: String) -> String {
        if let words = Self.searchWords(slug) { return words }
        let title = title(for: slug) ?? slug
        return title.lowercased().replacingOccurrences(of: "&", with: " ")
            .split(separator: " ").joined(separator: " ")
    }

    /// The topic's name, or one made from its slug ("street-photography" -> "Street Photography").
    func title(for slug: String) -> String? {
        if let words = Self.searchWords(slug) { return Self.titleCase(words) }
        return topics.first { $0.slug == slug }?.title ?? slug.replacingOccurrences(of: "-", with: " ").capitalized
    }
}
