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
