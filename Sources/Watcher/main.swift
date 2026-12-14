// natureframes-idle: runs in the background (as a LaunchAgent) and opens
// Nature Frames.app once the Mac has been idle long enough.
//
// Usage: natureframes-idle /path/to/Nature\ Frames.app [IDLE_SECONDS]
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
    FileHandle.standardError.write("usage: natureframes-idle APP_PATH [IDLE_SECONDS]\n".data(using: .utf8)!)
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
    !NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty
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
    let cfg = NSWorkspace.OpenConfiguration()
    cfg.activates = true
    NSWorkspace.shared.openApplication(at: appURL, configuration: cfg) { _, error in
        if let error { FileHandle.standardError.write("open failed: \(error)\n".data(using: .utf8)!) }
    }
}

let timer = Timer(timeInterval: 5, repeats: true) { _ in tick() }
RunLoop.main.add(timer, forMode: .common)
RunLoop.main.run()
