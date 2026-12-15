// A small cache of recently shown photos on disk, so there is always
// something to show when Unsplash's hourly limit is used up, the Mac is
// offline, or the key is missing.
//
// Keeps the most recent `maxPhotos` photos (images sized for this Mac's
// screen, plus each photo's Unsplash details for the credit and links) in
// ~/Library/Caches/Nature Frames/Photos. The oldest go first, but never one
// still in the ← history (PhotoHistory), which shares these images. macOS may
// also clear it when disk space runs low; it simply fills up again.

import Foundation

final class PhotoCache {
    static let shared = PhotoCache()

    /// A typical session shows 20 to 60 photos (10 minutes awake at 10 to 30
    /// seconds a photo), so 100 covers a few sessions without obvious repeats.
    /// About 1.5 to 2.5 MB each: roughly 150 to 250 MB in all.
    static let maxPhotos = 100
    /// Room for the photos fetched ahead and not shown yet, so they don't
    /// push out the history's images: at most 100 + 5 photos.
    static let notYetShown = 5

    private struct Entry {
        let id: String
        let topic: String?
        let json: [String: Any]
    }

    private let dir: URL
    private let indexURL: URL
    private let io = DispatchQueue(label: "local.natureframes.photocache", qos: .utility)
    private var entries: [Entry] = []  // oldest first; main thread only

    init() {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        dir = caches.appendingPathComponent("Nature Frames/Photos", isDirectory: true)
        indexURL = dir.appendingPathComponent("index.json")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        if let data = try? Data(contentsOf: indexURL),
           let list = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]] {
            entries = list.compactMap { e in
                guard let id = e["id"] as? String, let json = e["photo"] as? [String: Any],
                      FileManager.default.fileExists(atPath: imageURL(id).path) else { return nil }
                return Entry(id: id, topic: e["topic"] as? String, json: json)
            }
        }
    }

    var count: Int { entries.count }

    private func imageURL(_ id: String) -> URL {
        dir.appendingPathComponent(id.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? id)
            .appendingPathExtension("jpg")
    }

    /// The cached photos, those from `categories` first (each group shuffled).
    func photos(preferring categories: [String]) -> [UPhoto] {
        let wanted = Set(categories)
        let all = entries.compactMap { e -> (UPhoto, Bool)? in
            guard var p = UPhoto(e.json) else { return nil }
            p.sourceTopic = e.topic
            return (p, wanted.isEmpty || wanted.contains(e.topic ?? ""))
        }
        return all.filter { $0.1 }.map(\.0).shuffled() + all.filter { !$0.1 }.map(\.0).shuffled()
    }

    func has(_ id: String) -> Bool { entries.contains { $0.id == id } }

    // MARK: Photos fetched but not shown yet

    /// Saves the photos still waiting to be shown (details only, no images),
    /// so the next launch can start with them instead of asking Unsplash again.
    func saveUpcoming(_ pools: [String: [UPhoto]]) {
        let list: [[String: Any]] = pools.flatMap { cat, photos in
            photos.map { ["topic": cat, "photo": $0.json] as [String: Any] }
        }
        let url = dir.appendingPathComponent("upcoming.json")
        io.async {
            if let data = try? JSONSerialization.data(withJSONObject: ["saved": Date().timeIntervalSince1970,
                                                                       "photos": list]) {
                try? data.write(to: url, options: .atomic)
            }
        }
    }

    /// The photos saved by `saveUpcoming`, by category, if saved in the last
    /// two days (Unsplash image links are meant to be fresh).
    func loadUpcoming() -> [String: [UPhoto]] {
        let url = dir.appendingPathComponent("upcoming.json")
        guard let data = try? Data(contentsOf: url),
              let d = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let saved = d["saved"] as? Double, Date().timeIntervalSince1970 - saved < 2 * 86400,
              let list = d["photos"] as? [[String: Any]] else { return [:] }
        var out: [String: [UPhoto]] = [:]
        for e in list {
            guard let cat = e["topic"] as? String, let j = e["photo"] as? [String: Any], var p = UPhoto(j) else { continue }
            p.sourceTopic = cat.isEmpty ? nil : cat
            out[cat, default: []].append(p)
        }
        return out
    }

    /// The cached image for a photo, if there is one. Safe on any thread.
    func imageData(for id: String) -> Data? {
        try? Data(contentsOf: imageURL(id))
    }

    /// Adds a photo that was just shown. Call on the main thread.
    func store(_ photo: UPhoto, imageData data: Data) {
        guard !has(photo.id) else { return }
        entries.append(Entry(id: photo.id, topic: photo.sourceTopic, json: photo.json))
        // The oldest go first, except photos still in the ← history (see
        // PhotoHistory) and the few just fetched and not shown yet.
        var dropped: [String] = []
        let keep = PhotoHistory.shared.ids
        let fresh = Set(entries.suffix(Self.notYetShown).map(\.id))
        while entries.count > Self.maxPhotos,
              let i = entries.firstIndex(where: { !keep.contains($0.id) && !fresh.contains($0.id) }) {
            dropped.append(entries.remove(at: i).id)
        }
        while entries.count > Self.maxPhotos + Self.notYetShown { dropped.append(entries.removeFirst().id) }
        let index = entries.map { e -> [String: Any] in
            var d: [String: Any] = ["id": e.id, "photo": e.json]
            if let t = e.topic { d["topic"] = t }
            return d
        }
        let file = imageURL(photo.id), indexURL = indexURL
        let oldFiles = dropped.map(imageURL)
        io.async {
            try? data.write(to: file, options: .atomic)
            oldFiles.forEach { try? FileManager.default.removeItem(at: $0) }
            if let json = try? JSONSerialization.data(withJSONObject: index) {
                try? json.write(to: indexURL, options: .atomic)
            }
        }
    }
}
