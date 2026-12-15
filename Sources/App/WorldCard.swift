// "Where in the world": for a photo with a map position, a small satellite
// map with a pin, and the local time there. The map is an Apple Maps
// snapshot; the time zone comes from the Mac's own time zone table (the
// nearest zone), so neither costs Unsplash requests.

import AppKit
import CoreLocation
import MapKit

enum WorldCard {
    // MARK: Local time

    private struct Zone { let country: String; let id: String; let lat: Double; let lng: Double }

    /// The zones in the Mac's tz table, each with its main city's position.
    private static let zones: [Zone] = {
        guard let text = try? String(contentsOfFile: "/usr/share/zoneinfo/zone.tab", encoding: .utf8) else { return [] }
        return text.split(separator: "\n").compactMap { line in
            guard !line.hasPrefix("#") else { return nil }
            let f = line.split(separator: "\t")
            guard f.count >= 3, let (lat, lng) = parse(String(f[1])) else { return nil }
            return Zone(country: String(f[0]), id: String(f[2]), lat: lat, lng: lng)
        }
    }()

    /// "+4230+00131" or "+423000+0013100" -> (42.5, 1.52)
    private static func parse(_ s: String) -> (Double, Double)? {
        let chars = Array(s)
        guard let split = chars.dropFirst().firstIndex(where: { $0 == "+" || $0 == "-" }) else { return nil }
        func value(_ part: ArraySlice<Character>, degreeDigits: Int) -> Double? {
            guard let sign = part.first else { return nil }
            let digits = Array(part.dropFirst())
            guard digits.count >= degreeDigits + 2, let d = Double(String(digits[0..<degreeDigits])),
                  let m = Double(String(digits[degreeDigits..<degreeDigits + 2])) else { return nil }
            let sec = digits.count >= degreeDigits + 4 ? Double(String(digits[(degreeDigits + 2)..<(degreeDigits + 4)])) ?? 0 : 0
            return (sign == "-" ? -1 : 1) * (d + m / 60 + sec / 3600)
        }
        guard let lat = value(chars[0..<split], degreeDigits: 2),
              let lng = value(chars[split...], degreeDigits: 3) else { return nil }
        return (lat, lng)
    }

    /// "India" -> "IN", from the country names in English.
    private static func regionCode(_ country: String) -> String? {
        let english = Locale(identifier: "en_US")
        let wanted = country.lowercased()
        if wanted == "usa" || wanted == "united states of america" || wanted == "us" { return "US" }
        if wanted == "uk" || wanted == "england" || wanted == "scotland" || wanted == "wales" { return "GB" }
        return Locale.Region.isoRegions.first {
            english.localizedString(forRegionCode: $0.identifier)?.lowercased() == wanted
        }?.identifier
    }

    /// The time zone of the nearest zone city, within the photo's country
    /// when it's known: right almost everywhere, though it can be an hour
    /// out near some borders inside large countries.
    static func timeZone(latitude: Double, longitude: Double, country: String? = nil) -> TimeZone? {
        func distance(_ z: Zone) -> Double {
            let p1 = latitude * .pi / 180, p2 = z.lat * .pi / 180
            let dl = (z.lng - longitude) * .pi / 180
            return acos(max(-1, min(1, sin(p1) * sin(p2) + cos(p1) * cos(p2) * cos(dl))))
        }
        let code = country.flatMap(regionCode)
        let inCountry = zones.filter { $0.country == code }
        return (inCountry.isEmpty ? zones : inCountry).min { distance($0) < distance($1) }
            .flatMap { TimeZone(identifier: $0.id) }
    }

    // Apple's geocoder knows the exact zone (the table can be an hour out
    // near borders). It asks apps to go easy, so at most one lookup every
    // 15 seconds, each place once; otherwise the table's answer stands.
    private static var exact: [String: TimeZone] = [:]
    private static var lastLookup = Date.distantPast
    private static let geocoder = CLGeocoder()

    private static func key(_ lat: Double, _ lng: Double) -> String { String(format: "%.2f,%.2f", lat, lng) }

    /// The exact zone, if already looked up.
    static func knownZone(latitude: Double, longitude: Double) -> TimeZone? { exact[key(latitude, longitude)] }

    /// Looks up the exact zone when allowed; `done` runs on the main thread
    /// only if one was found.
    static func lookUpZone(latitude: Double, longitude: Double, done: @escaping (TimeZone) -> Void) {
        let k = key(latitude, longitude)
        guard exact[k] == nil, Date().timeIntervalSince(lastLookup) > 15, !geocoder.isGeocoding else { return }
        lastLookup = Date()
        geocoder.reverseGeocodeLocation(CLLocation(latitude: latitude, longitude: longitude)) { marks, _ in
            guard let zone = marks?.first?.timeZone else { return }
            DispatchQueue.main.async { exact[k] = zone; done(zone) }
        }
    }

    /// "4:12 PM there · 9 hours ahead", "same time as here"
    static func localTime(latitude: Double, longitude: Double, country: String? = nil, now: Date = Date()) -> String? {
        guard let zone = knownZone(latitude: latitude, longitude: longitude)
                ?? timeZone(latitude: latitude, longitude: longitude, country: country) else { return nil }
        return localTime(in: zone, now: now)
    }

    static func localTime(in zone: TimeZone, now: Date = Date()) -> String {
        let f = DateFormatter()
        f.timeStyle = .short
        f.timeZone = zone
        let time = f.string(from: now)
        let diff = zone.secondsFromGMT(for: now) - TimeZone.current.secondsFromGMT(for: now)
        if diff == 0 { return "\(time) there · same time as here" }
        let hours = Double(abs(diff)) / 3600
        let amount = hours == hours.rounded()
            ? (Int(hours) == 1 ? "1 hour" : "\(Int(hours)) hours")
            : String(format: "%.1f hours", hours).replacingOccurrences(of: ".5 hours", with: "½ hours")
        return "\(time) there · \(amount) \(diff > 0 ? "ahead" : "behind")"
    }

    // MARK: Place names

    /// Places found by name, for photos whose photographer named the place
    /// but Unsplash has no coordinates for it (Unsplash sends 0,0 or none
    /// for many). nil means "looked, not found", so no name is asked twice.
    private static var found: [String: CLLocationCoordinate2D?] = [:]
    private static let nameGeocoder = CLGeocoder()
    private static var lastNameLookup = Date.distantPast

    /// Finds a place name on the map with Apple's geocoder (free, no
    /// Unsplash requests), at most once every 3 seconds. Calls `done` on the
    /// main thread only when the place was found.
    static func coordinates(for name: String, done: @escaping (CLLocationCoordinate2D) -> Void) {
        if let known = found[name] {
            if let c = known { done(c) }
            return
        }
        guard Date().timeIntervalSince(lastNameLookup) > 3, !nameGeocoder.isGeocoding else { return }
        lastNameLookup = Date()
        nameGeocoder.geocodeAddressString(name) { marks, error in
            let c = marks?.first?.location?.coordinate
            DispatchQueue.main.async {
                // A network failure isn't "not found": try again another time.
                if c == nil, let error = error as? CLError, error.code == .network { return }
                found[name] = c
                if let c { done(c) }
            }
        }
    }

    // MARK: Map

    private static let maps = NSCache<NSString, NSImage>()

    /// A small satellite map, zoomed out to show the region, with a pin.
    /// Calls `done` on the main thread (nil if it couldn't be made).
    static func map(latitude: Double, longitude: Double, size: CGSize, scale: CGFloat,
                    done: @escaping (NSImage?) -> Void) {
        let key = String(format: "%.3f,%.3f,%.0f", latitude, longitude, size.width) as NSString
        if let cached = maps.object(forKey: key) { return done(cached) }
        let center = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        let options = MKMapSnapshotter.Options()
        options.region = MKCoordinateRegion(center: center, span: MKCoordinateSpan(latitudeDelta: 28, longitudeDelta: 40))
        options.size = size
        options.mapType = .satellite
        options.appearance = NSAppearance(named: .darkAqua)
        MKMapSnapshotter(options: options).start(with: .global(qos: .utility)) { snapshot, _ in
            guard let snapshot else { return DispatchQueue.main.async { done(nil) } }
            let image = NSImage(size: size)
            image.lockFocus()
            snapshot.image.draw(in: CGRect(origin: .zero, size: size))
            // The pin: a white dot with a soft ring, at the spot.
            let p = snapshot.point(for: center)
            let ring = NSBezierPath(ovalIn: CGRect(x: p.x - 9, y: p.y - 9, width: 18, height: 18))
            NSColor.white.withAlphaComponent(0.3).setFill()
            ring.fill()
            let dot = NSBezierPath(ovalIn: CGRect(x: p.x - 4.5, y: p.y - 4.5, width: 9, height: 9))
            NSColor.white.setFill()
            dot.fill()
            NSColor.black.withAlphaComponent(0.4).setStroke()
            dot.lineWidth = 1
            dot.stroke()
            image.unlockFocus()
            DispatchQueue.main.async {
                maps.setObject(image, forKey: key)
                done(image)
            }
        }
        _ = scale
    }
}
