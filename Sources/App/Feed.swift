// The stream of photos for the slideshow: fetches batches of random photos
// for the chosen Unsplash categories and downloads the next couple of images
// ahead of time. Every photo shown goes into a small cache on disk
// (PhotoCache); when the API is out of requests for the hour, offline, or
// has no key, the slideshow replays photos from that cache instead.

import AppKit
import ImageIO

final class Feed {
    struct Item {
        let photo: UPhoto
        let image: CGImage
        /// Where the eye goes first (see Focus), for the drift.
        var focus: CGPoint? = nil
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
    /// Cached photos waiting to be replayed while Unsplash is unavailable.
    private var replay: [UPhoto] = []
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
        // Start with the photos left over from last time, so opening the
        // slideshow doesn't cost API requests until they run low.
        let saved = PhotoCache.shared.loadUpcoming()
        for cat in categories {
            if let p = saved[cat]?.filter({ !Hidden.shared.hides($0) }), !p.isEmpty { pools[cat] = p }
        }
        waitForAllCategories()
        NotificationCenter.default.addObserver(forName: Settings.topicsChanged, object: nil, queue: .main) {
            [weak self] _ in self?.reset()
        }
        // A photo added to or removed from Favorites: deal from the new list.
        NotificationCenter.default.addObserver(forName: Favorites.changed, object: nil, queue: .main) {
            [weak self] _ in self?.pools[Favorites.slug] = nil
        }
        // "Not for me": drop the hidden photos (or photographer) from
        // everything waiting to be shown.
        NotificationCenter.default.addObserver(forName: Hidden.changed, object: nil, queue: .main) {
            [weak self] _ in self?.dropHidden()
        }
    }

    private func dropHidden() {
        let hidden = Hidden.shared
        for (cat, pool) in pools { pools[cat] = pool.filter { !hidden.hides($0) } }
        replay.removeAll { hidden.hides($0) }
        ready.removeAll { hidden.hides($0.photo) }
        saveUpcomingSoon()
        fill()
    }

    /// Start over with the current topics (keeps the photo on screen).
    func reset() {
        generation += 1
        pools.removeAll()
        deck.removeAll()
        replay.removeAll()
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
    /// Favorites counts only once it has photos.
    private var categories: [String] {
        var slugs = Settings.shared.activeTopics
        if Favorites.shared.isEmpty { slugs.removeAll { $0 == Favorites.slug } }
        return slugs.isEmpty ? [""] : slugs
    }

    private func waitForAllCategories() {
        startMixAt = Date().addingTimeInterval(4)
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.1) { [weak self] in self?.fill() }
    }

    private func fill() {
        guard !Bedtime.shared.asleep else { return }  // no photos overnight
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
            if c == Favorites.slug {
                if let photo = nextFavorite() { lastCategory = c; return photo }
                continue
            }
            if var pool = pools[c], !pool.isEmpty {
                lastCategory = c
                let photo = pool.removeFirst()
                pools[c] = pool
                saveUpcomingSoon()
                return photo
            }
        }
        // Unsplash unavailable: replay photos from the cache on disk, those
        // from the chosen categories first. Skip ones shown moments ago.
        guard Date() < apiPausedUntil else { return nil }
        if replay.isEmpty {
            let recent = Set(seen.suffix(10))
            replay = PhotoCache.shared.photos(preferring: Settings.shared.activeTopics)
            replay.removeAll { Hidden.shared.hides($0) }
            if replay.count > recent.count { replay.removeAll { recent.contains($0.id) } }
        }
        return replay.isEmpty ? nil : replay.removeFirst()
    }

    private var lastCategory: String?

    /// The next photo from Favorites, dealt from a shuffled copy of the list
    /// (no API request). While Unsplash can't be reached, only favorites with
    /// a copy in the cache on disk.
    private func nextFavorite() -> UPhoto? {
        if pools[Favorites.slug]?.isEmpty ?? true {
            let all = Favorites.shared.photos().filter { !Hidden.shared.hides($0) }.shuffled()
            let recent = Set(seen.suffix(20))
            let fresh = all.filter { !recent.contains($0.id) }
            pools[Favorites.slug] = fresh.isEmpty ? all : fresh
        }
        guard var pool = pools[Favorites.slug] else { return nil }
        let offline = Date() < apiPausedUntil
        guard let i = offline ? pool.firstIndex(where: { PhotoCache.shared.has($0.id) }) : pool.indices.first
        else { return nil }
        let photo = pool.remove(at: i)
        pools[Favorites.slug] = pool
        return photo
    }
    private var failedFavorites = 0

    /// Asks Unsplash for 30 more photos for every category running low.
    /// Right after a change that's each chosen category at once (one request
    /// each), so they all mix in from the start.
    private func fetchMore() {
        guard Date() >= apiPausedUntil else { return }
        for cat in categories where cat != Favorites.slug
            && (pools[cat]?.count ?? 0) < refillBelow && !fetching.contains(cat) {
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
                var fresh = photos.filter {
                    !self.seen.contains($0.id) && !waiting.contains($0.id) && !Hidden.shared.hides($0)
                }
                // Zen mode: only the calmest of the batch (all of it if none pass).
                if Zen.categories.contains(cat) {
                    let calm = fresh.filter(Zen.suits)
                    if !calm.isEmpty { fresh = calm }
                }
                self.pools[cat, default: []] += fresh.shuffled()  // [] marks "answered"
                self.saveUpcomingSoon()
                if fresh.isEmpty { self.pauseAPI(for: 30) }
            case .failure(.noKey):
                self.status = .noKey
                self.pauseAPI(for: 60)
            case .failure(.badKey):
                self.status = .badKey
                self.pauseAPI(for: 60)
            case .failure(.rateLimited):
                self.status = .rateLimited
                self.pauseAPI(for: 5 * 60)
            case .failure:
                self.status = .offline
                self.pauseAPI(for: 60)
            }
            self.fill()
        }

        if cat == NASA.slug {
            NASA.shared.photos(done: handle)   // NASA's own APIs, not Unsplash's requests
        } else {
            Unsplash.shared.randomPhotos(topic: cat.isEmpty ? nil : cat, done: handle)
        }
    }

    private var saveWork: DispatchWorkItem?

    /// Saves the waiting photos a moment after they change (batched).
    private func saveUpcomingSoon() {
        saveWork?.cancel()
        let w = DispatchWorkItem { [weak self] in
            guard let self else { return }
            PhotoCache.shared.saveUpcoming(self.pools.filter { $0.key != Favorites.slug })
        }
        saveWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 1, execute: w)
    }

    private func pauseAPI(for seconds: TimeInterval) {
        apiPausedUntil = Date().addingTimeInterval(seconds)
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds + 1) { [weak self] in self?.fill() }
    }

    private func load(_ photo: UPhoto) {
        guard let url = photo.imageURL(filling: target) else { return }
        loading += 1
        let gen = generation
        let cached = PhotoCache.shared.has(photo.id)
        let target = self.target
        let finish: (Data?) -> Void = { [weak self] downloaded in
            var data = downloaded
            var prepared: CGImage?
            // NASA originals can be huge or square: sized and framed for the
            // screen once, and that smaller copy is what gets cached.
            if photo.isNASA, !cached, let d = downloaded {
                if let (img, jpeg) = NASA.prepare(d, for: photo, target: target) {
                    prepared = img; data = jpeg
                } else {
                    data = nil
                }
            }
            let image: CGImage? = prepared ?? data.flatMap { d in
                guard let src = CGImageSourceCreateWithData(d as CFData, nil) else { return nil }
                return CGImageSourceCreateImageAtIndex(src, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
            }
            let focus = image.flatMap { Focus.point(in: $0) }  // off the main thread
            DispatchQueue.main.async {
                guard let self, gen == self.generation else { return }
                self.loading -= 1
                if let image, let data {
                    if photo.fromFavorites { self.failedFavorites = 0 }
                    if !cached { PhotoCache.shared.store(photo, imageData: data) }
                    self.remember(photo)
                    self.deliver(Item(photo: photo, image: image, focus: focus))
                } else if photo.fromFavorites && !cached {
                    // Favorites don't need the API, so a run of failed images
                    // means no connection: pause and use cached copies.
                    self.failedFavorites += 1
                    if self.failedFavorites >= 3 {
                        self.failedFavorites = 0
                        self.status = .offline
                        self.pauseAPI(for: 60)
                    }
                } else if !cached && PhotoCache.shared.count == 0 && self.pools.values.allSatisfy({ $0.isEmpty }) {
                    self.status = .offline
                    self.pauseAPI(for: 30)
                }
                self.fill()
            }
        }
        if cached {
            // From the cache on disk: no network needed.
            DispatchQueue.global(qos: .userInitiated).async {
                finish(PhotoCache.shared.imageData(for: photo.id))
            }
        } else if let fallback = photo.fallbackImageURL {
            // NASA: the smaller copy when the main one isn't there.
            Unsplash.shared.downloadImage(url) { data in
                if let data { return finish(data) }
                Unsplash.shared.downloadImage(fallback, done: finish)
            }
        } else {
            Unsplash.shared.downloadImage(url, done: finish)
        }
    }

    private func remember(_ photo: UPhoto) {
        seen.append(photo.id)
        if seen.count > 1000 { seen.removeFirst(seen.count - 1000) }
    }
}
