// NASA's own imagery, for the "NASA" category: the Astronomy Picture of the
// Day (APOD), the latest full-Earth images from the EPIC camera on DSCOVR,
// and the NASA Image and Video Library (Hubble, Webb, Mars and more).
//
// One batch is three requests, made together when the NASA pool runs low:
//   - APOD, 20 random days (api.nasa.gov, the only one that uses the key;
//     NASA_API_KEY from .env, or the shared DEMO_KEY without one),
//   - one NASA Image Library search (images-api.nasa.gov, no key),
//   - the latest EPIC day (epic.gsfc.nasa.gov, no key).
// That's about 30 images for one keyed request, far under NASA's hourly
// limit, and none of it touches Unsplash's 50 requests an hour.
//
// Each image becomes a UPhoto with Unsplash-shaped details (marked
// "source": "nasa"), so the cache, Favorites, Save and "Not for me" work
// unchanged. The key is never stored in those details: only APOD's request
// URL carries it, and image links point at NASA's public servers.

import AppKit
import ImageIO
import UniformTypeIdentifiers

final class NASA {
    static let shared = NASA()
    /// The category's slug (it was the NASA Unsplash account before).
    static let slug = "nasa"
    /// Where "More NASA images" goes.
    static let moreURL = "https://images.nasa.gov/"

    private let session: URLSession = {
        let c = URLSessionConfiguration.default
        c.timeoutIntervalForRequest = 30
        c.urlCache = nil
        return URLSession(configuration: c)
    }()

    private var key: String { Unsplash.envValue("NASA_API_KEY") ?? "DEMO_KEY" }

    /// Searches for the NASA Image Library; one is picked for each batch.
    static let searches = [
        "hubble", "james webb space telescope", "nebula", "galaxy", "star cluster",
        "mars perseverance", "mars curiosity", "jupiter juno", "saturn cassini",
        "earth observatory", "aurora iss", "apollo earthrise", "solar dynamics observatory",
    ]

    // MARK: Batch

    /// About 30 NASA images, mixed. Fails only when every source failed.
    func photos(done: @escaping (Result<[UPhoto], UnsplashError>) -> Void) {
        let group = DispatchGroup()
        var all: [UPhoto] = []
        var lastError: UnsplashError?
        let collect: (Result<[UPhoto], UnsplashError>) -> Void = { r in
            switch r {
            case .success(let p): all += p
            case .failure(let e): lastError = e
            }
            group.leave()
        }
        group.enter(); apod(collect)
        group.enter(); library(collect)
        group.enter(); epic(collect)
        group.notify(queue: .main) {
            let tagged = all.shuffled().map { p -> UPhoto in var p = p; p.sourceTopic = Self.slug; return p }
            if tagged.isEmpty, let lastError { return done(.failure(lastError)) }
            done(.success(tagged))
        }
    }

    private func getJSON(_ url: URL, done: @escaping (Result<Any, UnsplashError>) -> Void) {
        session.dataTask(with: url) { data, resp, err in
            let r: Result<Any, UnsplashError>
            if let err {
                r = .failure(.network(err.localizedDescription))
            } else if let http = resp as? HTTPURLResponse, http.statusCode != 200 {
                r = .failure(http.statusCode == 429 ? .rateLimited
                             : http.statusCode == 403 ? .badKey : .http(http.statusCode))
            } else if let data, let json = try? JSONSerialization.jsonObject(with: data) {
                r = .success(json)
            } else {
                r = .failure(.network("Unreadable response"))
            }
            DispatchQueue.main.async { done(r) }
        }.resume()
    }

    /// Unsplash-shaped details for a NASA image.
    private static func details(id: String, kind: String, title: String, description: String?,
                                image: String, fallback: String?, full: String?, page: String,
                                credit: String, creditKey: String, creditURL: String,
                                source: String, about: String? = nil, wiki: String,
                                fit: Bool = false) -> [String: Any] {
        var urls: [String: Any] = ["raw": image, "full": full ?? image]
        if let fallback { urls["fallback"] = fallback }
        var j: [String: Any] = [
            "id": id, "source": "nasa", "nasa_kind": kind,
            "alt_description": title,
            "urls": urls,
            "links": ["html": page],
            "user": ["name": credit, "username": "nasa-" + creditKey, "links": ["html": creditURL]],
            "nasa_source": source,
        ]
        if let description, !description.isEmpty { j["description"] = description }
        if let summary = about ?? summary(description) { j["nasa_about"] = summary }
        j["nasa_wiki"] = wiki
        if fit { j["nasa_fit"] = true }
        return j
    }

    /// A sentence or two from NASA's description, to say what the picture
    /// shows: tags and credit lines dropped, at most about 280 characters.
    static func summary(_ text: String?) -> String? {
        guard var t = text else { return nil }
        t = t.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
        for (entity, char) in [("&quot;", "\""), ("&#39;", "'"), ("&apos;", "'"), ("&lt;", "<"),
                               ("&gt;", ">"), ("&nbsp;", " "), ("&amp;", "&")] {
            t = t.replacingOccurrences(of: entity, with: char)
        }
        t = t
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
        let ends = try! NSRegularExpression(pattern: "(?<=[.!?])\\s+(?=[A-Z\"“(])")
        var sentences: [String] = []
        var start = t.startIndex
        for m in ends.matches(in: t, range: NSRange(t.startIndex..., in: t)) {
            let r = Range(m.range, in: t)!
            sentences.append(String(t[start..<r.lowerBound])); start = r.upperBound
        }
        sentences.append(String(t[start...]))
        var out = ""
        for s in sentences {
            let low = s.lowercased()
            if low.hasPrefix("credit") || low.hasPrefix("image credit") || low.hasPrefix("photo credit")
                || low.hasPrefix("image:") || low.hasPrefix("folder lists") || low.contains("http") || s.count < 12 { continue }
            if !out.isEmpty && out.count + s.count > 280 { break }
            out += (out.isEmpty ? "" : " ") + s
            if out.count >= 120 { break }
        }
        if out.count > 300 { out = String(out.prefix(280)).replacingOccurrences(of: "\\s+\\S*$", with: "", options: .regularExpression) + "…" }
        return out.isEmpty ? nil : out
    }

    /// Library pictures of press events, and maps or charts, rather than of space.
    private static func isEvent(_ description: String?, title: String) -> Bool {
        let chart = "\\b(map|chart|graph|diagram|plot)\\b"
        if title.range(of: chart, options: [.regularExpression, .caseInsensitive]) != nil { return true }
        guard let d = description?.lowercased() else { return false }
        return ["press conference", "news conference", "briefing", "ceremony", "panel discussion"]
            .contains { d.contains($0) } || d.range(of: "\\bthis (map|chart|graph|diagram|plot)\\b", options: .regularExpression) != nil
    }

    /// Generic library keywords: instruments and agencies, not what's in the picture.
    private static let genericKeywords: Set<String> = [
        "nasa", "jpl", "esa", "stsci", "gsfc", "goddard", "hubble", "hubble space telescope",
        "webb", "jwst", "james webb space telescope", "space", "astronomy", "image", "photo",
        "nasa goddard", "nasa marshall", "science", "planetary science",
    ]

    /// What to look up on Wikipedia for a library image: a keyword the title
    /// names ("Saturn" for "Saturnian Hexagon Collage"), else the first
    /// specific keyword, else the title.
    private static func wikiTerm(title: String, keywords: [String]) -> String {
        let specific = keywords.map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && $0.count < 60 && !genericKeywords.contains($0.lowercased()) }
        let lower = title.lowercased()
        return specific.first { lower.contains($0.lowercased()) } ?? specific.first ?? title
    }

    private static func slugged(_ s: String) -> String {
        s.lowercased().split { !$0.isLetter && !$0.isNumber }.joined(separator: "-")
    }

    private static func https(_ s: String) -> String {
        s.hasPrefix("http://") ? "https://" + s.dropFirst(7) : s
    }

    // MARK: Astronomy Picture of the Day

    private func apod(_ done: @escaping (Result<[UPhoto], UnsplashError>) -> Void) {
        var c = URLComponents(string: "https://api.nasa.gov/planetary/apod")!
        c.queryItems = [URLQueryItem(name: "api_key", value: key), URLQueryItem(name: "count", value: "20")]
        getJSON(c.url!) { r in
            done(r.map { json in
                ((json as? [[String: Any]]) ?? []).compactMap { a -> UPhoto? in
                    // Skip videos and anything else that isn't a picture.
                    guard (a["media_type"] as? String) == "image", let date = a["date"] as? String,
                          let url = a["url"] as? String else { return nil }
                    let hd = (a["hdurl"] as? String).map(Self.https)
                    let small = Self.https(url)
                    let title = ((a["title"] as? String) ?? "Astronomy Picture of the Day")
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    // A named copyright belongs to that person; otherwise it's NASA's.
                    let owner = (a["copyright"] as? String)?
                        .split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }
                        .filter { !$0.isEmpty }.joined(separator: " ")
                    let who = (owner?.isEmpty ?? true) ? "NASA" : owner!
                    let d = date.replacingOccurrences(of: "-", with: "")
                    let page = "https://apod.nasa.gov/apod/ap\(d.dropFirst(2)).html"
                    return UPhoto(Self.details(
                        id: "nasa-apod-\(date)", kind: "apod", title: title,
                        description: a["explanation"] as? String,
                        image: hd ?? small, fallback: hd == nil ? nil : small, full: hd,
                        page: page, credit: who, creditKey: "apod-" + Self.slugged(who),
                        creditURL: "https://apod.nasa.gov/apod/archivepix.html",
                        source: "NASA Astronomy Picture of the Day",
                        // "M31: The Andromeda Galaxy" -> "M31"; others whole.
                        wiki: title.split(separator: ":").first.map(String.init)
                            .flatMap { $0.count <= 20 && title.contains(":") ? $0 : nil } ?? title))
                }
            })
        }
    }

    // MARK: NASA Image and Video Library

    /// How many results each search has had, so a random page stays in range.
    private var searchSizes: [String: Int] = [:]

    private func library(_ done: @escaping (Result<[UPhoto], UnsplashError>) -> Void) {
        let q = Self.searches.randomElement()!
        // A random page of 50 among the first few the search has (the first
        // until its size is known): the best matches come first, and deep
        // pages drift into event photos.
        let pages = max(1, min((searchSizes[q] ?? 50) / 50, 5))
        var c = URLComponents(string: "https://images-api.nasa.gov/search")!
        c.queryItems = [URLQueryItem(name: "q", value: q),
                        URLQueryItem(name: "media_type", value: "image"),
                        URLQueryItem(name: "page_size", value: "50"),
                        URLQueryItem(name: "page", value: String(Int.random(in: 1...pages)))]
        getJSON(c.url!) { [weak self] r in
            done(r.map { json in
                let collection = (json as? [String: Any])?["collection"] as? [String: Any]
                if let hits = (collection?["metadata"] as? [String: Any])?["total_hits"] as? Int {
                    self?.searchSizes[q] = hits
                }
                let items = collection?["items"] as? [[String: Any]] ?? []
                return items.shuffled().compactMap { item -> UPhoto? in
                    guard let d = (item["data"] as? [[String: Any]])?.first,
                          let id = d["nasa_id"] as? String, let title = d["title"] as? String,
                          let href = (item["links"] as? [[String: Any]])?.first?["href"] as? String,
                          href.hasSuffix(".jpg"), let tilde = href.lastIndex(of: "~"),
                          // Headquarters' photos are mostly events and people, and
                          // untitled ones (the title is just the ID) are snapshots.
                          (d["center"] as? String) != "HQ",
                          title.trimmingCharacters(in: .whitespaces) != id,
                          !Self.isEvent(d["description"] as? String, title: title) else { return nil }
                    // Asset files are named <id>~orig.jpg, ~large.jpg, ~medium.jpg…
                    // Not every image has a "large" one, so the original comes
                    // first and "large" is the fallback.
                    let base = String(href[..<tilde])
                    var who = [d["photographer"], d["secondary_creator"]].compactMap { $0 as? String }
                        .map { $0.trimmingCharacters(in: .whitespaces) }.first { !$0.isEmpty }
                        ?? (d["center"] as? String).map { "NASA \($0)" } ?? "NASA"
                    // NASA asks for "NASA/Name" when a person took it.
                    if !who.uppercased().contains("NASA") { who = "NASA/" + who }
                    let safe = id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? id
                    return UPhoto(Self.details(
                        id: "nasa-lib-\(id)", kind: "library", title: title,
                        description: d["description"] as? String,
                        image: base + "~orig.jpg", fallback: base + "~large.jpg", full: base + "~orig.jpg",
                        page: "https://images.nasa.gov/details/\(safe)",
                        credit: who, creditKey: "lib-" + Self.slugged(who),
                        creditURL: Self.moreURL, source: "NASA Image Library",
                        wiki: Self.wikiTerm(title: title, keywords: d["keywords"] as? [String] ?? [])))
                }.prefix(14).map { $0 }
            })
        }
    }

    // MARK: EPIC (Earth from DSCOVR, a million miles out)

    private func epic(_ done: @escaping (Result<[UPhoto], UnsplashError>) -> Void) {
        getJSON(URL(string: "https://epic.gsfc.nasa.gov/api/natural")!) { r in
            done(r.map { json in
                let all = (json as? [[String: Any]]) ?? []
                return all.shuffled().prefix(3).compactMap { e -> UPhoto? in
                    guard let image = e["image"] as? String, let date = e["date"] as? String,
                          date.count >= 10 else { return nil }
                    let day = String(date.prefix(10))                 // 2026-12-12
                    let path = day.replacingOccurrences(of: "-", with: "/")
                    // The PNG is full size (2048 pixels); the JPEG is a smaller fallback.
                    let archive = "https://epic.gsfc.nasa.gov/archive/natural/\(path)"
                    let url = "\(archive)/png/\(image).png"
                    let when = Self.epicDate(date)
                    return UPhoto(Self.details(
                        id: "nasa-epic-\(image)", kind: "epic",
                        title: "The whole Earth, seen from a million miles away\(when.map { ", \($0)" } ?? "")",
                        description: e["caption"] as? String,
                        image: url, fallback: "\(archive)/jpg/\(image).jpg", full: url,
                        page: "https://epic.gsfc.nasa.gov/?date=\(day)",
                        credit: "NASA EPIC Team", creditKey: "epic",
                        creditURL: "https://epic.gsfc.nasa.gov/",
                        source: "NASA EPIC camera on DSCOVR",
                        about: Self.epicAbout(e["centroid_coordinates"] as? [String: Any]),
                        wiki: "Deep Space Climate Observatory", fit: true))
                }
            })
        }
    }

    /// What the EPIC picture shows, and where the middle of it is.
    static func epicAbout(_ c: [String: Any]?) -> String {
        var s = "The sunlit side of Earth, photographed by NASA's EPIC camera on the DSCOVR spacecraft, "
            + "which sits a million miles (1.5 million km) away, between Earth and the Sun."
        if let lat = c?["lat"] as? Double, let lon = c?["lon"] as? Double {
            s += String(format: " The middle of the picture is over %.0f°%@, %.0f°%@.",
                        abs(lat), lat >= 0 ? "N" : "S", abs(lon), lon >= 0 ? "E" : "W")
        }
        return s
    }

    private static func epicDate(_ s: String) -> String? {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        guard let d = f.date(from: s) else { return nil }
        return DateFormatter.localizedString(from: d, dateStyle: .long, timeStyle: .none)
    }

    // MARK: Images

    /// Readies a downloaded NASA image for the screen and the cache: scaled
    /// down to what the screen needs (some originals are huge), and the
    /// whole-Earth squares (and other square or portrait images) set on black at the
    /// screen's shape, so the slideshow's fill doesn't crop them. Returns
    /// the image and a JPEG of it to keep. Runs off the main thread.
    static func prepare(_ data: Data, for photo: UPhoto, target: CGSize) -> (CGImage, Data)? {
        guard let src = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let longest = Int(min(max(max(target.width, target.height) * 1.12, 1600), 4200))
        let opts: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                     kCGImageSourceCreateThumbnailWithTransform: true,
                                     kCGImageSourceShouldCacheImmediately: true,
                                     kCGImageSourceThumbnailMaxPixelSize: longest]
        guard var image = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary),
              // Too small to look good full screen: skipped.
              max(image.width, image.height) >= 1400 else { return nil }

        let screen = target.width / max(target.height, 1)
        let aspect = CGFloat(image.width) / CGFloat(max(image.height, 1))
        if (photo.json["nasa_fit"] as? Bool == true || aspect < 1.25) && aspect < screen {
            // On black, at the screen's shape, with a little room around.
            let h = Int(CGFloat(image.height) * 1.08)
            let w = Int(CGFloat(h) * screen)
            if let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                   space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                   bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) {
                ctx.setFillColor(CGColor(gray: 0, alpha: 1))
                ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
                ctx.interpolationQuality = .high
                ctx.draw(image, in: CGRect(x: (w - image.width) / 2, y: (h - image.height) / 2,
                                           width: image.width, height: image.height))
                if let padded = ctx.makeImage() { image = padded }
            }
        }

        let out = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(out, UTType.jpeg.identifier as CFString, 1, nil)
        else { return nil }
        CGImageDestinationAddImage(dest, image, [kCGImageDestinationLossyCompressionQuality: 0.86] as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return (image, out as Data)
    }
}

extension UPhoto {
    /// True for NASA's own images (see NASA), false for Unsplash photos.
    var isNASA: Bool { (json["source"] as? String) == "nasa" }

    /// The credit under the title.
    var creditLine: String {
        guard isNASA else { return "Photo by \(photographer) on Unsplash" }
        let source = (json["nasa_source"] as? String) ?? "NASA"
        return "Image: \(photographer) · \(source)"
    }

    /// A sentence or two on what the picture shows (NASA only).
    var aboutText: String? {
        guard isNASA else { return nil }
        return (json["nasa_about"] as? String) ?? NASA.summary(json["description"] as? String)
    }

    /// Wikipedia's search for what the picture shows (NASA only); it goes
    /// straight to the article when the name matches one.
    var wikipediaURL: URL? {
        guard isNASA else { return nil }
        var c = URLComponents(string: "https://en.wikipedia.org/wiki/Special:Search")!
        c.queryItems = [URLQueryItem(name: "search", value: (json["nasa_wiki"] as? String) ?? title)]
        return c.url
    }

    /// The smaller copy to try when the main image can't be had (NASA only).
    var fallbackImageURL: URL? {
        ((json["urls"] as? [String: Any])?["fallback"] as? String).flatMap(URL.init(string:))
    }
}
