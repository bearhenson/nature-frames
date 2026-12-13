// Talks to the Unsplash API: the access key, random photos by topic, and the
// list of Unsplash topics (the categories shown in Settings).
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
        topicSlugs = ((j["topic_submissions"] as? [String: Any]) ?? [:]).compactMap { slug, v in
            ((v as? [String: Any])?["status"] as? String) == "approved" ? slug : nil
        }
    }

    var aspect: Double { height > 0 ? width / height : 1.5 }

    /// Image URL sized for the screen: wide enough to fill `target` pixels
    /// (with room for the slow zoom), never larger than needed.
    func imageURL(filling target: CGSize) -> URL? {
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

    static func withUTM(_ link: String) -> URL? {
        URL(string: link + (link.contains("?") ? "&" : "?") + utm)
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
        if let env = UserDefaults.standard.string(forKey: "EnvFile"),
           let text = try? String(contentsOfFile: env, encoding: .utf8) {
            for line in text.split(separator: "\n") {
                let l = line.trimmingCharacters(in: .whitespaces)
                if l.hasPrefix("UNSPLASH_ACCESS_KEY=") {
                    let k = l.dropFirst("UNSPLASH_ACCESS_KEY=".count)
                        .trimmingCharacters(in: CharacterSet(charactersIn: "\"' "))
                    if !k.isEmpty { return k }
                }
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

    /// 30 random landscape photos from anywhere on Unsplash.
    func randomPhotos(done: @escaping (Result<[UPhoto], UnsplashError>) -> Void) {
        let q = [URLQueryItem(name: "count", value: "30"),
                 URLQueryItem(name: "orientation", value: "landscape"),
                 URLQueryItem(name: "content_filter", value: "high")]
        get("/photos/random", q) { r in
            done(r.map { json in ((json as? [[String: Any]]) ?? []).compactMap(UPhoto.init) })
        }
    }

    /// One page (30) of a topic's popular landscape photos, plus the topic's
    /// total photo count. (The random endpoint ignores its topic filter, so
    /// categories are browsed page by page instead.)
    func topicPhotos(slug: String, page: Int,
                     done: @escaping (Result<(photos: [UPhoto], total: Int?), UnsplashError>) -> Void) {
        let q = [URLQueryItem(name: "per_page", value: "30"),
                 URLQueryItem(name: "page", value: String(page)),
                 URLQueryItem(name: "orientation", value: "landscape"),
                 URLQueryItem(name: "order_by", value: "popular")]
        let path = "/topics/" + (slug.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? slug) + "/photos"
        getWithHeaders(path, q) { r in
            done(r.map { res in
                let photos = ((res.json as? [[String: Any]]) ?? []).compactMap(UPhoto.init).map { p -> UPhoto in
                    var p = p
                    p.sourceTopic = slug
                    return p
                }
                return (photos, res.total)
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
           let t = try? JSONDecoder().decode([Topic].self, from: data) { topics = t }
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
    ]

    /// Featured photo topics (illustration topics left out) plus the extras.
    private static func merge(_ featured: [Topic]) -> [Topic] {
        var out: [Topic] = []
        for t in featured + extras where !t.slug.contains("illustration") && !out.contains(where: { $0.slug == t.slug }) {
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

    /// The topic's name, or one made from its slug ("street-photography" -> "Street Photography").
    func title(for slug: String) -> String? {
        topics.first { $0.slug == slug }?.title ?? slug.replacingOccurrences(of: "-", with: " ").capitalized
    }
}
