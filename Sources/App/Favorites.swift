// Favorites (♥): photos the viewer loved, for a "Favorites" slideshow.
//
// Only each photo's Unsplash details are kept (no images), in
// ~/Library/Application Support/Nature Frames/favorites.json, so the list
// survives cache clean-ups. Images still stream from Unsplash when shown
// (the recent-photos cache covers them offline when it has a copy), and
// showing favorites costs no API requests.

import Foundation

final class Favorites {
    static let shared = Favorites()
    static let changed = Notification.Name("NatureFramesFavoritesChanged")
    /// The Favorites "category" in Settings and the feed.
    static let slug = "favorites"
    static let limit = 1000

    private struct Entry {
        let id: String
        let topic: String?   // the category the photo came from
        let added: Double
        let json: [String: Any]
    }

    private var entries: [Entry] = []  // newest first; main thread only
    private let url: URL
    private let io = DispatchQueue(label: "local.natureframes.favorites", qos: .utility)

    init() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = support.appendingPathComponent("Nature Frames", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        url = dir.appendingPathComponent("favorites.json")
        if let data = try? Data(contentsOf: url),
           let list = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]] {
            entries = list.compactMap { e in
                guard let j = e["photo"] as? [String: Any], let id = j["id"] as? String else { return nil }
                return Entry(id: id, topic: e["topic"] as? String, added: (e["added"] as? Double) ?? 0, json: j)
            }
        }
    }

    var count: Int { entries.count }
    var isEmpty: Bool { entries.isEmpty }

    func contains(_ id: String) -> Bool { entries.contains { $0.id == id } }

    /// The favorite photos, newest first, each marked as coming from Favorites.
    func photos() -> [UPhoto] {
        entries.compactMap { e in
            guard var p = UPhoto(e.json) else { return nil }
            p.sourceTopic = e.topic
            p.fromFavorites = true
            return p
        }
    }

    /// Adds the photo, or removes it if it's already a favorite.
    /// Returns true if it's a favorite now.
    @discardableResult
    func toggle(_ photo: UPhoto) -> Bool {
        let on: Bool
        if contains(photo.id) {
            entries.removeAll { $0.id == photo.id }
            on = false
        } else {
            entries.insert(Entry(id: photo.id, topic: photo.sourceTopic,
                                 added: Date().timeIntervalSince1970, json: photo.json), at: 0)
            if entries.count > Self.limit { entries.removeLast(entries.count - Self.limit) }
            on = true
        }
        save()
        NotificationCenter.default.post(name: Self.changed, object: nil)
        return on
    }

    // MARK: Moving Favorites between the Mac app and the website
    //
    // Both versions read and write the same file ("Nature Frames
    // Favorites.json"): each photo's details in the website's compact form
    // (id, title, colour, size, image, page, photographer, location), plus
    // the category it came from. Importing adds the photos not already here.

    static let fileName = "Nature Frames Favorites.json"
    static let format = "nature-frames-favorites"

    /// The Favorites, newest first, in the shared file format.
    func exportData() -> Data? {
        let list: [[String: Any]] = entries.compactMap { e in
            guard var p = Self.portable(e.json) else { return nil }
            if let t = e.topic { p["category"] = t }
            return p
        }
        let file: [String: Any] = [
            "format": Self.format, "version": 1, "app": "Nature Frames for Mac",
            "exported": ISO8601DateFormatter().string(from: Date()), "favorites": list,
        ]
        return try? JSONSerialization.data(withJSONObject: file, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
    }

    enum ImportError: Error { case notFavorites }

    /// Adds the photos in a Favorites file that aren't favorites yet (after
    /// the ones already here). Returns how many were added.
    func importData(_ data: Data) throws -> Int {
        guard let file = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              file["format"] as? String == Self.format,
              let list = file["favorites"] as? [[String: Any]] else { throw ImportError.notFavorites }
        var added = 0
        let now = Date().timeIntervalSince1970
        for (i, p) in list.enumerated() where entries.count < Self.limit {
            guard let json = Self.unsplashJSON(p), let id = json["id"] as? String, !contains(id),
                  UPhoto(json) != nil else { continue }
            entries.append(Entry(id: id, topic: p["category"] as? String, added: now - Double(i), json: json))
            added += 1
        }
        if added > 0 {
            save()
            NotificationCenter.default.post(name: Self.changed, object: nil)
        }
        return added
    }

    /// Unsplash's photo details -> the shared compact form.
    static func portable(_ j: [String: Any]) -> [String: Any]? {
        guard let id = j["id"] as? String,
              let urls = j["urls"] as? [String: Any], let raw = urls["raw"] as? String,
              let links = j["links"] as? [String: Any], let page = links["html"] as? String,
              let user = j["user"] as? [String: Any], let name = user["name"] as? String,
              let username = user["username"] as? String,
              let profile = (user["links"] as? [String: Any])?["html"] as? String else { return nil }
        let text = ((j["alt_description"] as? String) ?? (j["description"] as? String) ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        var p: [String: Any] = [
            "id": id, "title": text.isEmpty ? "Untitled" : text.prefix(1).uppercased() + text.dropFirst(),
            "color": (j["color"] as? String) ?? "#222", "w": (j["width"] as? Double) ?? 3, "h": (j["height"] as? Double) ?? 2,
            "raw": raw, "page": page, "name": name, "username": username, "profile": profile,
        ]
        if (j["source"] as? String) == "nasa" {
            // NASA's own images: where they came from, for the credit.
            p["source"] = "nasa"
            for (from, to) in [("nasa_kind", "kind"), ("nasa_source", "via"), ("nasa_fit", "fit"),
                               ("nasa_about", "about"), ("nasa_wiki", "wiki")] {
                if let v = j[from] { p[to] = v }
            }
            if let f = urls["fallback"] as? String { p["fallback"] = f }
            if let full = urls["full"] as? String { p["full"] = full }
        }
        if let loc = UPhoto.Location(j["location"] as? [String: Any]), !loc.guessed {
            var l: [String: Any] = ["name": loc.name]
            if let lat = loc.latitude, let lng = loc.longitude { l["lat"] = lat; l["lng"] = lng }
            p["location"] = l
        } else {
            p["location"] = NSNull()
        }
        return p
    }

    /// The shared compact form -> Unsplash's photo details, as the app keeps them.
    static func unsplashJSON(_ p: [String: Any]) -> [String: Any]? {
        if (p["source"] as? String) == "nasa" { return nasaJSON(p) }
        guard let id = p["id"] as? String, let raw = p["raw"] as? String, let page = p["page"] as? String,
              let name = p["name"] as? String, let username = p["username"] as? String,
              let profile = p["profile"] as? String,
              raw.hasPrefix("https://images.unsplash.com/"), page.hasPrefix("https://unsplash.com/"),
              profile.hasPrefix("https://unsplash.com/") else { return nil }
        let title = (p["title"] as? String) ?? ""
        var j: [String: Any] = [
            "id": id, "alt_description": title == "Untitled" ? "" : title,
            "color": (p["color"] as? String) ?? "#222",
            "width": (p["w"] as? Double) ?? 3, "height": (p["h"] as? Double) ?? 2,
            "urls": ["raw": raw, "full": raw + (raw.contains("?") ? "&" : "?") + "q=85&fm=jpg"],
            "links": ["html": page, "download_location": "https://api.unsplash.com/photos/\(id)/download"],
            "user": ["name": name, "username": username, "links": ["html": profile]],
        ]
        if let l = p["location"] as? [String: Any], let place = l["name"] as? String {
            var loc: [String: Any] = ["name": place]
            if let lat = l["lat"] as? Double, let lng = l["lng"] as? Double {
                loc["position"] = ["latitude": lat, "longitude": lng]
            }
            j["location"] = loc
        }
        return j
    }

    /// NASA hosts a Favorites file may point at (images and pages).
    static func isNASALink(_ s: String?) -> Bool {
        guard let s, let u = URL(string: s), u.scheme == "https", let host = u.host else { return false }
        return host == "nasa.gov" || host.hasSuffix(".nasa.gov")
    }

    /// A NASA image in the shared compact form -> the details the app keeps.
    static func nasaJSON(_ p: [String: Any]) -> [String: Any]? {
        guard let id = p["id"] as? String, id.hasPrefix("nasa-"),
              let raw = p["raw"] as? String, let page = p["page"] as? String,
              let name = p["name"] as? String, let username = p["username"] as? String,
              let profile = p["profile"] as? String,
              isNASALink(raw), isNASALink(page), isNASALink(profile) else { return nil }
        var urls: [String: Any] = ["raw": raw]
        let full = p["full"] as? String
        urls["full"] = isNASALink(full) ? full! : raw
        if let f = p["fallback"] as? String, isNASALink(f) { urls["fallback"] = f }
        let title = (p["title"] as? String) ?? ""
        var j: [String: Any] = [
            "id": id, "source": "nasa", "alt_description": title == "Untitled" ? "" : title,
            "urls": urls, "links": ["html": page],
            "user": ["name": name, "username": username, "links": ["html": profile]],
        ]
        if let k = p["kind"] as? String { j["nasa_kind"] = k }
        if let v = p["via"] as? String { j["nasa_source"] = v }
        if p["fit"] as? Bool == true { j["nasa_fit"] = true }
        if let a = p["about"] as? String, !a.isEmpty { j["nasa_about"] = String(a.prefix(400)) }
        if let w = p["wiki"] as? String, !w.isEmpty { j["nasa_wiki"] = String(w.prefix(100)) }
        return j
    }

    private func save() {
        let list: [[String: Any]] = entries.map { e in
            var d: [String: Any] = ["photo": e.json, "added": e.added]
            if let t = e.topic { d["topic"] = t }
            return d
        }
        let url = url
        io.async {
            if let data = try? JSONSerialization.data(withJSONObject: list) {
                try? data.write(to: url, options: .atomic)
            }
        }
    }
}
