// Pale Blue.app: a full-screen, clickable slideshow of photos streamed from Unsplash.
// Move the mouse to reveal links; click one to open Unsplash in the default
// browser. ← and → go to the previous and next photo; Esc closes.

import AppKit
import IOKit.pwr_mgt

final class SlideWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var windows: [NSWindow] = []
    private var views: [SlideshowView] = []
    private var assertion: IOPMAssertionID = 0
    private var closing = false
    private let started = Date()
    private var handOverWork: DispatchWorkItem?

    func applicationDidFinishLaunching(_ note: Notification) {
        // The sleep schedule. A start from the menu-bar button (--now) shows
        // photos even during the sleep hours.
        Bedtime.shared.start(awake: CommandLine.arguments.contains("--now"))
        Weather.shared.start()   // only when a place is set in Settings
        ZenAudio.shared.update() // the Zen sound, when Zen mode has one
        // While macOS asks (once) whether Pale Blue may control Spotify,
        // the slideshow steps down a level so the question shows on top.
        Spotify.shared.onAsking = { [weak self] asking in
            guard let self else { return }
            self.windows.forEach { $0.level = asking ? .normal : .screenSaver }
            if !asking {
                NSApp.activate(ignoringOtherApps: true)
                self.windows.first?.makeKeyAndOrderFront(nil)
            }
        }
        // One feed for all screens, so each screen shows a different photo.
        let feed = Feed()

        for screen in NSScreen.screens {
            let w = SlideWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
            w.setFrame(screen.frame, display: false)
            w.level = .screenSaver
            w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
            w.backgroundColor = .black
            w.isOpaque = true
            w.hasShadow = false
            w.acceptsMouseMovedEvents = true
            w.isReleasedWhenClosed = false

            let v = SlideshowView(frame: NSRect(origin: .zero, size: screen.frame.size), feed: feed)
            v.onDismiss = { [weak self] in self?.close() }
            v.onOpen = { [weak self] url in self?.open(url) }
            w.contentView = v
            w.makeKeyAndOrderFront(nil)
            w.makeFirstResponder(v)
            windows.append(w)
            views.append(v)
        }
        // ← can go back through the photos shown last time, on the main display.
        views.first?.restoreHistory()
        if Settings.shared.spanDisplays && views.count > 1 {
            // One photo across every display: the main display leads.
            let union = NSScreen.screens.map(\.frame).reduce(NSRect.null) { $0.union($1) }
            for (screen, v) in zip(NSScreen.screens, views) {
                v.panoramaSize = union.size
                v.panorama = screen.frame.offsetBy(dx: -union.minX, dy: -union.minY)
            }
            views[0].lead(Array(views.dropFirst()))
            views.forEach { $0.start() }
        } else {
            // Stagger screens so they don't change photos in lockstep.
            for (i, v) in views.enumerated() {
                DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 1.5) { v.start() }
            }
        }

        NSApp.activate(ignoringOtherApps: true)
        NSApp.presentationOptions = [.hideDock, .hideMenuBar]
        Spotify.shared.update()  // a Spotify playlist, when one is chosen
        NSCursor.setHiddenUntilMouseMoves(true)
        keepDisplayAwake()
        NotificationCenter.default.addObserver(forName: Settings.playChanged, object: nil, queue: .main) {
            [weak self] _ in self?.keepDisplayAwake()
        }

        // Get out of the way when the Mac locks, sleeps or starts its own screen saver.
        let dnc = DistributedNotificationCenter.default()
        for name in ["com.apple.screenIsLocked", "com.apple.screensaver.didstart"] {
            dnc.addObserver(self, selector: #selector(systemTookOver), name: .init(name), object: nil)
        }
        let wnc = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.screensDidSleepNotification, NSWorkspace.willSleepNotification,
                     NSWorkspace.sessionDidResignActiveNotification] {
            wnc.addObserver(self, selector: #selector(systemTookOver), name: name, object: nil)
        }
    }

    /// Keeps the Mac's screen saver and display sleep away while the
    /// slideshow plays, for the "Play for" time chosen in Settings (counted
    /// from when the slideshow started). After that, the Mac's own screen
    /// saver or display sleep takes over, and the app quits when it does.
    /// Called again whenever the setting changes.
    private func keepDisplayAwake() {
        handOverWork?.cancel()
        let minutes = Settings.shared.playMinutes
        let left = minutes == 0 ? .infinity : minutes * 60 - Date().timeIntervalSince(started)
        guard left > 0 else { return releaseAssertion() }
        if assertion == 0 {
            IOPMAssertionCreateWithName(kIOPMAssertPreventUserIdleDisplaySleep as CFString,
                                        IOPMAssertionLevel(kIOPMAssertionLevelOn),
                                        "Pale Blue slideshow" as CFString, &assertion)
        }
        guard left.isFinite else { return }  // "Until I press Esc"
        let w = DispatchWorkItem { [weak self] in self?.releaseAssertion() }
        handOverWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + left, execute: w)
    }

    private func releaseAssertion() {
        if assertion != 0 { IOPMAssertionRelease(assertion); assertion = 0 }
    }

    @objc private func systemTookOver() { NSApp.terminate(nil) }

    private func open(_ url: URL) {
        guard !closing else { return }
        closing = true
        ZenAudio.shared.stop(fade: 0.3)
        Spotify.shared.stop()
        views.forEach { $0.stop() }
        windows.forEach { $0.orderOut(nil) }
        NSApp.presentationOptions = []
        NSWorkspace.shared.open(url)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { NSApp.terminate(nil) }
    }

    private func close() {
        guard !closing else { return }
        closing = true
        ZenAudio.shared.stop(fade: 0.4)
        Spotify.shared.stop()
        views.forEach { $0.stop() }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.4
            windows.forEach { $0.animator().alphaValue = 0 }
        }, completionHandler: { NSApp.terminate(nil) })
    }

    func applicationWillTerminate(_ note: Notification) {
        Spotify.shared.stop()   // when the Mac's screen saver, lock or sleep takes over
        PhotoHistory.shared.flush()  // the ← history, for next time
        releaseAssertion()
        NSApp.presentationOptions = []
    }
}

Rebrand.migrateFolders()   // before anything reads its folders

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
