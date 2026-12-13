// Shared by the Nature Frames app and the Nature Frames screen saver:
// the photo catalogue, a playlist that walks through every photo before
// repeating, and the slideshow view with its credits overlay.

import AppKit
import CoreImage
import ImageIO
import QuartzCore

// MARK: - Catalogue

struct Photo: Decodable {
    let file: String
    let set: String
    let theme: String
    let themeName: String
    let title: String
    let photographer: String
    let username: String
    let profileURL: String
    let photoURL: String
    let similarURL: String
}

enum Catalogue {
    /// Loads catalogue.json and the Photos folder from a bundle's Resources.
    static func load(from bundle: Bundle) -> (photos: [Photo], dir: URL)? {
        guard let res = bundle.resourceURL,
              let data = try? Data(contentsOf: res.appendingPathComponent("catalogue.json")),
              let photos = try? JSONDecoder().decode([Photo].self, from: data),
              !photos.isEmpty
        else { return nil }
        return (photos, res.appendingPathComponent("Photos"))
    }
}

// MARK: - Playlist

/// Visits every photo once, in a shuffled order, before starting a new
/// shuffle. The position is remembered between runs.
final class Playlist {
    private let photos: [Photo]
    private let store: UserDefaults
    private var order: [Int] = []
    private var pos = 0
    private var round = 0

    init(photos: [Photo], store: UserDefaults) {
        self.photos = photos
        self.store = store
        round = store.integer(forKey: "round")
        pos = store.integer(forKey: "position")
        if store.integer(forKey: "count") != photos.count { round = 0; pos = 0 }
        order = Self.shuffled(photos.count, seed: UInt64(round) &+ 0x5EED)
    }

    func next() -> Photo {
        if pos >= order.count {
            round += 1
            pos = 0
            order = Self.shuffled(photos.count, seed: UInt64(round) &+ 0x5EED)
        }
        let photo = photos[order[pos]]
        pos += 1
        store.set(pos, forKey: "position")
        store.set(round, forKey: "round")
        store.set(photos.count, forKey: "count")
        store.synchronize()
        return photo
    }

    private static func shuffled(_ n: Int, seed: UInt64) -> [Int] {
        var rng = SplitMix64(seed: seed)
        return Array(0..<n).shuffled(using: &rng)
    }
}

struct SplitMix64: RandomNumberGenerator {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

// MARK: - Image loading

/// Decodes a photo at just the size needed to fill `target` (in pixels),
/// with a little headroom for the slow zoom.
func loadImage(at url: URL, filling target: CGSize) -> CGImage? {
    guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
          let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any],
          let w = props[kCGImagePropertyPixelWidth] as? Double,
          let h = props[kCGImagePropertyPixelHeight] as? Double, w > 0, h > 0
    else { return nil }
    let scale = max(target.width / w, target.height / h) * 1.15
    let maxPixel = min(max(w, h), max(w, h) * scale)
    let opts: [CFString: Any] = [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceCreateThumbnailWithTransform: true,
        kCGImageSourceShouldCacheImmediately: true,
        kCGImageSourceThumbnailMaxPixelSize: Int(maxPixel.rounded(.up)),
    ]
    return CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary)
}

func qrImage(for string: String, pixels: CGFloat) -> NSImage? {
    guard let filter = CIFilter(name: "CIQRCodeGenerator") else { return nil }
    filter.setValue(Data(string.utf8), forKey: "inputMessage")
    filter.setValue("M", forKey: "inputCorrectionLevel")
    guard let output = filter.outputImage else { return nil }
    let k = (pixels / output.extent.width).rounded(.down)
    let scaled = output.transformed(by: CGAffineTransform(scaleX: k, y: k))
    let rep = NSCIImageRep(ciImage: scaled)
    let image = NSImage(size: rep.size)
    image.addRepresentation(rep)
    return image
}

// MARK: - Fonts and text

enum Style {
    static func serif(_ size: CGFloat, _ weight: NSFont.Weight) -> NSFont {
        let base = NSFont.systemFont(ofSize: size, weight: weight)
        if let d = base.fontDescriptor.withDesign(.serif), let f = NSFont(descriptor: d, size: size) {
            return f
        }
        return base
    }

    static func text(_ s: String, font: NSFont, alpha: CGFloat = 1, kern: CGFloat = 0) -> NSAttributedString {
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.55)
        shadow.shadowBlurRadius = font.pointSize * 0.4
        shadow.shadowOffset = .zero
        return NSAttributedString(string: s, attributes: [
            .font: font,
            .foregroundColor: NSColor.white.withAlphaComponent(alpha),
            .kern: kern,
            .shadow: shadow,
        ])
    }

    static func label(_ s: NSAttributedString) -> NSTextField {
        let l = NSTextField(labelWithAttributedString: s)
        l.lineBreakMode = .byTruncatingTail
        l.maximumNumberOfLines = 1
        return l
    }
}

// MARK: - Link pill (app only)

final class LinkButton: NSView {
    let url: URL
    var onOpen: ((URL) -> Void)?
    private let label: NSTextField
    private var tracking: NSTrackingArea?

    init(title: String, url: URL, size: CGFloat) {
        self.url = url
        label = Style.label(Style.text(title + "  ↗", font: .systemFont(ofSize: size, weight: .medium)))
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerCurve = .continuous
        layer?.borderWidth = 1
        setHover(false)
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: size * 1.1),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -size * 1.1),
            label.topAnchor.constraint(equalTo: topAnchor, constant: size * 0.55),
            label.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -size * 0.55),
        ])
        setAccessibilityRole(.link)
        setAccessibilityLabel(title)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func layout() {
        super.layout()
        layer?.cornerRadius = bounds.height / 2
    }

    private func setHover(_ on: Bool) {
        layer?.backgroundColor = NSColor.white.withAlphaComponent(on ? 0.30 : 0.12).cgColor
        layer?.borderColor = NSColor.white.withAlphaComponent(on ? 0.7 : 0.35).cgColor
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let t = tracking { removeTrackingArea(t) }
        let t = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways, .cursorUpdate],
                               owner: self, userInfo: nil)
        addTrackingArea(t)
        tracking = t
    }

    override func mouseEntered(with event: NSEvent) { setHover(true) }
    override func mouseExited(with event: NSEvent) { setHover(false) }
    override func cursorUpdate(with event: NSEvent) { NSCursor.pointingHand.set() }
    override func mouseDown(with event: NSEvent) { setHover(true) }
    override func mouseUp(with event: NSEvent) {
        if bounds.contains(convert(event.locationInWindow, from: nil)) { onOpen?(url) }
    }
}

// MARK: - Credits overlay

final class CreditView: NSView {
    let interactive: Bool
    var onOpen: ((URL) -> Void)?

    private let stack = NSStackView()
    private let linkRow = NSStackView()
    private let qrBox = NSStackView()
    private let qrView = NSImageView()
    private var scale: CGFloat = 1
    private var hideLinksWork: DispatchWorkItem?

    init(frame: NSRect, interactive: Bool) {
        self.interactive = interactive
        super.init(frame: frame)
        wantsLayer = true
        scale = max(0.35, min(frame.height / 1000, 2))

        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 6 * scale
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        linkRow.orientation = .horizontal
        linkRow.spacing = 10 * scale
        linkRow.alphaValue = 0

        qrView.imageScaling = .scaleProportionallyUpOrDown
        qrView.wantsLayer = true
        qrView.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.92).cgColor
        qrView.layer?.cornerRadius = 8 * scale
        qrBox.orientation = .vertical
        qrBox.alignment = .centerX
        qrBox.spacing = 8 * scale
        qrBox.translatesAutoresizingMaskIntoConstraints = false
        qrBox.isHidden = interactive

        let margin = 64 * scale
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: margin),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -margin * 0.85),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -margin * 3),
        ])
        if !interactive {
            addSubview(qrBox)
            let side = 92 * scale
            qrView.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                qrBox.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -margin),
                qrBox.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -margin * 0.85),
                qrView.widthAnchor.constraint(equalToConstant: side),
                qrView.heightAnchor.constraint(equalToConstant: side),
            ])
        }
    }

    required init?(coder: NSCoder) { fatalError() }

    // Let clicks on empty areas fall through to the slideshow (to dismiss).
    override func hitTest(_ point: NSPoint) -> NSView? {
        let hit = super.hitTest(point)
        return hit === self || hit === stack ? nil : hit
    }

    func show(_ photo: Photo) {
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        linkRow.arrangedSubviews.forEach { $0.removeFromSuperview() }
        qrBox.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let s = scale

        let kicker = Style.label(Style.text("\(photo.themeName) · \(photo.set)".uppercased(),
                                            font: .systemFont(ofSize: 12 * s, weight: .semibold),
                                            alpha: 0.75, kern: 2.4 * s))
        let title = Style.label(Style.text(photo.title, font: Style.serif(34 * s, .regular)))
        let byline = Style.label(Style.text("Photo by \(photo.photographer) on Unsplash",
                                            font: .systemFont(ofSize: 16 * s, weight: .regular), alpha: 0.9))
        stack.addArrangedSubview(kicker)
        stack.addArrangedSubview(title)
        stack.addArrangedSubview(byline)
        stack.setCustomSpacing(10 * s, after: kicker)

        if interactive {
            let links: [(String, String)] = [
                ("More by \(photo.photographer)", photo.profileURL),
                ("This photo & related images", photo.photoURL),
                ("More free \(photo.themeName.lowercased()) photos", photo.similarURL),
            ]
            for (text, link) in links {
                guard let url = URL(string: link) else { continue }
                let b = LinkButton(title: text, url: url, size: 13 * s)
                b.onOpen = { [weak self] u in self?.onOpen?(u) }
                linkRow.addArrangedSubview(b)
            }
            stack.addArrangedSubview(linkRow)
            stack.setCustomSpacing(18 * s, after: byline)
            // NF_SHOW_LINKS=1 keeps the links visible (for screenshots and testing).
            if ProcessInfo.processInfo.environment["NF_SHOW_LINKS"] != nil { linkRow.alphaValue = 1 }
        } else {
            let profile = photo.profileURL.replacingOccurrences(of: "https://", with: "")
            let more = "unsplash.com/s/photos/" + (URL(string: photo.similarURL)?.lastPathComponent ?? photo.theme)
            let links = Style.label(Style.text("\(profile)   ·   More like this: \(more)",
                                               font: .systemFont(ofSize: 13 * s, weight: .regular), alpha: 0.7))
            stack.addArrangedSubview(links)
            stack.setCustomSpacing(12 * s, after: byline)

            qrView.image = qrImage(for: photo.photoURL, pixels: 300)
            let caption = Style.label(Style.text("Scan for this photo\n& related images",
                                                 font: .systemFont(ofSize: 11 * s, weight: .medium), alpha: 0.75))
            caption.maximumNumberOfLines = 2
            caption.alignment = .center
            qrBox.addArrangedSubview(qrView)
            qrBox.addArrangedSubview(caption)
        }
    }

    /// Fades the link buttons in; they fade out again after a few still seconds.
    func revealLinks() {
        guard interactive else { return }
        if ProcessInfo.processInfo.environment["NF_SHOW_LINKS"] != nil { linkRow.alphaValue = 1; return }
        if linkRow.alphaValue < 1 {
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.35
                linkRow.animator().alphaValue = 1
            }
        }
        hideLinksWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.8
                self.linkRow.animator().alphaValue = 0
            }
        }
        hideLinksWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 6, execute: work)
    }

    var linksVisible: Bool { linkRow.alphaValue > 0.01 }
}

// MARK: - Slideshow

final class SlideshowView: NSView {
    let photos: [Photo]
    let photoDir: URL
    let playlist: Playlist
    let interactive: Bool
    var interval: TimeInterval = 14
    var fade: TimeInterval = 2.2

    var onDismiss: (() -> Void)?
    var onOpen: ((URL) -> Void)? {
        didSet { credit.onOpen = onOpen }
    }

    private var front = CALayer()
    private var back = CALayer()
    private let shade = CAGradientLayer()
    /// Holds the photos and the shade, below the credits, in its own view
    /// so AppKit keeps it underneath the credit and hint subviews.
    private let stage = NSView()
    private let photoLayer = CALayer()
    private let credit: CreditView
    private let hint: NSTextField
    private let hintPill = NSView()
    private var timer: Timer?
    private var generation = 0
    private var failures = 0
    private var tracking: NSTrackingArea?

    init(frame: NSRect, photos: [Photo], photoDir: URL, playlist: Playlist, interactive: Bool) {
        self.photos = photos
        self.photoDir = photoDir
        self.playlist = playlist
        self.interactive = interactive
        credit = CreditView(frame: NSRect(origin: .zero, size: frame.size), interactive: interactive)
        let s = max(0.35, min(frame.height / 1000, 2))
        hint = Style.label(Style.text("Click anywhere or press any key to close",
                                      font: .systemFont(ofSize: 12 * s, weight: .regular), alpha: 0.85))
        super.init(frame: frame)

        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor
        layer?.masksToBounds = true
        stage.frame = bounds
        stage.autoresizingMask = [.width, .height]
        stage.wantsLayer = true
        addSubview(stage)
        photoLayer.frame = bounds
        photoLayer.masksToBounds = true
        stage.layer?.addSublayer(photoLayer)
        for l in [back, front] {
            l.contentsGravity = .resizeAspectFill
            l.opacity = 0
            l.frame = bounds
            photoLayer.addSublayer(l)
        }
        shade.colors = [NSColor.black.withAlphaComponent(0.62).cgColor,
                        NSColor.black.withAlphaComponent(0.18).cgColor,
                        NSColor.clear.cgColor]
        shade.locations = [0, 0.22, 0.45]
        shade.startPoint = CGPoint(x: 0.5, y: 0)
        shade.endPoint = CGPoint(x: 0.5, y: 1)
        shade.frame = bounds
        stage.layer?.addSublayer(shade)

        credit.autoresizingMask = [.width, .height]
        credit.alphaValue = 0
        addSubview(credit)

        if interactive {
            // A soft dark pill keeps the hint readable on bright photos.
            hintPill.wantsLayer = true
            hintPill.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.42).cgColor
            hintPill.layer?.cornerRadius = 14 * s
            hintPill.layer?.cornerCurve = .continuous
            hintPill.alphaValue = 0
            hintPill.translatesAutoresizingMaskIntoConstraints = false
            hint.translatesAutoresizingMaskIntoConstraints = false
            hintPill.addSubview(hint)
            addSubview(hintPill)
            NSLayoutConstraint.activate([
                hintPill.topAnchor.constraint(equalTo: topAnchor, constant: 28 * s),
                hintPill.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -36 * s),
                hint.leadingAnchor.constraint(equalTo: hintPill.leadingAnchor, constant: 14 * s),
                hint.trailingAnchor.constraint(equalTo: hintPill.trailingAnchor, constant: -14 * s),
                hint.topAnchor.constraint(equalTo: hintPill.topAnchor, constant: 6 * s),
                hint.bottomAnchor.constraint(equalTo: hintPill.bottomAnchor, constant: -6 * s),
            ])
        }
    }

    required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { false }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        photoLayer.frame = bounds
        // Set bounds/position, not frame: the photos carry a zoom transform,
        // and setting frame on a transformed layer would shrink it.
        for l in [front, back] {
            l.bounds = CGRect(origin: .zero, size: bounds.size)
            l.position = CGPoint(x: bounds.midX, y: bounds.midY)
        }
        shade.frame = bounds
        CATransaction.commit()
    }

    func start() {
        guard timer == nil else { return }
        showNext()
        let t = Timer(timeInterval: interval, repeats: true) { [weak self] _ in self?.showNext() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        generation += 1
    }

    private func showNext() {
        let photo = playlist.next()
        let url = photoDir.appendingPathComponent(photo.file)
        let scaleFactor = window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2
        let target = CGSize(width: bounds.width * scaleFactor, height: bounds.height * scaleFactor)
        let gen = generation
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let image = loadImage(at: url, filling: target)
            DispatchQueue.main.async {
                guard let self, gen == self.generation else { return }
                if let image {
                    self.failures = 0
                    self.present(image, photo)
                } else if self.failures < 5 {
                    self.failures += 1
                    self.showNext()  // skip an unreadable file
                }
            }
        }
    }

    private func present(_ image: CGImage, _ photo: Photo) {
        let incoming = back
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        incoming.removeAllAnimations()
        incoming.contents = image
        incoming.transform = CATransform3DIdentity
        incoming.zPosition = 1
        front.zPosition = 0
        CATransaction.commit()

        // Slow Ken Burns drift: gentle zoom toward a random point.
        let zoom: CGFloat = 1.09
        let dx = CGFloat.random(in: -0.025...0.025) * bounds.width
        let dy = CGFloat.random(in: -0.025...0.025) * bounds.height
        var end = CATransform3DMakeScale(zoom, zoom, 1)
        end = CATransform3DTranslate(end, dx, dy, 0)
        let drift = CABasicAnimation(keyPath: "transform")
        drift.fromValue = CATransform3DIdentity
        drift.toValue = end
        drift.duration = interval + fade + 1
        drift.timingFunction = CAMediaTimingFunction(name: .linear)
        incoming.transform = end
        incoming.add(drift, forKey: "drift")

        let fadeIn = CABasicAnimation(keyPath: "opacity")
        fadeIn.fromValue = 0
        fadeIn.toValue = 1
        fadeIn.duration = fade
        fadeIn.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        incoming.opacity = 1
        incoming.add(fadeIn, forKey: "fade")

        let outgoing = front
        DispatchQueue.main.asyncAfter(deadline: .now() + fade) {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            if outgoing !== self.front { outgoing.opacity = 0 }
            CATransaction.commit()
        }
        front = incoming
        back = outgoing

        // Swap the credits with a soft cross-fade.
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = credit.alphaValue > 0 ? 0.6 : 0
            credit.animator().alphaValue = 0
        }, completionHandler: {
            self.credit.show(photo)
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 1.2
                self.credit.animator().alphaValue = 1
            }
        })
    }

    // MARK: Interaction (app only)

    override var acceptsFirstResponder: Bool { interactive }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        guard interactive else { return }
        if let t = tracking { removeTrackingArea(t) }
        let t = NSTrackingArea(rect: .zero, options: [.mouseMoved, .activeAlways, .inVisibleRect],
                               owner: self, userInfo: nil)
        addTrackingArea(t)
        tracking = t
    }

    override func mouseMoved(with event: NSEvent) {
        guard interactive else { return }
        credit.revealLinks()
        if hintPill.alphaValue < 1 {
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.35
                hintPill.animator().alphaValue = 1
            }
        }
        NSObject.cancelPreviousPerformRequests(withTarget: self, selector: #selector(hideHint), object: nil)
        perform(#selector(hideHint), with: nil, afterDelay: 6)
    }

    @objc private func hideHint() {
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.8
            hintPill.animator().alphaValue = 0
        }
    }

    override func mouseDown(with event: NSEvent) {
        guard interactive else { return }
        // First click while the links are hidden just reveals them.
        if !credit.linksVisible { credit.revealLinks(); mouseMoved(with: event); return }
        onDismiss?()
    }

    override func keyDown(with event: NSEvent) {
        guard interactive else { return }
        onDismiss?()
    }

    override func resetCursorRects() {
        if interactive { addCursorRect(bounds, cursor: .arrow) }
    }
}
