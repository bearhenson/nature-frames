// Weather in the corner: the temperature and sky now at a place the viewer
// typed in Settings, from Open-Meteo (open-meteo.com): free, no key, no
// account, and nothing to do with Unsplash's hourly limit. At most one
// request every 15 minutes (as often as Open-Meteo updates), kept between launches, and none while the
// slideshow sleeps. Weather data by Open-Meteo.com (CC BY 4.0).

import AppKit

final class Weather {
    static let shared = Weather()
    static let changed = Notification.Name("NatureFramesWeatherChanged")

    struct Place {
        let name: String        // "Portland, Oregon, United States"
        let latitude: Double
        let longitude: Double
    }

    struct Now {
        let celsius: Double
        let code: Int           // WMO weather code
        let isDay: Bool
        let fetched: Date
        let place: String       // which place it's for
    }

    private let d = UserDefaults.standard
    private let refreshEvery: TimeInterval = 15 * 60
    private var timer: Timer?
    private var fetching = false
    private(set) var now: Now?

    private init() {
        if let j = d.dictionary(forKey: "WeatherLast"), let c = j["celsius"] as? Double, let code = j["code"] as? Int,
           let day = j["isDay"] as? Bool, let t = j["fetched"] as? Double, let p = j["place"] as? String {
            now = Now(celsius: c, code: code, isDay: day, fetched: Date(timeIntervalSince1970: t), place: p)
        }
    }

    /// The place chosen in Settings, or nil when the weather is off.
    var place: Place? {
        get {
            guard let j = d.dictionary(forKey: "WeatherPlace"), let n = j["name"] as? String,
                  let lat = j["latitude"] as? Double, let lng = j["longitude"] as? Double else { return nil }
            return Place(name: n, latitude: lat, longitude: lng)
        }
        set {
            if let p = newValue {
                d.set(["name": p.name, "latitude": p.latitude, "longitude": p.longitude], forKey: "WeatherPlace")
            } else {
                d.removeObject(forKey: "WeatherPlace")
            }
            now = nil
            d.removeObject(forKey: "WeatherLast")
            post()
            refresh()
        }
    }

    /// The weather to show: for the chosen place, and no older than 2 hours.
    var current: Now? {
        guard let now, let place, now.place == place.name, Date().timeIntervalSince(now.fetched) < 2 * 3600 else { return nil }
        return now
    }

    /// Keeps the weather fresh while the slideshow runs.
    func start() {
        refresh()
        guard timer == nil else { return }
        let t = Timer(timeInterval: 5 * 60, repeats: true) { [weak self] _ in self?.refresh() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    /// Asks Open-Meteo for the weather now, unless the last answer is recent.
    func refresh() {
        guard let place, Settings.shared.weather != .off, !fetching, !Bedtime.shared.asleep else { return }
        if let c = current, Date().timeIntervalSince(c.fetched) < refreshEvery { return }
        var u = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        u.queryItems = [
            URLQueryItem(name: "latitude", value: String(format: "%.4f", place.latitude)),
            URLQueryItem(name: "longitude", value: String(format: "%.4f", place.longitude)),
            URLQueryItem(name: "current", value: "temperature_2m,weather_code,is_day"),
        ]
        guard let url = u.url else { return }
        fetching = true
        URLSession.shared.dataTask(with: url) { data, _, _ in
            let j = data.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any]
            let c = j?["current"] as? [String: Any]
            DispatchQueue.main.async {
                self.fetching = false
                guard let c, let temp = (c["temperature_2m"] as? NSNumber)?.doubleValue,
                      let code = (c["weather_code"] as? NSNumber)?.intValue else { return }
                let isDay = ((c["is_day"] as? NSNumber)?.intValue ?? 1) == 1
                let now = Now(celsius: temp, code: code, isDay: isDay, fetched: Date(), place: place.name)
                self.now = now
                self.d.set(["celsius": temp, "code": code, "isDay": isDay,
                            "fetched": now.fetched.timeIntervalSince1970, "place": place.name], forKey: "WeatherLast")
                self.post()
            }
        }.resume()
    }

    /// Finds a place by name with Open-Meteo's free geocoding ("Portland" or
    /// "Portland, Maine"; the part after a comma picks among places of that name).
    static func find(_ text: String, done: @escaping (Place?) -> Void) {
        let parts = text.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        guard let name = parts.first else { return done(nil) }
        let hint = parts.dropFirst().joined(separator: " ").lowercased()
        var u = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")!
        u.queryItems = [URLQueryItem(name: "name", value: name), URLQueryItem(name: "count", value: "10"),
                        URLQueryItem(name: "language", value: "en"), URLQueryItem(name: "format", value: "json")]
        guard let url = u.url else { return done(nil) }
        URLSession.shared.dataTask(with: url) { data, _, _ in
            let j = data.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any]
            let results = j?["results"] as? [[String: Any]] ?? []
            func words(_ r: [String: Any]) -> String {
                ["admin1", "admin2", "country", "country_code"].compactMap { r[$0] as? String }.joined(separator: " ").lowercased()
            }
            // With a hint ("Maine", "UK"), the first place whose region or country matches it.
            let pick = hint.isEmpty ? results.first
                : results.first { r in hint.split(separator: " ").allSatisfy { words(r).contains($0) } }
            var place: Place?
            if let r = pick, let lat = (r["latitude"] as? NSNumber)?.doubleValue,
               let lng = (r["longitude"] as? NSNumber)?.doubleValue, let n = r["name"] as? String {
                var label = [n]
                if let a = r["admin1"] as? String, a != n { label.append(a) }
                if let c = r["country"] as? String { label.append(c) }
                place = Place(name: label.joined(separator: ", "), latitude: lat, longitude: lng)
            }
            DispatchQueue.main.async { done(place) }
        }.resume()
    }

    /// Opens Apple's Weather app at the place. `weather://` isn't documented
    /// by Apple, but the Weather app handles it: only lat and lng choose the
    /// place; city is just the name shown.
    static func appURL(_ place: Place) -> URL? {
        var u = URLComponents()
        u.scheme = "weather"
        u.host = ""
        u.queryItems = [
            URLQueryItem(name: "city", value: place.name.components(separatedBy: ",").first),
            URLQueryItem(name: "lat", value: String(format: "%.4f", place.latitude)),
            URLQueryItem(name: "lng", value: String(format: "%.4f", place.longitude)),
        ]
        return u.url
    }

    // MARK: Showing it

    /// "48°F" or "9°C", as chosen in Settings (or by clicking the weather).
    static func temperature(_ celsius: Double) -> String {
        let f = Settings.shared.fahrenheit
        let value = f ? celsius * 9 / 5 + 32 : celsius
        var n = Int(value.rounded())
        if n == 0 { n = 0 }  // no "-0"
        return "\(n)°\(f ? "F" : "C")"
    }

    /// An SF Symbol and a few words for a WMO weather code.
    static func describe(_ code: Int, isDay: Bool) -> (symbol: String, words: String) {
        switch code {
        case 0: return (isDay ? "sun.max" : "moon.stars", "Clear")
        case 1: return (isDay ? "sun.max" : "moon.stars", "Mostly clear")
        case 2: return (isDay ? "cloud.sun" : "cloud.moon", "Partly cloudy")
        case 3: return ("cloud", "Cloudy")
        case 45, 48: return ("cloud.fog", "Fog")
        case 51, 53, 55: return ("cloud.drizzle", "Drizzle")
        case 56, 57, 66, 67: return ("cloud.sleet", "Freezing rain")
        case 61, 63: return ("cloud.rain", "Rain")
        case 65: return ("cloud.heavyrain", "Heavy rain")
        case 71, 73, 75, 77: return ("cloud.snow", "Snow")
        case 80, 81: return (isDay ? "cloud.sun.rain" : "cloud.moon.rain", "Showers")
        case 82: return ("cloud.heavyrain", "Heavy showers")
        case 85, 86: return ("cloud.snow", "Snow showers")
        case 95: return ("cloud.bolt.rain", "Thunderstorm")
        case 96, 99: return ("cloud.bolt.rain", "Thunderstorm, hail")
        default: return ("thermometer.medium", "")
        }
    }

    private func post() { NotificationCenter.default.post(name: Self.changed, object: nil) }
}
