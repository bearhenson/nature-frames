// Nature Frames.saver: the same slideshow as a classic macOS screen saver.
// Screen savers end on any mouse or keyboard input, so links are shown as
// text plus a QR code for the photo's Unsplash page instead of buttons.

import AppKit
import ScreenSaver

@objc(NatureFramesSaverView)
final class NatureFramesSaverView: ScreenSaverView {
    private static var sharedPlaylist: Playlist?
    private var slideshow: SlideshowView?
    private var message: NSTextField?

    override init?(frame: NSRect, isPreview: Bool) {
        super.init(frame: frame, isPreview: isPreview)
        animationTimeInterval = 1
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor

        let bundle = Bundle(for: NatureFramesSaverView.self)
        guard let cat = Catalogue.load(from: bundle) else {
            let l = NSTextField(labelWithString: "Nature Frames: no photos found. Run install.sh again.")
            l.textColor = .white
            l.frame = bounds.insetBy(dx: 20, dy: bounds.height / 2 - 12)
            addSubview(l)
            message = l
            return
        }
        // One playlist for all screens, so each screen shows a different photo.
        if Self.sharedPlaylist == nil {
            let store = ScreenSaverDefaults(forModuleWithName: "local.natureframes.saver") ?? .standard
            Self.sharedPlaylist = Playlist(photos: cat.photos, store: store)
        }
        let v = SlideshowView(frame: bounds, photos: cat.photos, photoDir: cat.dir,
                              playlist: Self.sharedPlaylist!, interactive: false)
        if isPreview { v.interval = 8 }
        v.autoresizingMask = [.width, .height]
        addSubview(v)
        slideshow = v

        // macOS sometimes never calls stopAnimation; stop on this instead.
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(willStop), name: .init("com.apple.screensaver.willstop"), object: nil)
    }

    required init?(coder: NSCoder) { super.init(coder: coder) }

    override func startAnimation() {
        super.startAnimation()
        slideshow?.start()
    }

    override func stopAnimation() {
        super.stopAnimation()
        slideshow?.stop()
    }

    @objc private func willStop() { slideshow?.stop() }

    override func animateOneFrame() {}
    override var hasConfigureSheet: Bool { false }
    override var configureSheet: NSWindow? { nil }
}
