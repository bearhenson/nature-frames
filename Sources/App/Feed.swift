// The stream of photos for the slideshow: fetches batches of random photos
// from the chosen Unsplash topics, downloads the next couple of images ahead
// of time, and falls back to replaying recent photos if the API is out of
// requests for the hour or offline. Nothing is stored on disk.

import AppKit
import ImageIO

final class Feed {
    struct Item {
        let photo: UPhoto
        let image: CGImage
    }

    enum Status: Equatable {
        case ok
        case noKey
        case badKey
        case offline
        case rateLimited
    }

    private var queue: [UPhoto] = []
    private var history: [UPhoto] = []     // recently shown, for replay when the API is unavailable
    private var seen: [String] = []        // recent IDs, to avoid repeats
    private var ready: [Item] = []
    private var loading = 0
    private var fetching = false
    private var apiPausedUntil = Date.distantPast
    private var waiters: [(Item) -> Void] = []
    private var generation = 0

    var target = CGSize(width: 2560, height: 1664)
    static let statusChanged = Notification.Name("NatureFramesFeedStatus")
    private(set) var status: Status = .ok {
        didSet { if status != oldValue { NotificationCenter.default.post(name: Self.statusChanged, object: self) } }
    }

    init() {
        NotificationCenter.default.addObserver(forName: Settings.topicsChanged, object: nil, queue: .main) {
            [weak self] _ in self?.reset()
        }
    }

    /// Start over with the current topics (keeps the photo on screen).
    func reset() {
        generation += 1
        queue.removeAll()
        ready.removeAll()
        loading = 0
        fetching = false
        apiPausedUntil = .distantPast
        fill()
    }

    /// Calls `done` with the next photo and its image, as soon as one is ready.
    func next(_ done: @escaping (Item) -> Void) {
        if !ready.isEmpty {
            done(ready.removeFirst())
        } else {
            waiters.append(done)
        }
        fill()
    }

    private func deliver(_ item: Item) {
        if !waiters.isEmpty {
            waiters.removeFirst()(item)
        } else {
            ready.append(item)
        }
    }

    private func fill() {
        if queue.count < 8 { fetchMore() }
        while ready.count + loading < 2 + waiters.count {
            guard let photo = nextPhoto() else { break }
            load(photo)
        }
    }

    private func nextPhoto() -> UPhoto? {
        if !queue.isEmpty { return queue.removeFirst() }
        // API unavailable: replay something shown earlier, oldest first.
        if !history.isEmpty && Date() < apiPausedUntil {
            return history.removeFirst()
        }
        return nil
    }

    /// Known landscape photo counts per topic, to pick pages that exist.
    private var topicTotals: [String: Int] = [:]
    private var topicTurn = 0

    private func fetchMore() {
        guard !fetching, Date() >= apiPausedUntil else { return }
        fetching = true
        let gen = generation
        let slugs = Settings.shared.topicSlugs

        let handle: (Result<[UPhoto], UnsplashError>) -> Void = { [weak self] result in
            guard let self, gen == self.generation else { return }
            self.fetching = false
            switch result {
            case .success(let photos):
                self.status = .ok
                let fresh = photos.filter { !self.seen.contains($0.id) }.shuffled()
                self.queue.append(contentsOf: fresh)
                if photos.isEmpty { self.pauseAPI(for: 30) }
            case .failure(.noKey):
                self.status = .noKey
            case .failure(.badKey):
                self.status = .badKey
            case .failure(.rateLimited):
                if self.history.isEmpty { self.status = .rateLimited }
                self.pauseAPI(for: 10 * 60)
            case .failure:
                if self.history.isEmpty { self.status = .offline }
                self.pauseAPI(for: 60)
            }
            self.fill()
        }

        guard !slugs.isEmpty else {
            Unsplash.shared.randomPhotos(done: handle)
            return
        }
        // Take turns between the chosen categories, a random page each time.
        let slug = slugs[topicTurn % slugs.count]
        topicTurn += 1
        let pages = topicTotals[slug].map { max(1, min(300, $0 / 30)) } ?? 20
        let page = Int.random(in: 1...pages)
        Unsplash.shared.topicPhotos(slug: slug, page: page) { [weak self] result in
            if case .success(let r) = result, let total = r.total { self?.topicTotals[slug] = total }
            if case .success(let r) = result, r.photos.isEmpty, page > 1 {
                // Past the last page: retry with the real page count.
                self?.fetching = false
                self?.fill()
                return
            }
            handle(result.map { $0.photos })
        }
    }

    private func pauseAPI(for seconds: TimeInterval) {
        apiPausedUntil = Date().addingTimeInterval(seconds)
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds + 1) { [weak self] in self?.fill() }
    }

    private func load(_ photo: UPhoto) {
        guard let url = photo.imageURL(filling: target) else { return }
        loading += 1
        let gen = generation
        Unsplash.shared.downloadImage(url) { [weak self] data in
            let image: CGImage? = data.flatMap { d in
                guard let src = CGImageSourceCreateWithData(d as CFData, nil) else { return nil }
                return CGImageSourceCreateImageAtIndex(src, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
            }
            DispatchQueue.main.async {
                guard let self, gen == self.generation else { return }
                self.loading -= 1
                if let image {
                    self.status = .ok
                    self.remember(photo)
                    self.deliver(Item(photo: photo, image: image))
                } else if self.history.isEmpty && self.queue.isEmpty {
                    self.status = .offline
                    self.pauseAPI(for: 30)
                }
                self.fill()
            }
        }
    }

    private func remember(_ photo: UPhoto) {
        seen.append(photo.id)
        if seen.count > 1000 { seen.removeFirst(seen.count - 1000) }
        history.append(photo)
        if history.count > 200 { history.removeFirst(history.count - 200) }
    }
}
