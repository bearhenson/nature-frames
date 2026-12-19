// User settings (stored in the app's preferences) and the photo filters.

import AppKit
import CoreImage

enum PhotoFilter: String, CaseIterable {
    case original, anselAdams, sepia, moody, fadedFilm, vintage

    var title: String {
        switch self {
        case .original: return "Original"
        case .anselAdams: return "Ansel Adams"
        case .sepia: return "Sepia"
        case .moody: return "Moody"
        case .fadedFilm: return "Faded Film"
        case .vintage: return "Vintage"
        }
    }
}

/// How one photo gives way to the next.
enum PhotoTransition: String, CaseIterable {
    case crossFade, fadeToBlack, slide, push, zoom

    var title: String {
        switch self {
        case .crossFade: return "Cross-fade"
        case .fadeToBlack: return "Fade to Black"
        case .slide: return "Slide"
        case .push: return "Push"
        case .zoom: return "Zoom"
        }
    }
}

/// An optional clock in the bottom-right corner.
enum ClockStyle: String, CaseIterable {
    case off, time, timeAndDate

    var title: String {
        switch self {
        case .off: return "Off"
        case .time: return "Time"
        case .timeAndDate: return "Time and date"
        }
    }
}

/// Optional weather above the clock (Settings › Weather), for the place
/// typed in Settings.
enum WeatherStyle: String, CaseIterable {
    case off, temperature, temperatureAndSky

    var title: String {
        switch self {
        case .off: return "Off"
        case .temperature: return "Temperature"
        case .temperatureAndSky: return "Temperature and sky"
        }
    }
}

final class Settings {
    static let shared = Settings()
    static let changed = Notification.Name("NatureFramesSettingsChanged")
    static let topicsChanged = Notification.Name("NatureFramesTopicsChanged")
    static let filterChanged = Notification.Name("NatureFramesFilterChanged")
    static let clockChanged = Notification.Name("NatureFramesClockChanged")

    static let defaultTopics = ["nature", "animals"]
    private let d = UserDefaults.standard

    /// Seconds each photo stays on screen.
    /// The times the "Time on each photo" slider steps through: a few short
    /// ones, then every 30 seconds up to 5 minutes, every minute up to 10,
    /// and every 5 minutes up to 30.
    static let durationSteps: [Double] =
        [10, 15, 20]
        + Array(stride(from: 30.0, through: 300, by: 30))
        + Array(stride(from: 360.0, through: 600, by: 60))
        + Array(stride(from: 900.0, through: 1800, by: 300))

    /// The step closest to `seconds`.
    static func nearestDurationStep(_ seconds: Double) -> Int {
        durationSteps.indices.min { abs(durationSteps[$0] - seconds) < abs(durationSteps[$1] - seconds) } ?? 1
    }

    /// "15 seconds", "1½ minutes", "5 minutes"
    static func durationTitle(_ seconds: Double) -> String {
        let s = Int(seconds.rounded())
        if s < 60 { return "\(s) seconds" }
        let m = s / 60
        if s % 60 == 0 { return m == 1 ? "1 minute" : "\(m) minutes" }
        if s % 60 == 30 { return "\(m)½ minutes" }
        return "\(m) min \(s % 60) s"
    }

    var duration: Double {
        get { let v = d.double(forKey: "PhotoSeconds"); return v >= 4 ? v : 15 }
        set { d.set(newValue, forKey: "PhotoSeconds"); post(Self.changed) }
    }

    /// Unsplash topic slugs to show; empty means any photo.
    var topicSlugs: [String] {
        get { d.stringArray(forKey: "Topics") ?? Self.defaultTopics }
        set { d.set(newValue, forKey: "Topics"); post(Self.topicsChanged) }
    }

    /// The categories the slideshow plays: Zen mode's calming ones while
    /// it's on, otherwise the ones chosen in Settings.
    var activeTopics: [String] { zenMode ? Zen.categories : topicSlugs }

    /// Seconds on each photo as played: in Zen mode, never under 30.
    var photoSeconds: Double { zenMode ? max(duration, Zen.minimumSeconds) : duration }

    /// Zen mode: calming photos, a slower pace and calming sound.
    var zenMode: Bool {
        get { d.bool(forKey: "ZenMode") }
        set {
            d.set(newValue, forKey: "ZenMode")
            post(Zen.changed)
            post(Self.topicsChanged)   // the feed switches to (or from) the calming photos
            post(Self.changed)         // and the time on each photo
        }
    }

    /// The Zen sound (Ocean waves at first).
    var zenSound: ZenSound {
        get { ZenSound(rawValue: d.string(forKey: "ZenSound") ?? "") ?? .ocean }
        set { d.set(newValue.rawValue, forKey: "ZenSound"); post(Zen.changed) }
    }

    /// Zen mode's sound plays outside Zen mode too (off at first).
    var soundOutsideZen: Bool {
        get { d.bool(forKey: "SoundOutsideZen") }
        set { d.set(newValue, forKey: "SoundOutsideZen"); post(Zen.changed) }
    }

    /// The Zen sound's volume, 0 to 1 (quiet at first).
    var zenVolume: Double {
        get { d.object(forKey: "ZenVolume") == nil ? 0.5 : d.double(forKey: "ZenVolume") }
        set { d.set(newValue, forKey: "ZenVolume"); post(Zen.changed) }
    }

    /// Music from Spotify, on or off (off at first). The links are kept
    /// while it's off, for next time.
    var spotifyOn: Bool {
        get { d.bool(forKey: "SpotifyOn") }
        set { d.set(newValue, forKey: "SpotifyOn"); post(Spotify.changed) }
    }

    /// Music from Spotify: the playlist (or album) for the usual slideshow,
    /// as a Spotify URI ("spotify:playlist:<id>"), or "" for none.
    var spotifyPlaylist: String {
        get { d.string(forKey: "SpotifyPlaylist") ?? "" }
        set { d.set(newValue, forKey: "SpotifyPlaylist"); post(Spotify.changed) }
    }

    /// The Spotify playlist for Zen mode, or "" for none.
    var spotifyZenPlaylist: String {
        get { d.string(forKey: "SpotifyZenPlaylist") ?? "" }
        set { d.set(newValue, forKey: "SpotifyZenPlaylist"); post(Spotify.changed) }
    }

    /// Play the songs in random order (on at first).
    var spotifyShuffle: Bool {
        get { d.object(forKey: "SpotifyShuffle") == nil ? true : d.bool(forKey: "SpotifyShuffle") }
        set { d.set(newValue, forKey: "SpotifyShuffle") }
    }

    /// Words the viewer added as their own categories ("lighthouses"), most
    /// recent first. Each is chosen as the category slug "search:<words>".
    var searches: [String] {
        get { d.stringArray(forKey: "Searches") ?? [] }
        set { d.set(Array(newValue.prefix(Self.searchesKept)), forKey: "Searches") }
    }
    static let searchesKept = 8

    /// Categories the viewer removed from the list in Settings (Edit list),
    /// so there are fewer to choose from. Unsplash topic slugs; the
    /// viewer's own searches are simply dropped from `searches` instead.
    var hiddenTopics: [String] {
        get { d.stringArray(forKey: "HiddenTopics") ?? [] }
        set { d.set(newValue, forKey: "HiddenTopics") }
    }
    static let searchPrefix = "search:"

    /// Seconds the Mac must be idle before the slideshow starts by itself;
    /// 0 means never. Read by the paleblue-idle helper.
    var idleSeconds: Double {
        get { d.object(forKey: "IdleSeconds") == nil ? 90 : d.double(forKey: "IdleSeconds") }
        set { d.set(newValue, forKey: "IdleSeconds"); d.synchronize() }
    }

    static let idleChoices: [(seconds: Double, title: String)] = [
        (60, "1 minute"), (90, "1½ minutes"), (120, "2 minutes"), (180, "3 minutes"),
        (300, "5 minutes"), (600, "10 minutes"), (900, "15 minutes"), (1200, "20 minutes"),
        (1800, "30 minutes"), (2700, "45 minutes"), (3600, "1 hour"), (0, "Never"),
    ]

    var transition: PhotoTransition {
        get { PhotoTransition(rawValue: d.string(forKey: "Transition") ?? "") ?? .crossFade }
        set { d.set(newValue.rawValue, forKey: "Transition") }
    }

    static let playChanged = Notification.Name("NatureFramesPlayChanged")

    /// Minutes the slideshow plays before letting the Mac's own screen saver
    /// (or display sleep) take over; 0 means keep playing until stopped.
    var playMinutes: Double {
        get { d.object(forKey: "KeepDisplayAwakeMinutes") == nil ? 10 : d.double(forKey: "KeepDisplayAwakeMinutes") }
        set { d.set(newValue, forKey: "KeepDisplayAwakeMinutes"); post(Self.playChanged) }
    }

    static let playChoices: [(minutes: Double, title: String)] = [
        (5, "5 minutes"), (10, "10 minutes"), (15, "15 minutes"), (20, "20 minutes"),
        (30, "30 minutes"), (45, "45 minutes"), (60, "1 hour"), (120, "2 hours"),
        (240, "4 hours"), (0, "Until I press Esc"),
    ]

    /// With two or more displays: one photo spread across all of them,
    /// instead of a different photo on each. Applies from the next start.
    var spanDisplays: Bool {
        get { d.bool(forKey: "SpanDisplays") }
        set { d.set(newValue, forKey: "SpanDisplays") }
    }

    var filter: PhotoFilter {
        get { PhotoFilter(rawValue: d.string(forKey: "Filter") ?? "") ?? .original }
        set { d.set(newValue.rawValue, forKey: "Filter"); post(Self.filterChanged) }
    }

    /// Shown or not, and how much. The place is kept when it's Off.
    var weather: WeatherStyle {
        get { WeatherStyle(rawValue: d.string(forKey: "Weather") ?? "") ?? .off }
        set {
            d.set(newValue.rawValue, forKey: "Weather")
            NotificationCenter.default.post(name: Weather.changed, object: nil)
            Weather.shared.refresh()
        }
    }

    /// °F or °C for the weather. At first, whichever the Mac uses.
    var fahrenheit: Bool {
        get {
            if d.object(forKey: "Fahrenheit") == nil {
                return MeasurementFormatter().string(from: Measurement(value: 0, unit: UnitTemperature.celsius)).contains("F")
            }
            return d.bool(forKey: "Fahrenheit")
        }
        set { d.set(newValue, forKey: "Fahrenheit"); NotificationCenter.default.post(name: Weather.changed, object: nil) }
    }

    var clock: ClockStyle {
        get { ClockStyle(rawValue: d.string(forKey: "Clock") ?? "") ?? .off }
        set { d.set(newValue.rawValue, forKey: "Clock"); post(Self.clockChanged) }
    }

    /// Settings › Screen › Fade the date, time and weather: they show with
    /// each new photo, then fade away after `cornerSeconds`. Off at first
    /// (they stay on).
    var cornerFade: Bool {
        get { d.bool(forKey: "CornerFade") }
        set { d.set(newValue, forKey: "CornerFade"); post(Self.clockChanged) }
    }

    /// The seconds they stay before fading: typed by the viewer, a whole
    /// number from 1 to 600, 10 at first.
    var cornerSeconds: Int {
        get { let v = d.integer(forKey: "CornerSeconds"); return v > 0 ? min(v, 600) : 10 }
        set { d.set(min(max(newValue, 1), 600), forKey: "CornerSeconds"); post(Self.clockChanged) }
    }

    /// The Pale Blue button in the menu bar (shown by the
    /// paleblue-idle helper, which re-reads this every few seconds).
    var menuBarIcon: Bool {
        get { d.object(forKey: "MenuBarIcon") == nil ? true : d.bool(forKey: "MenuBarIcon") }
        set { d.set(newValue, forKey: "MenuBarIcon"); d.synchronize() }
    }

    static let sleepChanged = Notification.Name("NatureFramesSleepChanged")

    /// Sleep overnight: a black screen between `sleepFrom` and `sleepUntil`.
    /// Also read by the paleblue-idle helper, which doesn't start the
    /// slideshow then.
    var sleepOn: Bool {
        get { d.bool(forKey: "SleepScheduleOn") }
        set { d.set(newValue, forKey: "SleepScheduleOn"); d.synchronize(); post(Self.sleepChanged) }
    }

    /// Minutes after midnight (10:00 PM at first).
    var sleepFrom: Int {
        get { d.object(forKey: "SleepFrom") == nil ? 22 * 60 : d.integer(forKey: "SleepFrom") }
        set { d.set(newValue, forKey: "SleepFrom"); d.synchronize(); post(Self.sleepChanged) }
    }

    /// Minutes after midnight (7:00 AM at first).
    var sleepUntil: Int {
        get { d.object(forKey: "SleepUntil") == nil ? 7 * 60 : d.integer(forKey: "SleepUntil") }
        set { d.set(newValue, forKey: "SleepUntil"); d.synchronize(); post(Self.sleepChanged) }
    }

    /// True during the sleep hours (when the schedule is on). The times
    /// may cross midnight (10 PM to 7 AM) or not (1 PM to 3 PM).
    func isSleepTime(_ date: Date = Date()) -> Bool {
        guard sleepOn else { return false }
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        let m = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        let from = sleepFrom, until = sleepUntil
        if from == until { return false }
        return from < until ? (m >= from && m < until) : (m >= from || m < until)
    }

    private func post(_ name: Notification.Name) {
        NotificationCenter.default.post(name: name, object: nil)
    }
}

enum Filters {
    private static let context = CIContext(options: [.cacheIntermediates: false])

    /// Returns `image` with `filter` applied (the original when .original).
    static func apply(_ filter: PhotoFilter, to image: CGImage) -> CGImage {
        guard filter != .original else { return image }
        let input = CIImage(cgImage: image)
        let extent = input.extent
        var out = input

        switch filter {
        case .original:
            break
        case .anselAdams:
            // Black and white through a "red filter": deep skies, bright
            // clouds and foliage, strong contrast, like a darkroom print.
            out = out.applyingFilter("CIColorMatrix", parameters: [
                "inputRVector": CIVector(x: 0.62, y: 0.33, z: 0.05, w: 0),
                "inputGVector": CIVector(x: 0.62, y: 0.33, z: 0.05, w: 0),
                "inputBVector": CIVector(x: 0.62, y: 0.33, z: 0.05, w: 0),
            ])
            out = out.applyingFilter("CIToneCurve", parameters: [
                "inputPoint0": CIVector(x: 0, y: 0),
                "inputPoint1": CIVector(x: 0.22, y: 0.12),
                "inputPoint2": CIVector(x: 0.5, y: 0.5),
                "inputPoint3": CIVector(x: 0.78, y: 0.88),
                "inputPoint4": CIVector(x: 1, y: 1),
            ])
            out = out.applyingFilter("CIColorControls", parameters: [kCIInputContrastKey: 1.12])
            out = vignette(out, extent, 0.45)
        case .sepia:
            out = out.applyingFilter("CISepiaTone", parameters: [kCIInputIntensityKey: 0.92])
            out = out.applyingFilter("CIColorControls", parameters: [kCIInputContrastKey: 1.08,
                                                                     kCIInputBrightnessKey: -0.02])
            out = vignette(out, extent, 0.55)
        case .moody:
            out = out.applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: 0.55,
                                                                     kCIInputContrastKey: 1.18,
                                                                     kCIInputBrightnessKey: -0.07])
            out = out.applyingFilter("CITemperatureAndTint", parameters: [
                "inputNeutral": CIVector(x: 6500, y: 0),
                "inputTargetNeutral": CIVector(x: 7600, y: 0),  // cooler
            ])
            out = vignette(out, extent, 0.8)
        case .fadedFilm:
            out = out.applyingFilter("CIPhotoEffectFade")
            out = out.applyingFilter("CITemperatureAndTint", parameters: [
                "inputNeutral": CIVector(x: 6500, y: 0),
                "inputTargetNeutral": CIVector(x: 5800, y: 0),  // a little warmer
            ])
        case .vintage:
            out = out.applyingFilter("CIPhotoEffectTransfer")
            out = vignette(out, extent, 0.6)
        }

        return context.createCGImage(out.cropped(to: extent), from: extent) ?? image
    }

    private static func vignette(_ img: CIImage, _ extent: CGRect, _ intensity: Double) -> CIImage {
        img.applyingFilter("CIVignetteEffect", parameters: [
            kCIInputCenterKey: CIVector(x: extent.midX, y: extent.midY),
            kCIInputRadiusKey: max(extent.width, extent.height) * 0.62,
            kCIInputIntensityKey: intensity,
            "inputFalloff": 0.65,
        ])
    }
}
