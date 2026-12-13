// The stream of photos for the slideshow: fetches batches of random photos
// for the chosen Unsplash categories, downloads the next couple of images ahead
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

    /// Photos waiting to be shown, one pool per category ("" = any photo).
    private var pools: [String: [UPhoto]] = [:]
    /// The categories in a shuffled order; each photo takes the next one,
    /// so every category gets its turn and the order doesn't feel mechanical.
    private var deck: [String] = []
    /// A pool this small asks Unsplash for 30 more.
    private let refillBelow = 6
    private var history: [UPhoto] = []     // recently shown, for replay when the API is unavailable
    private var seen: [String] = []        // recent IDs, to avoid repeats
    private var ready: [Item] = []
    private var loading = 0
    /// Categories with a request to Unsplash in flight.
    private var fetching: Set<String> = []
    /// Until then, wait for every category's first batch before picking
    /// photos, so the first few aren't all from whichever answered first.
    private var startMixAt = Date.distantPast
    private var apiPausedUntil = Date.distantPast
    private var waiters: [(Item) -> Void] = []
    private var generation = 0

    var target = CGSize(width: 2560, height: 1664)
    static let statusChanged = Notification.Name("NatureFramesFeedStatus")
    private(set) var status: Status = .ok {
        didSet { if status != oldValue { NotificationCenter.default.post(name: Self.statusChanged, object: self) } }
    }

    init() {
        waitForAllCategories()
        NotificationCenter.default.addObserver(forName: Settings.topicsChanged, object: nil, queue: .main) {
            [weak self] _ in self?.reset()
        }
    }

    /// Start over with the current topics (keeps the photo on screen).
    func reset() {
        generation += 1
        pools.removeAll()
        deck.removeAll()
        ready.removeAll()
        loading = 0
        fetching = []
        apiPausedUntil = .distantPast
        waitForAllCategories()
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

    /// The chosen categories, or "" for any photo when none is chosen.
    private var categories: [String] {
        let slugs = Settings.shared.topicSlugs
        return slugs.isEmpty ? [""] : slugs
    }

    private func waitForAllCategories() {
        startMixAt = Date().addingTimeInterval(4)
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.1) { [weak self] in self?.fill() }
    }

    private func fill() {
        fetchMore()
        let firstBatchesDue = categories.contains { pools[$0] == nil && fetching.contains($0) }
        if firstBatchesDue && Date() < startMixAt { return }
        while ready.count + loading < 2 + waiters.count {
            guard let photo = nextPhoto() else { break }
            load(photo)
        }
    }

    private func nextPhoto() -> UPhoto? {
        let cats = categories
        // Deal from the categories in turn. A category still waiting for its
        // first batch is skipped this time round and joins in when it arrives.
        for _ in 0..<(cats.count * 2) {
            if deck.isEmpty {
                var d = cats.shuffled()
                // Don't let the new round start with the category just shown.
                if d.count > 1, d.first == lastCategory { d.swapAt(0, d.count - 1) }
                deck = d
            }
            let c = deck.removeFirst()
            if var pool = pools[c], !pool.isEmpty {
                lastCategory = c
                let photo = pool.removeFirst()
                pools[c] = pool
                return photo
            }
        }
        // API unavailable: replay something shown earlier, oldest first.
        if !history.isEmpty && Date() < apiPausedUntil {
            return history.removeFirst()
        }
        return nil
    }

    private var lastCategory: String?

    /// Asks Unsplash for 30 more photos for every category running low.
    /// Right after a change that's each chosen category at once (one request
    /// each), so they all mix in from the start.
    private func fetchMore() {
        guard Date() >= apiPausedUntil else { return }
        for cat in categories where (pools[cat]?.count ?? 0) < refillBelow && !fetching.contains(cat) {
            fetch(cat)
        }
    }

    private func fetch(_ cat: String) {
        fetching.insert(cat)
        let gen = generation

        let handle: (Result<[UPhoto], UnsplashError>) -> Void = { [weak self] result in
            guard let self, gen == self.generation else { return }
            self.fetching.remove(cat)
            switch result {
            case .success(let photos):
                self.status = .ok
                let waiting = Set(self.pools.values.joined().map(\.id))
                let fresh = photos.filter { !self.seen.contains($0.id) && !waiting.contains($0.id) }
                self.pools[cat, default: []] += fresh.shuffled()  // [] marks "answered"
                if fresh.isEmpty { self.pauseAPI(for: 30) }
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

        Unsplash.shared.randomPhotos(topic: cat.isEmpty ? nil : cat, done: handle)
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
                } else if self.history.isEmpty && self.pools.values.allSatisfy({ $0.isEmpty }) {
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
