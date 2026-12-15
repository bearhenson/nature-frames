// Music from Spotify (Settings › Play music from Spotify): a Spotify playlist plays while the
// slideshow does, one for the usual photos and another for Zen mode, with
// shuffle if you like. It works the Spotify app on this Mac (AppleScript,
// through /usr/bin/osascript), not Spotify's Web API, so it works with a free
// Spotify account and needs no Spotify login or key here. The first time,
// macOS asks to let Nature Frames control Spotify.
//
// It never interrupts music you were already playing when the slideshow
// started, and it pauses only what it started.

import AppKit
import CoreServices

enum SpotifyLink {
    /// The Spotify URI ("spotify:playlist:<id>") for a pasted link:
    /// https://open.spotify.com/playlist/<id>?si=…, open.spotify.com/intl-fr/playlist/<id>,
    /// spotify:playlist:<id>, or the same for an album. Nil if it isn't one.
    static func uri(from text: String) -> String? {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let re = try? NSRegularExpression(pattern: "(?:spotify\\.com/(?:[a-z-]+/)?|spotify:)(playlist|album)[/:]([A-Za-z0-9]{22})"),
              let m = re.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)),
              let kind = Range(m.range(at: 1), in: t), let id = Range(m.range(at: 2), in: t)
        else { return nil }
        return "spotify:\(t[kind]):\(t[id])"
    }

    /// The web link for a URI, to show in Settings.
    static func web(_ uri: String) -> String {
        let parts = uri.split(separator: ":")
        guard parts.count == 3 else { return uri }
        return "https://open.spotify.com/\(parts[1])/\(parts[2])"
    }
}

final class Spotify {
    static let shared = Spotify()
    static let changed = Notification.Name("NatureFramesSpotifyChanged")
    static let bundleID = "com.spotify.client"

    /// A line for Settings when something stops it playing, such as Spotify
    /// not being installed or macOS not allowing the control. Nil when fine.
    private(set) var problem: String?

    /// The playlist this slideshow started (nil: nothing of ours is playing).
    private var current: String?
    /// Music of yours was already playing at the start, so it's left alone
    /// until you change the music in Settings.
    private var leaveAlone = false
    private let queue = DispatchQueue(label: "local.natureframes.spotify")

    private init() {
        let nc = NotificationCenter.default
        nc.addObserver(forName: Self.changed, object: nil, queue: .main) { [weak self] _ in self?.update(chosen: true) }
        nc.addObserver(forName: Zen.changed, object: nil, queue: .main) { [weak self] _ in self?.update() }
        nc.addObserver(forName: Bedtime.changed, object: nil, queue: .main) { [weak self] _ in self?.update() }
    }

    static var installed: Bool {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) != nil
    }

    private var running: Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: Self.bundleID).isEmpty
    }

    /// The playlist that should be playing now: Zen mode's or the usual one,
    /// and none during the sleep hours.
    private var wanted: String? {
        let s = Settings.shared
        guard s.spotifyOn, !Bedtime.shared.asleep else { return nil }
        let uri = s.zenMode ? s.spotifyZenPlaylist : s.spotifyPlaylist
        return uri.isEmpty ? nil : uri
    }

    /// Starts, switches or pauses the music to match Settings. `chosen`: a
    /// change made in Settings, which takes over even from music of yours.
    func update(chosen: Bool = false) {
        let want = wanted
        if chosen { leaveAlone = false }
        guard want != current, !leaveAlone else { return }
        guard let want else {
            current = nil
            pauseNow()
            return
        }
        guard Self.installed else { return report("Spotify isn't installed on this Mac") }
        let checkFirst = current == nil && !chosen
        current = want
        let shuffle = Settings.shared.spotifyShuffle
        let wasRunning = running
        queue.async { [weak self] in
            guard let self else { return }
            if !wasRunning {
                guard self.launch() else { return self.report("Spotify didn't open") }
            }
            guard self.allowed() else {
                DispatchQueue.main.async { if self.current == want { self.current = nil } }
                return self.report("Allow Nature Frames to control Spotify: System Settings › Privacy & Security › Automation")
            }
            if wasRunning, checkFirst, self.run(Self.stateScript)?.hasPrefix("playing") == true {
                // Your own music is playing: leave it be.
                return DispatchQueue.main.async { self.leaveAlone = true; self.current = nil }
            }
            let result = self.run(Self.playScript, args: [want, shuffle ? "1" : "0"])
            DispatchQueue.main.async {
                guard self.current == want else { return }
                if result == nil { self.current = nil }
                self.report(result == nil ? self.lastError : nil)
            }
        }
    }

    /// Pauses the music the slideshow started, before it closes. Waits for
    /// it (a moment), so it happens before the app quits.
    func stop() {
        guard current != nil else { return }
        current = nil
        guard running else { return }
        _ = run(Self.pauseScript)
    }

    /// Shuffle switched in Settings: tell Spotify now, if ours is playing.
    func applyShuffle() {
        guard current != nil, running else { return }
        let on = Settings.shared.spotifyShuffle
        queue.async { [weak self] in
            _ = self?.run("tell application id \"com.spotify.client\" to set shuffling to \(on)")
        }
    }

    private func pauseNow() {
        guard running else { return }
        queue.async { [weak self] in _ = self?.run(Self.pauseScript) }
    }

    /// Called with true while macOS asks whether Nature Frames may control
    /// Spotify (the first time), and false after: the slideshow steps back
    /// meanwhile so the question isn't hidden behind the photos.
    var onAsking: ((Bool) -> Void)?

    /// Whether macOS lets Nature Frames control Spotify, asking the first
    /// time. Spotify must be open. Waits for the answer.
    private func allowed() -> Bool {
        let target = NSAppleEventDescriptor(bundleIdentifier: Self.bundleID)
        guard let desc = target.aeDesc else { return false }
        var status = AEDeterminePermissionToAutomateTarget(desc, typeWildCard, typeWildCard, false)
        if status == OSStatus(errAEEventWouldRequireUserConsent) {
            DispatchQueue.main.sync { onAsking?(true) }
            status = AEDeterminePermissionToAutomateTarget(desc, typeWildCard, typeWildCard, true)
            DispatchQueue.main.async { self.onAsking?(false) }
        }
        return status == noErr
    }

    /// Opens Spotify hidden, in the background, and waits until it answers.
    private func launch() -> Bool {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: Self.bundleID) else { return false }
        let config = NSWorkspace.OpenConfiguration()
        config.activates = false
        config.hides = true
        let opened = DispatchSemaphore(value: 0)
        NSWorkspace.shared.openApplication(at: url, configuration: config) { _, _ in opened.signal() }
        _ = opened.wait(timeout: .now() + 15)
        // Spotify takes a few seconds before it can play.
        // (Asked without a question, so nothing pops up yet.)
        guard let desc = NSAppleEventDescriptor(bundleIdentifier: Self.bundleID).aeDesc else { return false }
        for _ in 0..<20 {
            Thread.sleep(forTimeInterval: 1)
            if AEDeterminePermissionToAutomateTarget(desc, typeWildCard, typeWildCard, false) != OSStatus(procNotFound) {
                Thread.sleep(forTimeInterval: 2)
                // Keep the keyboard (Esc, arrows) with the slideshow.
                DispatchQueue.main.async { NSApp.activate(ignoringOtherApps: true) }
                return true
            }
        }
        return false
    }

    private func report(_ text: String?) {
        let post = { [weak self] in
            guard let self, self.problem != text else { return }
            self.problem = text
            NotificationCenter.default.post(name: Self.status, object: nil)
        }
        Thread.isMainThread ? post() : DispatchQueue.main.async(execute: post)
    }
    static let status = Notification.Name("NatureFramesSpotifyStatus")

    // MARK: AppleScript

    private var lastError: String?

    /// Runs a script with osascript; its output, or nil if it failed.
    private func run(_ script: String, args: [String] = []) -> String? {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        p.arguments = script.split(separator: "\n").flatMap { ["-e", String($0)] } + args
        let out = Pipe(), err = Pipe()
        p.standardOutput = out
        p.standardError = err
        do { try p.run() } catch { lastError = "Couldn't reach Spotify"; return nil }
        p.waitUntilExit()
        let text = String(data: out.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        guard p.terminationStatus == 0 else {
            let e = String(data: err.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
            lastError = e.contains("-1743") || e.contains("Not authorized")
                ? "Allow Nature Frames to control Spotify: System Settings › Privacy & Security › Automation"
                : "Spotify didn't play that playlist"
            return nil
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static let stateScript = """
    tell application id "com.spotify.client" to return player state as text
    """

    private static let pauseScript = """
    tell application id "com.spotify.client" to pause
    """

    /// Plays the playlist (argument 1); argument 2 is "1" for shuffle.
    /// Spotify always starts a playlist at its first song, so with shuffle
    /// on it skips once to land on a random one.
    private static let playScript = """
    on run argv
    set u to item 1 of argv
    set mix to (item 2 of argv) is "1"
    tell application id "com.spotify.client"
    set shuffling to mix
    play track u
    if mix then
    delay 1
    set shuffling to true
    next track
    end if
    end tell
    return "ok"
    end run
    """
}
