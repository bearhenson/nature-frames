// paleblue-idle: runs in the background (as a LaunchAgent) and opens
// Pale Blue.app once the Mac has been idle long enough. It also puts a
// small Pale Blue button in the menu bar (unless turned off in
// Settings, "MenuBarIcon"), with Start Slideshow and Settings.
//
// Usage: paleblue-idle /path/to/Nature\ Frames.app [IDLE_SECONDS]
//
// The idle time comes from the app's settings ("IdleSeconds" in the
// local.natureframes preferences, set in the app's Settings panel), read
// fresh every few seconds. IDLE_SECONDS is used only if that isn't set.
// 0 means never start automatically.
//
// It does not start the slideshow during the sleep hours (Settings › Sleep
// overnight), when the screen is locked or asleep,
// while the system screen saver is running, or while another app is keeping
// the display awake (for example a video that is playing).

import AppKit
import CoreGraphics
import IOKit.pwr_mgt

let args = CommandLine.arguments
guard args.count >= 2 else {
    FileHandle.standardError.write("usage: paleblue-idle APP_PATH [IDLE_SECONDS]\n".data(using: .utf8)!)
    exit(2)
}
let appURL = URL(fileURLWithPath: args[1])
let fallbackIdleSeconds = args.count >= 3 ? (Double(args[2]) ?? 90) : 90
let appBundleID = Bundle(url: appURL)?.bundleIdentifier ?? "local.natureframes"

var fired = false

/// The idle time chosen in Settings, re-read so changes apply without a restart.
@Sendable func idleSeconds() -> Double {
    let domain = "local.natureframes" as CFString
    CFPreferencesAppSynchronize(domain)
    if let n = CFPreferencesCopyAppValue("IdleSeconds" as CFString, domain) as? NSNumber {
        return n.doubleValue
    }
    return fallbackIdleSeconds
}

/// True during the sleep hours chosen in Settings (as in the app's
/// `Settings.isSleepTime`).
@Sendable func isSleepTime() -> Bool {
    let domain = "local.natureframes" as CFString
    func value(_ key: String) -> Int? { (CFPreferencesCopyAppValue(key as CFString, domain) as? NSNumber)?.intValue }
    guard value("SleepScheduleOn") == 1 else { return false }
    let from = value("SleepFrom") ?? 22 * 60, until = value("SleepUntil") ?? 7 * 60
    let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
    let m = (c.hour ?? 0) * 60 + (c.minute ?? 0)
    if from == until { return false }
    return from < until ? (m >= from && m < until) : (m >= from || m < until)
}

@Sendable func secondsIdle() -> Double {
    let anyEvent = CGEventType(rawValue: ~0)!
    return CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: anyEvent)
}

@Sendable func screenLocked() -> Bool {
    guard let d = CGSessionCopyCurrentDictionary() as? [String: Any] else { return false }
    return (d["CGSSessionScreenIsLocked"] as? Bool) == true || (d["kCGSSessionOnConsoleKey"] as? Bool) == false
}

@Sendable func someoneKeepsDisplayAwake() -> Bool {
    var status: Unmanaged<CFDictionary>?
    guard IOPMCopyAssertionsStatus(&status) == kIOReturnSuccess,
          let dict = status?.takeRetainedValue() as? [String: Int] else { return false }
    return (dict["PreventUserIdleDisplaySleep"] ?? 0) > 0
}

@Sendable func isRunning(_ bundleID: String) -> Bool {
    // Never count this helper itself (it has its own ID, local.natureframes.idle).
    NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
        .contains { $0.processIdentifier != getpid() }
}

/// Opens the slideshow now. `--now` shows photos even during the sleep
/// hours; `--settings` also opens Settings.
@Sendable func openApp(_ arguments: [String]) {
    guard !isRunning(appBundleID) else { return }
    let cfg = NSWorkspace.OpenConfiguration()
    cfg.activates = true
    cfg.arguments = arguments
    NSWorkspace.shared.openApplication(at: appURL, configuration: cfg) { _, error in
        if let error { FileHandle.standardError.write("open failed: \(error)\n".data(using: .utf8)!) }
    }
}

func tick() {
    let wait = idleSeconds()
    guard wait > 0 else { fired = false; return }  // "Never"
    let idle = secondsIdle()
    if idle < wait {
        fired = false
        return
    }
    guard !fired else { return }
    if isSleepTime() { return }
    if screenLocked() || CGDisplayIsAsleep(CGMainDisplayID()) != 0 { return }
    if isRunning("com.apple.ScreenSaver.Engine") || isRunning(appBundleID) { fired = true; return }
    if someoneKeepsDisplayAwake() { return }
    fired = true
    openApp([])
}

// MARK: - Menu-bar button

final class MenuBar: NSObject, NSMenuDelegate {
    /// The Pale Blue mark, drawn for the menu bar: a ring, a faint beam of
    /// sunlight and the pale blue dot. A template image, so macOS tints it
    /// to match the menu bar in light and dark mode.
    static func markImage() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { r in
            NSColor.black.setStroke()
            let ring = NSBezierPath(ovalIn: r.insetBy(dx: 1.6, dy: 1.6))
            ring.lineWidth = 1.4
            ring.stroke()
            let beam = NSBezierPath()
            beam.move(to: NSPoint(x: 4.2, y: 7.3))
            beam.line(to: NSPoint(x: 13.8, y: 10.6))
            beam.lineWidth = 1.1
            beam.lineCapStyle = .round
            NSColor.black.withAlphaComponent(0.45).setStroke()
            beam.stroke()
            NSColor.black.setFill()
            NSBezierPath(ovalIn: NSRect(x: 9.0, y: 8.0, width: 3.8, height: 3.8)).fill()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Pale Blue"
        return image
    }

    private var item: NSStatusItem?
    private let status = NSMenuItem(title: "", action: nil, keyEquivalent: "")

    /// Shows or removes the button, as chosen in Settings (on at first).
    func update() {
        let domain = "local.natureframes" as CFString
        let wanted = (CFPreferencesCopyAppValue("MenuBarIcon" as CFString, domain) as? NSNumber)?.boolValue ?? true
        if wanted && item == nil {
            let i = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            i.button?.image = MenuBar.markImage()
            i.button?.toolTip = "Pale Blue"
            let menu = NSMenu()
            menu.delegate = self
            menu.addItem(withTitle: "Start Slideshow", action: #selector(start), keyEquivalent: "").target = self
            menu.addItem(withTitle: "Settings…", action: #selector(settings), keyEquivalent: "").target = self
            menu.addItem(.separator())
            status.isEnabled = false
            menu.addItem(status)
            menu.addItem(.separator())
            menu.addItem(withTitle: "Hide This Button", action: #selector(hideButton), keyEquivalent: "").target = self
            i.menu = menu
            item = i
        } else if !wanted, let i = item {
            NSStatusBar.system.removeStatusItem(i)
            item = nil
        }
    }

    /// A line on when the slideshow starts by itself.
    func menuNeedsUpdate(_ menu: NSMenu) {
        let wait = idleSeconds()
        var text: String
        if wait <= 0 {
            text = "Doesn't start by itself (see Settings)"
        } else {
            let minutes = wait / 60
            let time = minutes < 1 ? "\(Int(wait)) seconds"
                : minutes == 1 ? "1 minute"
                : minutes.truncatingRemainder(dividingBy: 1) == 0.5 ? "\(Int(minutes))½ minutes"
                : "\(Int(minutes.rounded())) minutes"
            text = "Starts by itself after \(time) idle"
        }
        if isSleepTime() { text = "Sleeping overnight: won't start by itself" }
        status.title = text
    }

    @objc private func start() { openApp(["--now"]) }
    @objc private func settings() { openApp(["--now", "--settings"]) }

    @objc private func hideButton() {
        let domain = "local.natureframes" as CFString
        CFPreferencesSetAppValue("MenuBarIcon" as CFString, kCFBooleanFalse, domain)
        CFPreferencesAppSynchronize(domain)
        update()
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let menuBar = MenuBar()
menuBar.update()

let timer = Timer(timeInterval: 5, repeats: true) { _ in
    tick()
    menuBar.update()   // follows the Settings checkbox within a few seconds
}
RunLoop.main.add(timer, forMode: .common)
app.run()
