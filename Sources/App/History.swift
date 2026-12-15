// The photos shown most recently, remembered between launches, so ← (and
// the ‹ button) can step back through them even after the app was closed.
//
// Keeps the last `maxPhotos` photos shown, in order: each photo's Unsplash
// details (or NASA's) and where its subject is, in
// ~/Library/Caches/Nature Frames/Photos/history.json. The images themselves
// are PhotoCache's copies, which it keeps for as long as a photo is here.
// No API requests: going back only reads the disk.

import Foundation

final class PhotoHistory {
    static let shared = PhotoHistory()

    /// "At least the previous 99" when going back from a new photo.
    static let maxPhotos = 100

    struct Entry {
        let photo: UPhoto
        let focus: CGPoint?
    }

    private let url: URL
    private let io = DispatchQueue(label: "local.natureframes.history", qos: .utility)
    private var entries: [Entry] = []  // oldest first; main thread only
    private var saveWork: DispatchWorkItem?

    init() {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        url = caches.appendingPathComponent("Nature Frames/Photos/history.json")
        guard let data = try? Data(contentsOf: url),
              let list = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]] else { return }
        entries = list.compactMap { e in
            guard let j = e["photo"] as? [String: Any], var p = UPhoto(j) else { return nil }
            p.sourceTopic = e["topic"] as? String
            p.fromFavorites = (e["favorite"] as? Bool) ?? false
            var focus: CGPoint?
            if let x = e["fx"] as? Double, let y = e["fy"] as? Double { focus = CGPoint(x: x, y: y) }
            return Entry(photo: p, focus: focus)
        }
    }

    /// IDs of the remembered photos, so PhotoCache keeps their images.
    var ids: Set<String> { Set(entries.map(\.photo.id)) }

    /// The remembered photos, oldest first, leaving out any hidden since
    /// with "Not for me" and any whose image is no longer cached.
    func photos() -> [Entry] {
        entries.filter { !Hidden.shared.hides($0.photo) && PhotoCache.shared.has($0.photo.id) }
    }

    /// A photo was just shown (a new one, not a step back through history).
    /// Call on the main thread.
    func record(_ photo: UPhoto, focus: CGPoint?) {
        entries.removeAll { $0.photo.id == photo.id }
        entries.append(Entry(photo: photo, focus: focus))
        if entries.count > Self.maxPhotos { entries.removeFirst(entries.count - Self.maxPhotos) }
        saveSoon()
    }

    /// Writes at most once every few seconds, so several displays changing
    /// photos together write once.
    private func saveSoon() {
        guard saveWork == nil else { return }
        let work = DispatchWorkItem { [weak self] in self?.writeNow() }
        saveWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 3, execute: work)
    }

    private func writeNow() {
        saveWork = nil
        let list = entries.map { e -> [String: Any] in
            var d: [String: Any] = ["photo": e.photo.json]
            if let t = e.photo.sourceTopic { d["topic"] = t }
            if e.photo.fromFavorites { d["favorite"] = true }
            if let f = e.focus { d["fx"] = Double(f.x); d["fy"] = Double(f.y) }
            return d
        }
        let url = self.url
        io.async {
            if let data = try? JSONSerialization.data(withJSONObject: list) {
                try? data.write(to: url, options: .atomic)
            }
        }
    }

    /// Writes now, if anything is waiting (when the app is closing).
    func flush() {
        guard let work = saveWork else { return }
        work.cancel()
        writeNow()
        io.sync {}
    }
}
