// The full-screen slideshow: photos with a slow drift and cross-fade, a
// credit that shows for a few seconds per photo, and controls (links,
// settings) that appear when the mouse moves.

import AppKit
import QuartzCore

// MARK: - Text styles

enum Style {
    static func serif(_ size: CGFloat, _ weight: NSFont.Weight) -> NSFont {
        let base = NSFont.systemFont(ofSize: size, weight: weight)
        if let d = base.fontDescriptor.withDesign(.serif), let f = NSFont(descriptor: d, size: size) { return f }
        return base
    }

    static func text(_ s: String, font: NSFont, alpha: CGFloat = 1, kern: CGFloat = 0) -> NSAttributedString {
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.55)
        shadow.shadowBlurRadius = font.pointSize * 0.4
        shadow.shadowOffset = .zero
        return NSAttributedString(string: s, attributes: [
            .font: font, .foregroundColor: NSColor.white.withAlphaComponent(alpha),
            .kern: kern, .shadow: shadow,
        ])
    }

    static func label(_ s: NSAttributedString) -> NSTextField {
        let l = NSTextField(labelWithAttributedString: s)
        l.lineBreakMode = .byTruncatingTail
        l.maximumNumberOfLines = 1
        return l
    }
}

// MARK: - Pill button (links, the settings gear and the save button)

final class PillButton: NSView {
    var action: (() -> Void)?
    private var tracking: NSTrackingArea?
    private let round: Bool
    private var icon: NSImageView?
    private let size: CGFloat

    /// `arrow` adds ↗ after a title, for links that open the browser.
    init(title: String? = nil, symbol: String? = nil, size: CGFloat, accessibility: String, arrow: Bool = true) {
        round = title == nil
        self.size = size
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerCurve = .continuous
        layer?.borderWidth = 1
        setHover(false)

        let content: NSView
        if let title {
            content = Style.label(Style.text(arrow ? title + "  ↗" : title, font: .systemFont(ofSize: size, weight: .medium)))
        } else {
            let iv = NSImageView()
            let cfg = NSImage.SymbolConfiguration(pointSize: size * 1.25, weight: .medium)
            iv.image = NSImage(systemSymbolName: symbol ?? "gearshape", accessibilityDescription: accessibility)?
                .withSymbolConfiguration(cfg)
            iv.contentTintColor = .white
            icon = iv
            content = iv
        }
        content.translatesAutoresizingMaskIntoConstraints = false
        addSubview(content)
        if round {
            let side = size * 2.7
            NSLayoutConstraint.activate([
                widthAnchor.constraint(equalToConstant: side), heightAnchor.constraint(equalToConstant: side),
                content.centerXAnchor.constraint(equalTo: centerXAnchor),
                content.centerYAnchor.constraint(equalTo: centerYAnchor),
            ])
        } else {
            NSLayoutConstraint.activate([
                content.leadingAnchor.constraint(equalTo: leadingAnchor, constant: size * 1.1),
                content.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -size * 1.1),
                content.topAnchor.constraint(equalTo: topAnchor, constant: size * 0.55),
                content.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -size * 0.55),
            ])
        }
        setAccessibilityElement(true)
        setAccessibilityRole(round ? .button : .link)
        setAccessibilityLabel(accessibility)
    }

    required init?(coder: NSCoder) { fatalError() }

    /// Changes a round button's icon (the save button shows a check when
    /// done; the heart fills in red for a favorite).
    func setSymbol(_ name: String, accessibility: String, tint: NSColor = .white) {
        let cfg = NSImage.SymbolConfiguration(pointSize: size * 1.25, weight: .medium)
        icon?.image = NSImage(systemSymbolName: name, accessibilityDescription: accessibility)?
            .withSymbolConfiguration(cfg)
        icon?.contentTintColor = tint
        setAccessibilityLabel(accessibility)
    }

    override func layout() {
        super.layout()
        layer?.cornerRadius = bounds.height / 2
        if let ring {
            ring.frame = bounds
            // From the top, clockwise (the layer's y axis points up).
            let path = CGMutablePath()
            path.addArc(center: CGPoint(x: bounds.midX, y: bounds.midY),
                        radius: bounds.width / 2 - ring.lineWidth / 2 - 1,
                        startAngle: .pi / 2, endAngle: .pi / 2 - 2 * .pi, clockwise: true)
            ring.path = path
        }
    }

    /// A ring round the edge of the Pause button that fills up over
    /// `seconds`, the time until the next photo, so it's plain that the
    /// slideshow is carrying on. 0 takes it away (paused).
    private var ring: CAShapeLayer?
    func runRing(seconds: TimeInterval) {
        let r: CAShapeLayer
        if let ring { r = ring } else {
            r = CAShapeLayer()
            r.fillColor = nil
            r.strokeColor = NSColor.white.withAlphaComponent(0.85).cgColor
            r.lineWidth = max(2, size * 0.08)
            r.lineCap = .round
            r.strokeEnd = 0
            layer?.addSublayer(r)
            ring = r
            needsLayout = true
        }
        r.removeAnimation(forKey: "ring")
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        r.strokeEnd = seconds > 0 ? 1 : 0
        CATransaction.commit()
        guard seconds > 0 else { return }
        let a = CABasicAnimation(keyPath: "strokeEnd")
        a.fromValue = 0
        a.toValue = 1
        a.duration = seconds
        r.add(a, forKey: "ring")
    }

    private func setHover(_ on: Bool) {
        layer?.backgroundColor = NSColor.black.withAlphaComponent(on ? 0.45 : 0.28).cgColor
        layer?.borderColor = NSColor.white.withAlphaComponent(on ? 0.75 : 0.35).cgColor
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
        if bounds.contains(convert(event.locationInWindow, from: nil)) { action?() }
    }
    override func accessibilityPerformPress() -> Bool { action?(); return true }
}

// MARK: - Text link (the photo's location)

/// A line of text with an SF Symbol in front that opens a link when clicked.
/// Brightens and underlines on hover.
final class TextLink: NSView {
    var action: (() -> Void)?
    private let label: NSTextField
    private let text: String
    private let font: NSFont
    private var tracking: NSTrackingArea?

    init(symbol: String, text: String, font: NSFont, accessibility: String) {
        self.text = text
        self.font = font
        label = Style.label(Style.text(text, font: font, alpha: 0.9))
        super.init(frame: .zero)
        let icon = NSImageView()
        icon.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: font.pointSize * 0.95, weight: .medium))
        icon.contentTintColor = NSColor.white.withAlphaComponent(0.9)
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.55)
        shadow.shadowBlurRadius = font.pointSize * 0.4
        icon.shadow = shadow
        let row = NSStackView(views: [icon, label])
        row.spacing = font.pointSize * 0.35
        row.alignment = .centerY
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: leadingAnchor),
            row.trailingAnchor.constraint(equalTo: trailingAnchor),
            row.topAnchor.constraint(equalTo: topAnchor),
            row.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
        setAccessibilityElement(true)
        setAccessibilityRole(.link)
        setAccessibilityLabel(accessibility)
    }

    required init?(coder: NSCoder) { fatalError() }

    /// A line of information styled like the links, that isn't clickable
    /// (the local time).
    var isPassive = false {
        didSet { setAccessibilityRole(isPassive ? .staticText : .link) }
    }

    // The whole line is one target, so clicks on the icon or text both count.
    override func hitTest(_ point: NSPoint) -> NSView? {
        !isPassive && frame.contains(point) ? self : nil
    }

    private func setHover(_ on: Bool) {
        let a = Style.text(text, font: font, alpha: on ? 1 : 0.9).mutableCopy() as! NSMutableAttributedString
        if on {
            a.addAttribute(.underlineStyle, value: NSUnderlineStyle.single.rawValue,
                           range: NSRange(location: 0, length: a.length))
        }
        label.attributedStringValue = a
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
    override func mouseDown(with event: NSEvent) {}
    override func mouseUp(with event: NSEvent) {
        if bounds.contains(convert(event.locationInWindow, from: nil)) { action?() }
    }
    override func accessibilityPerformPress() -> Bool { action?(); return true }
}

/// The weather in the corner: one click target that switches °F and °C.
final class WeatherCorner: NSStackView {
    var action: (() -> Void)?
    override func hitTest(_ point: NSPoint) -> NSView? { !isHidden && frame.contains(point) ? self : nil }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .pointingHand) }
    override func mouseDown(with event: NSEvent) {}
    override func mouseUp(with event: NSEvent) {
        if bounds.contains(convert(event.locationInWindow, from: nil)) { action?() }
    }
    override func accessibilityPerformPress() -> Bool { action?(); return true }
}

/// A click anywhere on a view (the little map).
final class ClickRecognizer: NSClickGestureRecognizer {
    private let handler: () -> Void
    init(_ handler: @escaping () -> Void) {
        self.handler = handler
        super.init(target: nil, action: nil)
        target = self
        action = #selector(fire)
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc private func fire() { handler() }
}

// MARK: - Credit

final class CreditView: NSView {
    var onOpen: ((URL) -> Void)?
    var onGuess: ((UPhoto) -> Void)?
    let stack = NSStackView()
    private let linkRow = NSStackView()
    private let scale: CGFloat

    override init(frame: NSRect) {
        scale = max(0.35, min(frame.height / 1000, 2))
        super.init(frame: frame)
        wantsLayer = true
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 6 * scale
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        linkRow.orientation = .horizontal
        linkRow.spacing = 10 * scale
        linkRow.alphaValue = 0
        let margin = 64 * scale
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: margin),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -margin * 0.85),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -margin),
        ])
    }

    required init?(coder: NSCoder) { fatalError() }

    // Clicks on empty areas, or on links that have faded out, fall through
    // to the slideshow.
    override func hitTest(_ point: NSPoint) -> NSView? {
        guard alphaValue > 0.05 else { return nil }
        let hit = super.hitTest(point)
        if hit === self || hit is NSStackView { return nil }
        if let hit, linkRow.alphaValue < 0.05, hit.isDescendant(of: linkRow) { return nil }
        return hit
    }

    /// The photo the credit is for, so a map that arrives late isn't shown
    /// on the next photo's credit.
    private var shownID: String?

    func show(_ photo: UPhoto) {
        shownID = photo.id
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        linkRow.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let s = scale

        let selected = Settings.shared.activeTopics
        let topicSlug = photo.sourceTopic ?? photo.topicSlugs.first { selected.contains($0) } ?? photo.topicSlugs.first
        let topicTitle = topicSlug.flatMap { TopicStore.shared.title(for: $0) }

        var kickerText = topicTitle ?? "Unsplash"
        if photo.fromFavorites { kickerText = topicTitle.map { "♥ Favorites · \($0)" } ?? "♥ Favorites" }
        let kicker = Style.label(Style.text(kickerText.uppercased(),
                                            font: .systemFont(ofSize: 12 * s, weight: .semibold),
                                            alpha: 0.75, kern: 2.4 * s))
        let title = Style.label(Style.text(photo.title, font: Style.serif(34 * s, .regular)))
        let byline = Style.label(Style.text(photo.creditLine,
                                            font: .systemFont(ofSize: 16 * s, weight: .regular), alpha: 0.9))
        stack.addArrangedSubview(kicker)
        stack.addArrangedSubview(title)
        stack.addArrangedSubview(byline)
        stack.setCustomSpacing(10 * s, after: kicker)
        var lastLine: NSView = byline
        // NASA: a sentence or two on what the picture shows (deep-space
        // pictures aren't obvious).
        if let about = photo.aboutText {
            let l = NSTextField(wrappingLabelWithString: "")
            l.attributedStringValue = Style.text(about, font: .systemFont(ofSize: 15 * s, weight: .regular), alpha: 0.85)
            l.maximumNumberOfLines = 3
            l.lineBreakMode = .byTruncatingTail
            l.preferredMaxLayoutWidth = 680 * s
            l.isSelectable = false
            stack.addArrangedSubview(l)
            stack.setCustomSpacing(8 * s, after: byline)
            lastLine = l
        }

        // Where it was taken, opening Google Maps (shown with the credit).
        // With no location given: the viewer can ask for a best guess
        // (LocationGuesser), which is then clearly marked as a guess.
        let guessState = LocationGuesser.shared.state(for: photo)
        var guessLine: NSView?
        switch guessState {
        case .canAsk?, .failed?:
            var text = "Guess where this was taken"
            if case .failed(let why)? = guessState { text = "No guess: \(why) · try again" }
            let ask = TextLink(symbol: "questionmark.circle", text: text,
                               font: .systemFont(ofSize: 15 * s, weight: .regular),
                               accessibility: "No location given. Ask Claude for a best guess")
            ask.toolTip = "The photographer gave no location. Click to ask Claude (Anthropic's AI) "
                + "for a best guess from the photo, its description and tags, where the photographer "
                + "is based, and related photos on Unsplash. Each guess uses your Anthropic API key "
                + "and costs a fraction of a cent; nothing is sent unless you click."
            ask.action = { [weak self] in self?.onGuess?(photo) }
            guessLine = ask
        case .asking?:
            guessLine = Style.label(Style.text("Looking at the photo and its clues…",
                                               font: .systemFont(ofSize: 15 * s, weight: .regular), alpha: 0.75))
        case .noGuess?:
            guessLine = Style.label(Style.text("No location given · not enough clues to guess",
                                               font: .systemFont(ofSize: 15 * s, weight: .regular), alpha: 0.7))
        default:
            break
        }
        if let guessLine {
            stack.addArrangedSubview(guessLine)
            stack.setCustomSpacing(8 * s, after: byline)
            lastLine = guessLine
        }
        var place = photo.location
        var guess: LocationGuesser.Guess?
        if case .guessed(let g, let why)? = guessState { place = g; guess = why }
        if let place, let maps = place.mapsURL {
            let text = guess.map { "Best guess: \($0.lead.lowercased()) \(place.name) · \($0.confidenceText)" } ?? place.name
            let link = TextLink(symbol: place.guessed ? "questionmark.circle" : "mappin.and.ellipse", text: text,
                                font: .systemFont(ofSize: 15 * s, weight: .regular),
                                accessibility: place.guessed
                                    ? "Best guess: \(place.name). The photographer gave no location. Open in Google Maps"
                                    : "\(place.name), open in Google Maps")
            if let guess {
                var tip = "The photographer gave no location. This is Claude's best guess, so it may be wrong."
                if let clues = guess.clues, !clues.isEmpty {
                    tip += "\n\nClues:\n" + clues.map { "• " + $0 }.joined(separator: "\n")
                }
                link.toolTip = tip + "\n\nClick to open in Google Maps"
            } else {
                link.toolTip = "Open in Google Maps"
            }
            link.action = { [weak self] in self?.onOpen?(maps) }
            stack.setCustomSpacing(8 * s, after: byline)
            if !place.guessed {
                // Where in the world: a small map with a pin, and the time there.
                // When Unsplash has no coordinates for the place the
                // photographer named, the place is looked up by name first.
                let lines = NSStackView(views: [link])
                lines.orientation = .vertical
                lines.alignment = .leading
                lines.spacing = 5 * s
                func timeLine(_ time: String) -> TextLink {
                    let line = TextLink(symbol: "clock", text: time,
                                        font: .systemFont(ofSize: 14 * s, weight: .regular),
                                        accessibility: "Local time there: \(time)")
                    line.isPassive = true
                    return line
                }
                let mapSize = CGSize(width: 118 * s, height: 74 * s)
                let map = NSImageView()
                map.wantsLayer = true
                map.layer?.cornerRadius = 8 * s
                map.layer?.cornerCurve = .continuous
                map.layer?.masksToBounds = true
                map.layer?.borderWidth = 1
                map.layer?.borderColor = NSColor.white.withAlphaComponent(0.35).cgColor
                map.imageScaling = .scaleAxesIndependently
                map.widthAnchor.constraint(equalToConstant: mapSize.width).isActive = true
                map.heightAnchor.constraint(equalToConstant: mapSize.height).isActive = true
                map.isHidden = true
                map.setAccessibilityLabel("Map of \(place.name)")
                map.toolTip = "Open in Google Maps"
                map.addGestureRecognizer(ClickRecognizer { [weak self] in self?.onOpen?(maps) })
                let row = NSStackView(views: [map, lines])
                row.spacing = 12 * s
                row.alignment = .centerY
                stack.addArrangedSubview(row)
                lastLine = row
                let id = photo.id
                let scale = window?.backingScaleFactor ?? 2
                func fill(_ lat: Double, _ lng: Double) {
                    if let time = WorldCard.localTime(latitude: lat, longitude: lng, country: place.country) {
                        var line = timeLine(time)
                        lines.addArrangedSubview(line)
                        WorldCard.lookUpZone(latitude: lat, longitude: lng) { [weak self, weak lines] zone in
                            let exact = WorldCard.localTime(in: zone)
                            guard let self, let lines, self.shownID == id, exact != time else { return }
                            let better = timeLine(exact)
                            lines.removeArrangedSubview(line)
                            line.removeFromSuperview()
                            lines.addArrangedSubview(better)
                            line = better
                        }
                    }
                    WorldCard.map(latitude: lat, longitude: lng, size: mapSize,
                                  scale: scale) { [weak self, weak map] image in
                        guard let self, let map, let image, self.shownID == id else { return }
                        map.image = image
                        map.alphaValue = 0
                        map.isHidden = false
                        NSAnimationContext.runAnimationGroup { $0.duration = 0.5; map.animator().alphaValue = 1 }
                    }
                }
                if let lat = place.latitude, let lng = place.longitude {
                    fill(lat, lng)
                } else {
                    WorldCard.coordinates(for: place.name) { [weak self, weak lines] c in
                        guard let self, lines != nil, self.shownID == id else { return }
                        fill(c.latitude, c.longitude)
                    }
                }
            } else {
                stack.addArrangedSubview(link)
                lastLine = link
            }
        }

        var links: [(String, URL?)] = photo.isNASA ? [
            ("This image at NASA", URL(string: photo.pageURL)),
            ("More from \((photo.json["nasa_source"] as? String) ?? "NASA")", URL(string: photo.profileURL)),
        ] : [
            ("More by \(photo.photographer)", Unsplash.withUTM(photo.profileURL)),
            ("This photo & related images", Unsplash.withUTM(photo.pageURL)),
        ]
        if photo.isNASA {
            if let wiki = photo.wikipediaURL { links.append(("Learn more on Wikipedia", wiki)) }
            if topicSlug == NASA.slug, photo.profileURL != NASA.moreURL {
                links.append((TopicStore.shared.moreTitle(for: NASA.slug), URL(string: NASA.moreURL)))
            }
        } else if let topicSlug, topicTitle != nil {
            links.append((TopicStore.shared.moreTitle(for: topicSlug),
                          Unsplash.withUTM(TopicStore.shared.pageURL(for: topicSlug))))
        } else if let search = Self.searchSlug(photo.title) {
            links.append(("More like this",
                          Unsplash.withUTM("https://unsplash.com/s/photos/\(search)?license=free")))
        }
        for (text, url) in links {
            guard let url else { continue }
            let b = PillButton(title: text, size: 13 * s, accessibility: text)
            b.action = { [weak self] in self?.onOpen?(url) }
            linkRow.addArrangedSubview(b)
        }
        stack.addArrangedSubview(linkRow)
        stack.setCustomSpacing(18 * s, after: lastLine)
    }

    func setLinksVisible(_ on: Bool, duration: TimeInterval) {
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = duration
            linkRow.animator().alphaValue = on ? 1 : 0
        }
    }

    /// A few key words from the description, for a "More like this" search.
    static func searchSlug(_ title: String) -> String? {
        let stop: Set<String> = ["a", "an", "the", "of", "in", "on", "with", "and", "at", "during", "near",
                                 "by", "under", "over", "to", "from", "is", "are", "photo", "photography",
                                 "view", "daytime", "nighttime", "time", "untitled"]
        let words = title.lowercased().split { !$0.isLetter }.map(String.init).filter { !stop.contains($0) }
        let pick = words.prefix(3)
        return pick.isEmpty ? nil : pick.joined(separator: "-")
    }
}

// MARK: - Slideshow

final class SlideshowView: NSView {
    let feed: Feed
    var onDismiss: (() -> Void)?
    var onOpen: ((URL) -> Void)? { didSet { credit.onOpen = onOpen } }

    /// How long the credit stays up on each new photo, and after the mouse stops.
    private let creditSeconds: TimeInterval = 3
    /// The change from one photo to the next: slower in Zen mode.
    private var fade: TimeInterval { Settings.shared.zenMode ? Zen.fadeSeconds : 2.0 }

    private let stage = NSView()
    private let photoLayer = CALayer()
    private var front = CALayer()
    private var back = CALayer()
    private let shade = CAGradientLayer()
    private let credit: CreditView
    private let chrome = NSStackView()
    private let gear: PillButton
    private let saveButton: PillButton
    private let heartButton: PillButton
    /// Pause / Play, for those who don't know about the Space bar.
    private let pauseButton: PillButton
    /// "Not for me" (👎): offers to hide this photo, or every photo by its
    /// photographer, for good (see Hidden).
    private let notForMeButton: PillButton
    private let notForMeChoices = NSStackView()
    /// Previous and next photo, either side of the Pause button while the
    /// controls are up (the same as ← and →).
    private let prevButton: PillButton
    private let nextButton: PillButton
    /// ✕ in the top-left corner, where a Mac window's close button sits:
    /// closes Pale Blue, the same as Esc. Shows and fades with the controls.
    private let closeButton: PillButton
    /// Where a click on the photo hid the controls: small movements of the
    /// mouse near there don't bring them straight back.
    private var hiddenByClickAt: NSPoint?
    private var singleClickWork: DispatchWorkItem?
    private let saveNote = NSTextField(labelWithString: "")
    private let saveNotePill = NSView()
    private var saving = false
    private var saveNoteWork: DispatchWorkItem?
    private let statusLabel = NSTextField(wrappingLabelWithString: "")
    /// The optional clock in the bottom-right corner (Settings › Clock).
    private let clockLabel = NSTextField(labelWithString: "")
    private var clockTimer: Timer?
    /// The weather (Settings › Weather), just above the clock.
    private let weatherIcon = NSImageView()
    private let weatherLabel = NSTextField(labelWithString: "")
    private let weatherRow = WeatherCorner()
    private let corner = NSStackView()
    /// Fades the corner away a while after each new photo (Settings ›
    /// Fade the date, time and weather); nil once it has run.
    private var cornerHideWork: DispatchWorkItem?
    /// The big heart that pops up on a double-click (as on Instagram).
    private let heartLayer = CALayer()
    /// The "Paused" / "Resuming" badge in the middle of the screen.
    private let badgeLayer = CALayer()
    private let badgeIcon = CALayer()
    private let badgeText = CATextLayer()
    /// The small "Paused" pill that stays in the top-left corner while paused.
    private let pausedPill = NSView()
    /// Shown in the middle when the mouse moves during the sleep hours.
    private let sleepPill = NSView()
    private let sleepNote = NSTextField(labelWithString: "")
    private var sleepNoteWork: DispatchWorkItem?
    /// Space pauses the slideshow: no new photos, and the drift stops.
    private var paused = false
    private var driftEnd = CATransform3DIdentity
    private var driftStarted: CFTimeInterval = 0
    private var driftLength: CFTimeInterval = 0
    private var settingsPanel: SettingsPanel?
    /// The view size the photo layers were last sized for (a panning photo
    /// is wider than the screen, so layout leaves it alone otherwise).
    private var laidOutSize = CGSize.zero

    // One photo across every display (Settings › Several displays). The
    // leader, on the main display, picks the photos and shows the credit;
    // the followers show the same photo. Each photo layer is the size of
    // the whole panorama, placed so this display shows its own part.
    /// This display's place within all the displays together (points, the
    /// panorama's bottom-left at 0,0), when spanning.
    var panorama: CGRect?
    var panoramaSize: CGSize = .zero
    private var followers: [SlideshowView] = []
    private weak var leader: SlideshowView?
    private var isFollower: Bool { leader != nil }

    /// Makes this view the leader of a panorama shown on `others` too.
    func lead(_ others: [SlideshowView]) {
        followers = others
        others.forEach { $0.leader = self }
    }

    private var current: Feed.Item?
    /// A photo already shown, for the arrow keys. Only the last few keep
    /// their image in memory; older ones read it back from PhotoCache.
    private struct Past {
        let photo: UPhoto
        let focus: CGPoint?
        var image: CGImage?
    }
    /// Photos already shown on this screen, for the arrow keys. The main
    /// screen starts with the ones remembered from last time (PhotoHistory).
    private var shown: [Past] = []
    private var shownIndex = -1
    private let shownLimit = PhotoHistory.maxPhotos
    private let imagesInMemory = 8
    private var loadingPast = false
    private var loadingNext = false
    private var running = false
    private var advanceTimer: Timer?
    private var controlsActive = false
    private var hideControlsWork: DispatchWorkItem?
    private var hideCreditWork: DispatchWorkItem?
    private var tracking: NSTrackingArea?
    private let s: CGFloat

    init(frame: NSRect, feed: Feed) {
        self.feed = feed
        s = max(0.35, min(frame.height / 1000, 2))
        credit = CreditView(frame: NSRect(origin: .zero, size: frame.size))
        gear = PillButton(symbol: "gearshape", size: 14 * s, accessibility: "Settings")
        saveButton = PillButton(symbol: "arrow.down.to.line", size: 14 * s,
                                accessibility: "Save this photo to Downloads")
        heartButton = PillButton(symbol: "heart", size: 14 * s, accessibility: "Add to Favorites")
        // In the middle of the screen, like a video player's.
        pauseButton = PillButton(symbol: "pause.fill", size: 32 * s, accessibility: "Pause")
        notForMeButton = PillButton(symbol: "hand.thumbsdown", size: 14 * s, accessibility: "Not for me")
        prevButton = PillButton(symbol: "chevron.left", size: 17 * s, accessibility: "Previous photo")
        nextButton = PillButton(symbol: "chevron.right", size: 17 * s, accessibility: "Next photo")
        closeButton = PillButton(symbol: "xmark", size: 14 * s, accessibility: "Close Pale Blue")
        super.init(frame: frame)

        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor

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
            photoLayer.addSublayer(l)
        }
        shade.colors = [NSColor.black.withAlphaComponent(0.6).cgColor,
                        NSColor.black.withAlphaComponent(0.15).cgColor, NSColor.clear.cgColor]
        shade.locations = [0, 0.22, 0.45]
        shade.startPoint = CGPoint(x: 0.5, y: 0)
        shade.endPoint = CGPoint(x: 0.5, y: 1)
        shade.opacity = 0
        stage.layer?.addSublayer(shade)

        credit.autoresizingMask = [.width, .height]
        credit.alphaValue = 0
        addSubview(credit)
        // "Guess where this was taken": asks only on this click.
        credit.onGuess = { photo in LocationGuesser.shared.request(photo) }

        // Top-right: close hint and settings gear, with the save button below.
        func pill(_ label: NSTextField, into p: NSView) {
            p.wantsLayer = true
            p.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.38).cgColor
            p.layer?.cornerRadius = 13 * s
            p.layer?.cornerCurve = .continuous
            label.translatesAutoresizingMaskIntoConstraints = false
            p.addSubview(label)
            NSLayoutConstraint.activate([
                label.leadingAnchor.constraint(equalTo: p.leadingAnchor, constant: 14 * s),
                label.trailingAnchor.constraint(equalTo: p.trailingAnchor, constant: -14 * s),
                label.topAnchor.constraint(equalTo: p.topAnchor, constant: 6 * s),
                label.bottomAnchor.constraint(equalTo: p.bottomAnchor, constant: -6 * s),
            ])
        }
        let hint = Style.label(Style.text("Press Esc to exit   ·   ← → previous / next   ·   Space pause   ·   double-click ♥ favorite",
                                          font: .systemFont(ofSize: 12 * s, weight: .regular), alpha: 0.85))
        let hintPill = NSView()
        pill(hint, into: hintPill)
        pill(saveNote, into: saveNotePill)
        saveNotePill.alphaValue = 0
        gear.action = { [weak self] in self?.toggleSettings() }
        gear.toolTip = "Settings"
        saveButton.action = { [weak self] in self?.saveCurrent() }
        saveButton.toolTip = "Save this photo to Downloads"
        heartButton.action = { [weak self] in self?.toggleFavorite() }
        heartButton.toolTip = "Add to Favorites (L)"
        pauseButton.action = { [weak self] in self?.togglePause() }
        pauseButton.toolTip = "Pause (Space)"

        let topRow = NSStackView(views: [hintPill, gear])
        topRow.spacing = 12 * s
        topRow.alignment = .centerY
        let saveRow = NSStackView(views: [saveNotePill, saveButton])
        saveRow.spacing = 12 * s
        saveRow.alignment = .centerY
        chrome.orientation = .vertical
        chrome.alignment = .trailing
        chrome.spacing = 12 * s
        chrome.addArrangedSubview(topRow)
        chrome.addArrangedSubview(saveRow)
        chrome.addArrangedSubview(heartButton)
        notForMeButton.action = { [weak self] in self?.toggleNotForMe() }
        notForMeButton.toolTip = "Not for me: hide this photo or photographer for good"
        notForMeChoices.spacing = 8 * s
        notForMeChoices.isHidden = true
        // Both in the trailing gravity area, so 👎 lines up right under ♥ (in
        // the default leading area it slid to the left edge of the row).
        let notForMeRow = NSStackView()
        notForMeRow.setViews([notForMeChoices, notForMeButton], in: .trailing)
        notForMeRow.spacing = 12 * s
        notForMeRow.alignment = .centerY
        chrome.addArrangedSubview(notForMeRow)
        chrome.alphaValue = 0
        chrome.translatesAutoresizingMaskIntoConstraints = false
        addSubview(chrome)

        prevButton.action = { [weak self] in self?.goBack(); self?.activateControls() }
        prevButton.toolTip = "Previous photo (←)"
        nextButton.action = { [weak self] in self?.advance(); self?.activateControls() }
        nextButton.toolTip = "Next photo (→)"
        closeButton.action = { [weak self] in self?.onDismiss?() }
        closeButton.toolTip = "Close Pale Blue (Esc)"
        for b in [prevButton, nextButton, pauseButton, closeButton] {
            b.alphaValue = 0
            b.isHidden = true   // no clicks while faded out
            b.translatesAutoresizingMaskIntoConstraints = false
            addSubview(b)
        }

        statusLabel.attributedStringValue = Style.text("", font: .systemFont(ofSize: 18 * s))
        statusLabel.alignment = .center
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        statusLabel.isHidden = true
        addSubview(statusLabel)

        clockLabel.alignment = .right
        weatherIcon.contentTintColor = NSColor.white.withAlphaComponent(0.92)
        let iconShadow = NSShadow()
        iconShadow.shadowColor = NSColor.black.withAlphaComponent(0.55)
        iconShadow.shadowBlurRadius = 8 * s
        weatherIcon.shadow = iconShadow
        weatherRow.setViews([weatherIcon, weatherLabel], in: .leading)
        weatherRow.spacing = 8 * s
        weatherRow.alignment = .centerY
        weatherRow.setAccessibilityRole(.button)
        // Opens Apple's Weather app at the Settings town, for the forecast
        // (the slideshow closes, as for an Unsplash link).
        weatherRow.action = { [weak self] in
            if let url = Weather.shared.place.flatMap(Weather.appURL) { self?.onOpen?(url) }
        }
        corner.setViews([weatherRow, clockLabel], in: .top)
        corner.orientation = .vertical
        corner.alignment = .trailing
        corner.spacing = 4 * s
        corner.translatesAutoresizingMaskIntoConstraints = false
        addSubview(corner)

        // The double-click heart and the pause badge sit above the photo.
        for l in [heartLayer, badgeLayer] {
            l.opacity = 0
            l.zPosition = 10
            stage.layer?.addSublayer(l)
        }
        heartLayer.contentsGravity = .resizeAspect
        heartLayer.shadowColor = NSColor.black.cgColor
        heartLayer.shadowOpacity = 0.35
        heartLayer.shadowRadius = 14 * s
        heartLayer.shadowOffset = .zero
        badgeLayer.backgroundColor = NSColor.black.withAlphaComponent(0.45).cgColor
        badgeLayer.cornerRadius = 26 * s
        badgeLayer.cornerCurve = .continuous
        badgeIcon.contentsGravity = .resizeAspect
        badgeLayer.addSublayer(badgeIcon)
        badgeText.alignmentMode = .center
        badgeText.foregroundColor = NSColor.white.cgColor
        badgeText.font = NSFont.systemFont(ofSize: 17 * s, weight: .semibold)
        badgeText.fontSize = 17 * s
        badgeLayer.addSublayer(badgeText)

        let pausedLabel = Style.label(Style.text("❚❚   Paused   ·   Space to resume",
                                                 font: .systemFont(ofSize: 12 * s, weight: .medium), alpha: 0.9))
        pill(pausedLabel, into: pausedPill)
        pausedPill.alphaValue = 0
        pausedPill.translatesAutoresizingMaskIntoConstraints = false
        addSubview(pausedPill)
        pill(sleepNote, into: sleepPill)
        sleepPill.alphaValue = 0
        sleepPill.translatesAutoresizingMaskIntoConstraints = false
        addSubview(sleepPill)
        addSubview(pauseButton)  // above the (invisible) notes that also sit in the middle

        NSLayoutConstraint.activate([
            chrome.topAnchor.constraint(equalTo: topAnchor, constant: 28 * s),
            // ‹ and › sit either side of Pause, in the middle of the screen.
            prevButton.trailingAnchor.constraint(equalTo: pauseButton.leadingAnchor, constant: -22 * s),
            prevButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            nextButton.leadingAnchor.constraint(equalTo: pauseButton.trailingAnchor, constant: 22 * s),
            nextButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            pauseButton.centerXAnchor.constraint(equalTo: centerXAnchor),
            pauseButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            closeButton.topAnchor.constraint(equalTo: topAnchor, constant: 28 * s),
            closeButton.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 32 * s),
            // The Paused pill sits just right of ✕.
            pausedPill.centerYAnchor.constraint(equalTo: closeButton.centerYAnchor),
            pausedPill.leadingAnchor.constraint(equalTo: closeButton.trailingAnchor, constant: 12 * s),
            sleepPill.centerXAnchor.constraint(equalTo: centerXAnchor),
            sleepPill.centerYAnchor.constraint(equalTo: centerYAnchor),
            chrome.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -32 * s),
            statusLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            statusLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            statusLabel.widthAnchor.constraint(lessThanOrEqualToConstant: 620 * s),
            corner.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -64 * s),
            corner.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -54 * s),
        ])
        updateClock()
        updateWeather()

        let nc = NotificationCenter.default
        nc.addObserver(forName: Settings.filterChanged, object: nil, queue: .main) { [weak self] _ in
            self?.refilterCurrent()
        }
        nc.addObserver(forName: Settings.changed, object: nil, queue: .main) { [weak self] _ in
            self?.scheduleAdvance()  // new duration takes effect now
        }
        // A best-guess location arrived for the photo on screen: add it to the credit.
        nc.addObserver(forName: LocationGuesser.guessed, object: nil, queue: .main) { [weak self] note in
            guard let self, let photo = self.current?.photo, photo.id == note.object as? String else { return }
            self.credit.show(photo)
            self.activateControls()   // keep the credit up so the answer is seen
        }
        nc.addObserver(forName: Settings.clockChanged, object: nil, queue: .main) { [weak self] _ in
            self?.updateClock()
            self?.flashCorner()   // fading turned on or off, or a new time
        }
        nc.addObserver(forName: Settings.topicsChanged, object: nil, queue: .main) { [weak self] _ in
            self?.switchCategories()
        }
        nc.addObserver(forName: Feed.statusChanged, object: feed, queue: .main) { [weak self] _ in
            self?.updateStatus()
        }
        nc.addObserver(forName: Favorites.changed, object: nil, queue: .main) { [weak self] _ in
            self?.updateHeart()
        }
        nc.addObserver(forName: Hidden.changed, object: nil, queue: .main) { [weak self] _ in
            self?.dropHidden()
        }
        nc.addObserver(forName: Weather.changed, object: nil, queue: .main) { [weak self] _ in
            self?.updateWeather()
        }
        nc.addObserver(forName: Bedtime.changed, object: nil, queue: .main) { [weak self] _ in
            guard let self, self.running else { return }
            if Bedtime.shared.asleep {
                self.goToSleep(fade: 4)
                if !self.isFollower { self.flashSleepNote() }
            } else {
                self.wakeUp()
            }
        }
    }

    required init?(coder: NSCoder) { fatalError() }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        photoLayer.frame = bounds
        // Set bounds/position, not frame: the photos carry a zoom transform,
        // and setting frame on a transformed layer would shrink it.
        if bounds.size != laidOutSize && panorama == nil {
            laidOutSize = bounds.size
            for l in [front, back] {
                l.bounds = CGRect(origin: .zero, size: bounds.size)
                l.position = CGPoint(x: bounds.midX, y: bounds.midY)
            }
        }
        shade.frame = bounds
        let mid = CGPoint(x: bounds.midX, y: bounds.midY)
        heartLayer.bounds = CGRect(x: 0, y: 0, width: 150 * s, height: 150 * s)
        heartLayer.position = mid
        badgeLayer.bounds = CGRect(x: 0, y: 0, width: 150 * s, height: 150 * s)
        badgeLayer.position = mid
        badgeIcon.frame = CGRect(x: 45 * s, y: 58 * s, width: 60 * s, height: 60 * s)
        badgeText.frame = CGRect(x: 0, y: 20 * s, width: 150 * s, height: 26 * s)
        badgeText.contentsScale = window?.backingScaleFactor ?? 2
        CATransaction.commit()
    }

    // MARK: Running

    func start() {
        guard !running else { return }
        running = true
        if Bedtime.shared.asleep { goToSleep(fade: 0) }
        if isFollower { return }  // the leader brings the photos
        let scale = window?.backingScaleFactor ?? 2
        let size = panorama != nil ? panoramaSize : bounds.size
        feed.target = CGSize(width: size.width * scale, height: size.height * scale)
        updateStatus()
        updateClock()
        if Bedtime.shared.asleep { flashSleepNote() } else { advance() }
        flashHint()
        // NF_TEST_SAVE=1 shows the controls and presses Save on the first photo (for testing).
        if ProcessInfo.processInfo.environment["NF_TEST_SAVE"] != nil {
            DispatchQueue.main.asyncAfter(deadline: .now() + 6) { [weak self] in self?.saveCurrent() }
        }
        // NF_OPEN_SETTINGS=1 opens Settings at launch (for testing and screenshots).
        // The menu-bar button's Settings… does the same (--settings).
        if ProcessInfo.processInfo.environment["NF_OPEN_SETTINGS"] != nil || CommandLine.arguments.contains("--settings") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [weak self] in
                self?.activateControls()
                if self?.settingsPanel == nil { self?.toggleSettings() }
            }
        }
    }

    func stop() {
        clockTimer?.invalidate()
        clockTimer = nil
        running = false
        advanceTimer?.invalidate()
        advanceTimer = nil
    }

    /// Next photo: forward through photos already shown (after going back
    /// with ←), otherwise a new one from the feed.
    private func advance() {
        if let leader { return leader.advance() }
        guard running, !Bedtime.shared.asleep, !loadingPast else { return }
        if shownIndex < shown.count - 1 {
            shownIndex += 1
            showPast(backward: false)
            return
        }
        guard !loadingNext else { return }
        loadingNext = true
        feed.next { [weak self] item in
            guard let self else { return }
            self.loadingNext = false
            guard self.running else { return }
            self.shown.append(Past(photo: item.photo, focus: item.focus, image: item.image))
            if self.shown.count > self.shownLimit { self.shown.removeFirst(self.shown.count - self.shownLimit) }
            self.shownIndex = self.shown.count - 1
            self.forgetOldImages()
            PhotoHistory.shared.record(item.photo, focus: item.focus)
            self.show(item)
        }
    }

    /// Starts this screen's ← history with the photos shown last time.
    /// Called once, on the main screen, before `start`.
    func restoreHistory() {
        shown = PhotoHistory.shared.photos().map { Past(photo: $0.photo, focus: $0.focus, image: nil) }
        shownIndex = shown.count  // none on screen yet: ← shows the last one
    }

    /// Keeps only the images near the photo on screen in memory (each is
    /// tens of megabytes); the rest are read from the cache when needed.
    private func forgetOldImages() {
        for i in shown.indices where abs(i - shownIndex) > imagesInMemory && shown[i].image != nil {
            shown[i].image = nil
        }
    }

    /// Shows `shown[shownIndex]`, reading its image from the cache on disk
    /// when it isn't in memory. A photo whose image is gone is skipped.
    private func showPast(backward: Bool) {
        let past = shown[shownIndex]
        forgetOldImages()
        if let image = past.image {
            return show(Feed.Item(photo: past.photo, image: image, focus: past.focus), backward: backward)
        }
        guard !loadingPast else { return }
        loadingPast = true
        let id = past.photo.id
        DispatchQueue.global(qos: .userInitiated).async {
            let image: CGImage? = PhotoCache.shared.imageData(for: id).flatMap { d in
                guard let src = CGImageSourceCreateWithData(d as CFData, nil) else { return nil }
                return CGImageSourceCreateImageAtIndex(src, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
            }
            DispatchQueue.main.async {
                self.loadingPast = false
                guard self.running, let i = self.shown.firstIndex(where: { $0.photo.id == id }) else { return }
                if let image {
                    self.shown[i].image = image
                    guard i == self.shownIndex else { return }  // moved on meanwhile
                    self.show(Feed.Item(photo: past.photo, image: image, focus: past.focus), backward: backward)
                } else {
                    // Gone from the cache: drop it and take the next one along.
                    self.shown.remove(at: i)
                    if i <= self.shownIndex { self.shownIndex -= 1 }
                    if backward {
                        // (The photo on screen stays when there's nothing earlier.)
                        if self.shownIndex >= 0 { self.showPast(backward: true) } else { self.shownIndex = 0; self.scheduleAdvance() }
                    } else {
                        self.advance()
                    }
                }
            }
        }
    }

    /// The categories changed in Settings: show a photo from them right away.
    /// (← still goes back to earlier photos.)
    private func switchCategories() {
        guard running else { return }
        if shownIndex < shown.count - 1 { shown.removeSubrange((shownIndex + 1)...) }
        advance()
    }

    /// Previous photo, from the last few shown on this screen.
    private func goBack() {
        if let leader { return leader.goBack() }
        guard running, shownIndex > 0, !loadingPast else { return }
        shownIndex -= 1
        showPast(backward: true)
    }

    private func show(_ item: Feed.Item, backward: Bool = false) {
        let filter = Settings.shared.filter
        DispatchQueue.global(qos: .userInitiated).async {
            let image = Filters.apply(filter, to: item.image)
            DispatchQueue.main.async {
                guard self.running, !Bedtime.shared.asleep else { return }
                self.present(item, image, backward: backward)
                self.scheduleAdvance()
            }
        }
    }

    private func scheduleAdvance() {
        guard running, current != nil, !paused, !isFollower, !Bedtime.shared.asleep else {
            pauseButton.runRing(seconds: 0)
            return
        }
        advanceTimer?.invalidate()
        let t = Timer(timeInterval: Settings.shared.photoSeconds, repeats: false) { [weak self] _ in self?.advance() }
        RunLoop.main.add(t, forMode: .common)
        advanceTimer = t
        pauseButton.runRing(seconds: Settings.shared.photoSeconds)
    }

    private func updateStatus() {
        let text: String?
        switch feed.status {
        case .ok: text = current == nil ? "Finding photos on Unsplash…" : nil
        case .noKey: text = "No Unsplash access key found. See the README to add one."
        case .badKey: text = "Unsplash didn't accept the access key. See the README."
        case .offline: text = current == nil ? "Can't reach Unsplash right now. Trying again shortly…" : nil
        case .rateLimited: text = current == nil ? "Unsplash's hourly limit is used up. Photos resume shortly." : nil
        }
        statusLabel.attributedStringValue = Style.text(text ?? "", font: .systemFont(ofSize: 18 * s), alpha: 0.85)
        statusLabel.isHidden = text == nil || Bedtime.shared.asleep
    }

    // MARK: Presenting photos

    /// Shows a photo with the transition chosen in Settings. `backward`
    /// (going back with ←) makes Slide and Push come in from the left.
    private func present(_ item: Feed.Item, _ image: CGImage, backward: Bool = false) {
        current = item
        updateStatus()
        flashCorner()
        updateHeart()
        if controlsActive { setNavButtons(visible: true, duration: 0.3) }  // dim ‹ at the first photo
        let incoming = back
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        incoming.removeAllAnimations()
        incoming.contents = image
        // On a portrait display, a wide photo is shown at full height and
        // pans slowly from one side to the other, so the whole scene is seen
        // (as on the website). Otherwise it fills the screen.
        let imageAspect = CGFloat(image.width) / CGFloat(max(image.height, 1))
        let screenAspect = bounds.width / max(bounds.height, 1)
        let pans = panorama == nil && screenAspect < 1 && imageAspect > screenAspect * 1.3
        let width = pans ? min(bounds.height * imageAspect, bounds.width * 3) : bounds.width
        let overflow = width - bounds.width
        let direction: CGFloat = Bool.random() ? 1 : -1
        let start = pans ? CATransform3DMakeTranslation(direction * overflow / 2, 0, 0) : CATransform3DIdentity
        incoming.transform = start
        incoming.bounds = CGRect(origin: .zero, size: CGSize(width: width, height: bounds.height))
        incoming.position = CGPoint(x: bounds.midX, y: bounds.midY)
        if let panorama {
            // The whole panorama, placed so this display shows its own part.
            incoming.bounds = CGRect(origin: .zero, size: panoramaSize)
            incoming.position = CGPoint(x: panoramaSize.width / 2 - panorama.minX,
                                        y: panoramaSize.height / 2 - panorama.minY)
        }
        incoming.zPosition = 1
        front.zPosition = 0
        CATransaction.commit()

        if pans {
            driftEnd = CATransform3DMakeTranslation(-direction * overflow / 2, 0, 0)
        } else {
            // Slow drift: a gentle zoom toward the photo's subject (smart drift),
            // or toward a random point when nothing stands out.
            let zoom: CGFloat = Settings.shared.zenMode ? 1.05 : 1.08   // gentler in Zen mode
            var dx = CGFloat.random(in: -0.022...0.022) * bounds.width
            var dy = CGFloat.random(in: -0.022...0.022) * bounds.height
            if let focus = item.focus {
                // Where the subject sits on screen, from the centre, with the
                // photo filling the screen (some of it cropped away).
                let fill = max(bounds.width / CGFloat(image.width), bounds.height / CGFloat(image.height))
                let shown = CGSize(width: CGFloat(image.width) * fill, height: CGFloat(image.height) * fill)
                let fx = max(-bounds.width / 2, min(bounds.width / 2, (focus.x - 0.5) * shown.width))
                let fy = max(-bounds.height / 2, min(bounds.height / 2, (focus.y - 0.5) * shown.height))
                // Zooming in about that point moves it no further than the edge
                // of the zoomed photo, so no black edge can show.
                dx = -fx * (zoom - 1) / zoom
                dy = -fy * (zoom - 1) / zoom
            }
            driftEnd = CATransform3DTranslate(CATransform3DMakeScale(zoom, zoom, 1), dx, dy, 0)
        }
        // Across displays: one gentle zoom about the panorama's centre, the
        // same on every screen, so the photo lines up at the seams.
        if panorama != nil { driftEnd = CATransform3DMakeScale(1.05, 1.05, 1) }
        let length = Settings.shared.photoSeconds + fade + 1
        if paused {
            // Paused (browsing with the arrow keys): the photo holds still
            // until the slideshow resumes.
            driftStarted = CACurrentMediaTime()
            driftLength = length
        } else {
            startDrift(on: incoming, from: start, duration: length)
        }

        let outgoing = front
        let changeLength = transition(from: outgoing, to: incoming, backward: backward)
        DispatchQueue.main.asyncAfter(deadline: .now() + changeLength) { [weak self] in
            guard let self else { return }
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            if outgoing !== self.front {
                outgoing.opacity = 0
                outgoing.removeAnimation(forKey: "move")
                if self.panorama == nil { outgoing.position = CGPoint(x: self.bounds.midX, y: self.bounds.midY) }
            }
            CATransaction.commit()
        }
        front = incoming
        back = outgoing
        // The other displays show the same photo; only this one has the credit.
        for f in followers { f.present(item, image, backward: backward) }
        if isFollower { return }

        // The credit for the new photo shows briefly, then fades away.
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = credit.alphaValue > 0 ? 0.5 : 0
            credit.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            guard let self else { return }
            self.credit.show(item.photo)
            self.credit.setLinksVisible(self.controlsActive, duration: 0)
            self.setOverlay(visible: true, duration: 1.0)
            if !self.controlsActive { self.scheduleCreditHide(after: self.creditSeconds + 1.0) }
        })
    }

    /// Animates the change of photo; returns how long it takes.
    private func transition(from outgoing: CALayer, to incoming: CALayer, backward: Bool) -> TimeInterval {
        let ease = CAMediaTimingFunction(name: .easeInEaseOut)
        let now = CACurrentMediaTime()
        func animate(_ layer: CALayer, _ key: String, from: Any, to: Any,
                     duration: TimeInterval, delay: TimeInterval = 0, name: String) {
            let a = CABasicAnimation(keyPath: key)
            a.fromValue = from
            a.toValue = to
            a.duration = duration
            a.timingFunction = ease
            if delay > 0 { a.beginTime = now + delay; a.fillMode = .backwards }
            layer.add(a, forKey: name)
        }
        let midX = bounds.midX
        let w = bounds.width * (backward ? -1 : 1)
        // Only the explicit animations below; no implicit ones from setting values.
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        incoming.opacity = 1

        var style = Settings.shared.transition
        if Settings.shared.zenMode { style = .crossFade }   // Zen mode: always a slow cross-fade
        // Slide and Push move each screen on its own; across displays, fade.
        if panorama != nil && (style == .slide || style == .push) { style = .crossFade }
        switch style {
        case .crossFade:
            animate(incoming, "opacity", from: 0, to: 1, duration: fade, name: "fade")
            return fade
        case .fadeToBlack:
            // The old photo fades to black, then the new one fades up.
            let half = fade * 0.75
            outgoing.opacity = 0
            animate(outgoing, "opacity", from: 1, to: 0, duration: half, name: "fade")
            animate(incoming, "opacity", from: 0, to: 1, duration: half, delay: half, name: "fade")
            return half * 2
        case .slide:
            // The new photo slides in over the old one.
            let d = 1.3
            animate(incoming, "position.x", from: midX + w, to: midX, duration: d, name: "move")
            return d
        case .push:
            // The new photo pushes the old one off the screen.
            let d = 1.3
            animate(incoming, "position.x", from: midX + w, to: midX, duration: d, name: "move")
            animate(outgoing, "position.x", from: midX, to: midX - w, duration: d, name: "move")
            outgoing.position.x = midX - w
            return d
        case .zoom:
            // The new photo settles in from slightly larger while it fades in.
            let d = 1.6
            animate(incoming, "opacity", from: 0, to: 1, duration: d, name: "fade")
            let grow = CABasicAnimation(keyPath: "transform.scale")
            grow.fromValue = 0.18
            grow.toValue = 0
            grow.isAdditive = true
            grow.duration = d
            grow.timingFunction = CAMediaTimingFunction(name: .easeOut)
            incoming.add(grow, forKey: "zoom")
            return d
        }
    }

    private func refilterCurrent() {
        guard let item = current else { return }
        let filter = Settings.shared.filter
        let layer = front
        DispatchQueue.global(qos: .userInitiated).async {
            let shown = Filters.apply(filter, to: item.image)
            DispatchQueue.main.async {
                let t = CATransition()
                t.type = .fade
                t.duration = 0.6
                layer.add(t, forKey: "refilter")
                layer.contents = shown
            }
        }
    }

    /// The credit text and the dark shade behind it fade together.
    private func setOverlay(visible: Bool, duration: TimeInterval) {
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = duration
            ctx.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            credit.animator().alphaValue = visible ? 1 : 0
        }
        let a = CABasicAnimation(keyPath: "opacity")
        a.fromValue = shade.presentation()?.opacity ?? shade.opacity
        a.toValue = visible ? 1 : 0
        a.duration = duration
        shade.opacity = visible ? 1 : 0
        shade.add(a, forKey: "opacity")
    }

    private func scheduleCreditHide(after seconds: TimeInterval) {
        hideCreditWork?.cancel()
        let w = DispatchWorkItem { [weak self] in
            guard let self, !self.controlsActive else { return }
            self.setOverlay(visible: false, duration: 1.6)
        }
        hideCreditWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: w)
    }

    // MARK: Controls

    private func activateControls() {
        hideCreditWork?.cancel()
        if !controlsActive {
            controlsActive = true
            if current != nil { setOverlay(visible: true, duration: 0.4) }
            credit.setLinksVisible(true, duration: 0.4)
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.4
                chrome.animator().alphaValue = 1
            }
            setNavButtons(visible: true, duration: 0.4)
            setCorner(visible: true, duration: 0.4)
        }
        scheduleControlsHide(after: creditSeconds)
    }

    /// Fades the date, time and weather in the corner in or out. While
    /// faded out it is hidden too, so a click there can't open Weather.
    private func setCorner(visible: Bool, duration: TimeInterval) {
        if visible { corner.isHidden = false }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = duration
            ctx.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            corner.animator().alphaValue = visible ? 1 : 0
        }, completionHandler: { [weak self] in
            guard let self, self.corner.alphaValue == 0 else { return }
            self.corner.isHidden = true
        })
    }

    /// Each new photo brings the corner back. With Settings › Fade the
    /// date, time and weather on, it fades away again after the seconds
    /// chosen (or later, when the controls go); off, it stays.
    private func flashCorner() {
        cornerHideWork?.cancel()
        cornerHideWork = nil
        setCorner(visible: true, duration: corner.alphaValue > 0.99 ? 0 : 0.6)
        guard Settings.shared.cornerFade else { return }
        let w = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.cornerHideWork = nil
            if !self.controlsActive { self.setCorner(visible: false, duration: 2.4) }
        }
        cornerHideWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + .seconds(Settings.shared.cornerSeconds), execute: w)
    }

    /// Fades the previous and next buttons in or out. The previous button
    /// is dimmed when there's no earlier photo to go back to.
    private func setNavButtons(visible: Bool, duration: TimeInterval) {
        let owner = leader ?? self
        let canGoBack = owner.shownIndex > 0
        if visible { prevButton.isHidden = false; nextButton.isHidden = false; pauseButton.isHidden = false; closeButton.isHidden = false }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = duration
            ctx.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            prevButton.animator().alphaValue = visible ? (canGoBack ? 1 : 0.35) : 0
            nextButton.animator().alphaValue = visible ? 1 : 0
            pauseButton.animator().alphaValue = visible ? 1 : 0
            closeButton.animator().alphaValue = visible ? 1 : 0
        }, completionHandler: { [weak self] in
            guard let self, !self.controlsActive else { return }
            self.prevButton.isHidden = true
            self.nextButton.isHidden = true
            self.pauseButton.isHidden = true
            self.closeButton.isHidden = true
        })
    }

    /// Shows just the top-right hint (Esc to exit, arrows) for a few seconds.
    private func flashHint() {
        guard !controlsActive else { return }
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.4
            chrome.animator().alphaValue = 1
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + creditSeconds + 2) { [weak self] in
            guard let self, !self.controlsActive else { return }
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 1.6
                self.chrome.animator().alphaValue = 0
            }
        }
    }

    private func scheduleControlsHide(after seconds: TimeInterval) {
        hideControlsWork?.cancel()
        let w = DispatchWorkItem { [weak self] in self?.deactivateControls() }
        hideControlsWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: w)
    }

    /// Fades the controls away: slowly on their own after a while, or
    /// quicker (`duration` 0.7) when the viewer clicks the photo.
    private func deactivateControls(force: Bool = false, duration: TimeInterval = 1.6) {
        // Stay up while Settings is open or the pointer rests on a control.
        if !force && (settingsPanel != nil || saving || pointerOverControls()) {
            scheduleControlsHide(after: 1)
            return
        }
        hideControlsWork?.cancel()
        controlsActive = false
        notForMeChoices.isHidden = true
        setOverlay(visible: false, duration: duration)
        credit.setLinksVisible(false, duration: duration)
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = duration
            ctx.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            chrome.animator().alphaValue = 0
        }
        setNavButtons(visible: false, duration: duration)
        if Settings.shared.cornerFade && cornerHideWork == nil { setCorner(visible: false, duration: max(duration, 1.6)) }
        NSCursor.setHiddenUntilMouseMoves(true)
    }

    private func pointerOverControls() -> Bool {
        guard let window else { return false }
        let p = convert(window.mouseLocationOutsideOfEventStream, from: nil)
        let creditRect = credit.convert(credit.stack.frame, to: self).insetBy(dx: -20, dy: -20)
        return creditRect.contains(p) || chrome.frame.insetBy(dx: -20, dy: -20).contains(p)
            || prevButton.frame.insetBy(dx: -20, dy: -20).contains(p)
            || pauseButton.frame.insetBy(dx: -20, dy: -20).contains(p)
            || nextButton.frame.insetBy(dx: -20, dy: -20).contains(p)
            || closeButton.frame.insetBy(dx: -20, dy: -20).contains(p)
    }

    // MARK: Clock

    private static let timeFormat: DateFormatter = {
        let f = DateFormatter()
        f.timeStyle = .short
        f.dateStyle = .none
        return f
    }()
    private static let dateFormat: DateFormatter = {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("EEEEMMMMd")
        return f
    }()

    /// Shows (or hides) the clock and sets it to the minute; then wakes on
    /// the next minute to do it again.
    private func updateClock() {
        clockTimer?.invalidate()
        clockTimer = nil
        let style = Settings.shared.clock
        clockLabel.isHidden = style == .off || Bedtime.shared.asleep
        guard !clockLabel.isHidden else { return }
        let now = Date()
        let text = NSMutableAttributedString(attributedString:
            Style.text(Self.timeFormat.string(from: now), font: Style.serif(46 * s, .light), alpha: 0.92))
        if style == .timeAndDate {
            text.append(Style.text("\n" + Self.dateFormat.string(from: now),
                                   font: .systemFont(ofSize: 15 * s, weight: .medium), alpha: 0.85, kern: 0.3))
        }
        let para = NSMutableParagraphStyle()
        para.alignment = .right
        text.addAttribute(.paragraphStyle, value: para, range: NSRange(location: 0, length: text.length))
        clockLabel.attributedStringValue = text
        let next = Calendar.current.nextDate(after: now, matching: DateComponents(second: 0),
                                             matchingPolicy: .nextTime) ?? now.addingTimeInterval(60)
        let t = Timer(fire: next, interval: 0, repeats: false) { [weak self] _ in self?.updateClock() }
        RunLoop.main.add(t, forMode: .common)
        clockTimer = t
    }

    // MARK: Weather

    /// "☁️ 48° Drizzle", with the place in a tooltip; hidden when the weather
    /// is off, not known yet, or the slideshow sleeps.
    private func updateWeather() {
        let style = Settings.shared.weather
        guard style != .off, let now = Weather.shared.current, !Bedtime.shared.asleep else { return weatherRow.isHidden = true }
        var (symbol, words) = Weather.describe(now.code, isDay: now.isDay)
        weatherRow.setAccessibilityLabel("Weather in \(now.place): \(Weather.temperature(now.celsius)), \(words)")
        if style == .temperature { words = "" }
        weatherIcon.image = NSImage(systemSymbolName: symbol, accessibilityDescription: words)?
            .withSymbolConfiguration(.init(pointSize: 22 * s, weight: .regular))
        let text = NSMutableAttributedString(attributedString:
            Style.text(Weather.temperature(now.celsius), font: Style.serif(30 * s, .light), alpha: 0.92))
        if !words.isEmpty {
            text.append(Style.text("  " + words, font: .systemFont(ofSize: 15 * s, weight: .medium), alpha: 0.85, kern: 0.3))
        }
        weatherLabel.attributedStringValue = text
        weatherRow.toolTip = "Weather now in \(now.place), from Open-Meteo.com. Click for the forecast in the Weather app"
        weatherRow.isHidden = false
    }

    // MARK: Sleep schedule

    /// Bedtime: the photo fades to black, the controls and clock go away,
    /// and no more photos load until the morning (see Bedtime).
    private func goToSleep(fade seconds: TimeInterval) {
        advanceTimer?.invalidate()
        advanceTimer = nil
        if settingsPanel != nil { toggleSettings() }
        deactivateControls(force: true, duration: min(seconds, 1.6))
        clockTimer?.invalidate()
        clockLabel.isHidden = true
        weatherRow.isHidden = true
        statusLabel.isHidden = true
        setPausedPill(visible: false)
        let a = CABasicAnimation(keyPath: "opacity")
        a.fromValue = photoLayer.presentation()?.opacity ?? photoLayer.opacity
        a.toValue = 0
        a.duration = max(seconds, 0.01)
        photoLayer.opacity = 0
        photoLayer.add(a, forKey: "sleep")
    }

    /// Morning (or Space): a fresh photo fades in from black.
    private func wakeUp() {
        sleepNoteWork?.cancel()
        sleepPill.alphaValue = 0
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        photoLayer.removeAnimation(forKey: "sleep")
        front.opacity = 0   // so the new photo comes in from black
        photoLayer.opacity = 1
        CATransaction.commit()
        updateClock()
        Weather.shared.refresh()
        updateWeather()
        updateStatus()
        if paused { setPausedPill(visible: true) }
        guard !isFollower else { return }
        if shownIndex < shown.count - 1 { shown.removeSubrange((shownIndex + 1)...) }
        advance()
    }

    /// While asleep, a move of the mouse or a key says what's going on.
    private func flashSleepNote() {
        sleepNote.attributedStringValue = Style.text(
            "Sleeping until \(Bedtime.shared.wakeTimeText)   ·   Space shows photos now   ·   Esc to exit",
            font: .systemFont(ofSize: 13 * s, weight: .regular), alpha: 0.85)
        sleepNoteWork?.cancel()
        NSAnimationContext.runAnimationGroup { $0.duration = 0.3; sleepPill.animator().alphaValue = 1 }
        let w = DispatchWorkItem { [weak self] in
            NSAnimationContext.runAnimationGroup { $0.duration = 1.2; self?.sleepPill.animator().alphaValue = 0 }
            NSCursor.setHiddenUntilMouseMoves(true)
        }
        sleepNoteWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 4, execute: w)
    }

    // MARK: Drift, pause and resume

    /// The slow zoom on the photo on screen, toward `driftEnd`.
    private func startDrift(on layer: CALayer, from: CATransform3D, duration: CFTimeInterval) {
        let a = CABasicAnimation(keyPath: "transform")
        a.fromValue = from
        a.toValue = driftEnd
        a.duration = max(duration, 0.5)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.transform = driftEnd
        layer.add(a, forKey: "drift")
        CATransaction.commit()
        driftStarted = CACurrentMediaTime()
        driftLength = a.duration
    }

    private func togglePause() {
        if let leader { return leader.togglePause() }
        paused ? resume() : pause()
    }

    /// Space: stop changing photos and hold the photo still.
    private func pause() {
        guard running, current != nil, !paused else { return }
        paused = true
        advanceTimer?.invalidate()
        advanceTimer = nil
        pauseButton.runRing(seconds: 0)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if let p = front.presentation() { front.transform = p.transform }
        front.removeAnimation(forKey: "drift")
        CATransaction.commit()
        driftLength = max(0, driftLength - (CACurrentMediaTime() - driftStarted))
        followers.forEach { $0.pause() }
        if !controlsActive { showBadge(symbol: "pause.fill", text: "Paused") }
        setPausedPill(visible: true)
        updatePauseButton()
    }

    /// Space again: carry on from where the photo stopped.
    private func resume() {
        guard paused else { return }
        paused = false
        startDrift(on: front, from: front.transform, duration: max(driftLength, 1))
        followers.forEach { $0.resume() }
        if !controlsActive { showBadge(symbol: "play.fill", text: "Resuming") }
        setPausedPill(visible: false)
        updatePauseButton()
        scheduleAdvance()
    }

    private func updatePauseButton() {
        pauseButton.setSymbol(paused ? "play.fill" : "pause.fill", accessibility: paused ? "Play" : "Pause")
        pauseButton.toolTip = paused ? "Play (Space)" : "Pause (Space)"
    }

    /// The badge in the middle of the screen: pops in, then fades away.
    private func showBadge(symbol: String, text: String) {
        let scale = window?.backingScaleFactor ?? 2
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        badgeIcon.contents = Self.symbolImage(symbol, pointSize: 48 * s, scale: scale)
        badgeIcon.contentsScale = scale
        badgeText.string = text
        badgeLayer.removeAllAnimations()
        badgeLayer.opacity = 0
        CATransaction.commit()

        let fadeAnim = CAKeyframeAnimation(keyPath: "opacity")
        fadeAnim.values = [0, 1, 1, 0]
        fadeAnim.keyTimes = [0, 0.12, 0.7, 1]
        let pop = CAKeyframeAnimation(keyPath: "transform.scale")
        pop.values = [0.8, 1.06, 1.0, 1.0, 0.96]
        pop.keyTimes = [0, 0.12, 0.2, 0.7, 1]
        let group = CAAnimationGroup()
        group.animations = [fadeAnim, pop]
        group.duration = 1.4
        badgeLayer.add(group, forKey: "badge")
    }

    private func setPausedPill(visible: Bool) {
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = visible ? 0.4 : 0.3
            pausedPill.animator().alphaValue = visible ? 1 : 0
        }
    }

    // MARK: Double-click to favorite

    /// Double-click: a big heart pops up and the photo joins Favorites
    /// (a double-click never removes one; the ♥ button or L does that).
    private func favoriteByDoubleClick() {
        guard let photo = current?.photo else { return }
        showHeartBurst()
        if !Favorites.shared.contains(photo.id) {
            Favorites.shared.toggle(photo)
            let n = Favorites.shared.count
            showSaveNote("Added to Favorites · \(n) \(n == 1 ? "photo" : "photos")", for: 3)
        }
    }

    /// The Instagram-style heart: springs up in the middle, then shrinks away.
    private func showHeartBurst() {
        let scale = window?.backingScaleFactor ?? 2
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        heartLayer.contents = Self.symbolImage("heart.fill", pointSize: 120 * s, scale: scale)
        heartLayer.contentsScale = scale
        heartLayer.removeAllAnimations()
        heartLayer.opacity = 0
        CATransaction.commit()

        let grow = CAKeyframeAnimation(keyPath: "transform.scale")
        grow.values = [0.2, 1.2, 0.92, 1.0, 1.0, 0.0]
        grow.keyTimes = [0, 0.14, 0.24, 0.32, 0.72, 1]
        grow.timingFunctions = [CAMediaTimingFunction(name: .easeOut), CAMediaTimingFunction(name: .easeInEaseOut),
                                CAMediaTimingFunction(name: .easeInEaseOut), CAMediaTimingFunction(name: .linear),
                                CAMediaTimingFunction(name: .easeIn)]
        let show = CAKeyframeAnimation(keyPath: "opacity")
        show.values = [0, 1, 1, 0]
        show.keyTimes = [0, 0.1, 0.8, 1]
        let group = CAAnimationGroup()
        group.animations = [grow, show]
        group.duration = 1.1
        heartLayer.add(group, forKey: "heart")
    }

    /// An SF Symbol drawn in white, at the screen's pixel density.
    private static func symbolImage(_ name: String, pointSize: CGFloat, scale: CGFloat) -> CGImage? {
        let cfg = NSImage.SymbolConfiguration(pointSize: pointSize * scale, weight: .regular)
            .applying(NSImage.SymbolConfiguration(paletteColors: [.white]))
        guard let img = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
            .withSymbolConfiguration(cfg) else { return nil }
        var rect = NSRect(origin: .zero, size: img.size)
        return img.cgImage(forProposedRect: &rect, context: nil, hints: nil)
    }

    // MARK: Saving

    /// Saves the photo on screen (full size, plus a Markdown note with its
    /// credits and links) to ~/Downloads/Pale Blue.
    private func saveCurrent() {
        guard let photo = current?.photo, !saving else { return }
        saving = true
        activateControls()
        showSaveNote("Saving…", for: nil)
        // The first save may make macOS ask for permission to use Downloads.
        // That question would be hidden behind the slideshow, so if writing
        // the files is still waiting a moment later, step the slideshow back
        // to let it show.
        var steppedBack = false
        let reveal = DispatchWorkItem { [weak self] in
            guard let self, self.saving else { return }
            steppedBack = true
            NSApp.windows.forEach { $0.level = .normal }
            NSApp.presentationOptions = []
            self.showSaveNote("Allow Pale Blue to use your Downloads folder to save", for: nil)
        }
        Saver.save(photo, writing: {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5, execute: reveal)
        }) { [weak self] outcome in
            reveal.cancel()
            if steppedBack {
                NSApp.windows.forEach { $0.level = .screenSaver; $0.orderFrontRegardless() }
                NSApp.presentationOptions = [.hideDock, .hideMenuBar]
                NSApp.activate(ignoringOtherApps: true)
                self?.window?.makeKeyAndOrderFront(nil)
            }
            guard let self else { return }
            self.saving = false
            self.activateControls()
            switch outcome {
            case .saved:
                self.saveButton.setSymbol("checkmark", accessibility: "Saved")
                self.showSaveNote("Saved to Downloads › Pale Blue", for: 3)
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
                    self?.saveButton.setSymbol("arrow.down.to.line", accessibility: "Save this photo to Downloads")
                }
            case .failed(let why):
                self.showSaveNote(why, for: 6)
            }
        }
    }

    // MARK: Favorites

    /// Adds the photo on screen to Favorites, or removes it (♥ button or L).
    private func toggleFavorite() {
        guard let photo = current?.photo else { return }
        activateControls()
        let on = Favorites.shared.toggle(photo)
        let n = Favorites.shared.count
        showSaveNote(on ? "Added to Favorites · \(n) \(n == 1 ? "photo" : "photos")" : "Removed from Favorites", for: 3)
    }

    // MARK: Not for me

    /// The 👎 button: shows (or hides) the two choices beside it.
    private func toggleNotForMe() {
        guard let photo = current?.photo else { return }
        activateControls()
        if !notForMeChoices.isHidden { notForMeChoices.isHidden = true; return }
        notForMeChoices.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let photoChoice = PillButton(title: "Hide this photo", size: 12 * s,
                                     accessibility: "Never show this photo again", arrow: false)
        photoChoice.action = { [weak self] in
            self?.notForMeChoices.isHidden = true
            self?.showSaveNote("Hidden: you won't see this photo again", for: 4)
            Hidden.shared.hide(photo: photo)
        }
        notForMeChoices.addArrangedSubview(photoChoice)
        if !photo.username.isEmpty {
            let byChoice = PillButton(title: "Hide all by \(photo.photographer)", size: 12 * s,
                                      accessibility: "Never show photos by \(photo.photographer) again", arrow: false)
            byChoice.action = { [weak self] in
                self?.notForMeChoices.isHidden = true
                self?.showSaveNote("Hidden: no more photos by \(photo.photographer)", for: 4)
                Hidden.shared.hide(photographerOf: photo)
            }
            notForMeChoices.addArrangedSubview(byChoice)
        }
        notForMeChoices.isHidden = false
    }

    /// Something was hidden: forget it in the ← → history, and move on if
    /// it's the photo on screen (on every display).
    private func dropHidden() {
        guard !isFollower, running else { return }
        let hidden = Hidden.shared
        let currentHidden = current.map { hidden.hides($0.photo) } ?? false
        let currentID = current?.photo.id
        shown.removeAll { hidden.hides($0.photo) }
        if currentHidden {
            shownIndex = shown.count - 1
            advance()
        } else {
            shownIndex = shown.lastIndex { $0.photo.id == currentID } ?? shown.count - 1
        }
    }

    /// The heart is filled in when the photo on screen is a favorite.
    private func updateHeart() {
        let on = current.map { Favorites.shared.contains($0.photo.id) } ?? false
        heartButton.setSymbol(on ? "heart.fill" : "heart",
                              accessibility: on ? "Remove from Favorites" : "Add to Favorites",
                              tint: on ? NSColor(srgbRed: 1, green: 0.35, blue: 0.43, alpha: 1) : .white)
        heartButton.toolTip = on ? "Remove from Favorites (L)" : "Add to Favorites (L)"
    }

    /// The small note beside the save button; `seconds` nil keeps it up.
    private func showSaveNote(_ text: String, for seconds: TimeInterval?) {
        saveNoteWork?.cancel()
        saveNote.attributedStringValue = Style.text(text, font: .systemFont(ofSize: 12 * s, weight: .regular), alpha: 0.9)
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.25
            saveNotePill.animator().alphaValue = 1
        }
        guard let seconds else { return }
        let w = DispatchWorkItem { [weak self] in
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.6
                self?.saveNotePill.animator().alphaValue = 0
            }
        }
        saveNoteWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: w)
    }

    private func toggleSettings() {
        if let panel = settingsPanel {
            panel.commit()
            panel.removeFromSuperview()
            settingsPanel = nil
            window?.makeFirstResponder(self)
            scheduleControlsHide(after: creditSeconds)
            return
        }
        var panel = SettingsPanel(scale: s, feed: feed)
        // Smaller on a short display, so all of it fits.
        let tall = panel.fittingSize.height
        if tall > bounds.height * 0.96 {
            panel = SettingsPanel(scale: s * bounds.height * 0.94 / tall, feed: feed)
        }
        panel.onClose = { [weak self] in self?.toggleSettings() }
        panel.translatesAutoresizingMaskIntoConstraints = false
        panel.alphaValue = 0
        addSubview(panel)
        NSLayoutConstraint.activate([
            panel.centerXAnchor.constraint(equalTo: centerXAnchor),
            panel.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
        settingsPanel = panel
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.3
            panel.animator().alphaValue = 1
        }
    }

    // MARK: Events

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let t = tracking { removeTrackingArea(t) }
        let t = NSTrackingArea(rect: .zero, options: [.mouseMoved, .activeAlways, .inVisibleRect],
                               owner: self, userInfo: nil)
        addTrackingArea(t)
        tracking = t
    }

    override func mouseMoved(with event: NSEvent) {
        if Bedtime.shared.asleep { return flashSleepNote() }
        // Just after a click hid the controls, the small wobble of the
        // mouse shouldn't bring them back; a real move does.
        if let p = hiddenByClickAt {
            let q = event.locationInWindow
            if hypot(q.x - p.x, q.y - p.y) < 40 * s { return }
            hiddenByClickAt = nil
        }
        activateControls()
    }

    // Only Esc ends the slideshow. A click on the photo (not on a control)
    // shows the controls, or fades them away if they're up.
    override func mouseDown(with event: NSEvent) {
        if Bedtime.shared.asleep { return flashSleepNote() }
        if settingsPanel != nil { toggleSettings(); return }
        singleClickWork?.cancel()
        if event.clickCount == 2 { favoriteByDoubleClick(); return }
        guard controlsActive else {
            hiddenByClickAt = nil
            activateControls()
            return
        }
        // Wait a moment in case this is the first click of a double-click.
        let at = event.locationInWindow
        let w = DispatchWorkItem { [weak self] in
            guard let self, self.controlsActive else { return }
            self.hiddenByClickAt = at
            self.deactivateControls(force: true, duration: 0.7)
        }
        singleClickWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + NSEvent.doubleClickInterval, execute: w)
    }

    private enum Key { static let esc: UInt16 = 53, left: UInt16 = 123, right: UInt16 = 124, space: UInt16 = 49 }

    override func keyDown(with event: NSEvent) {
        if Bedtime.shared.asleep {
            switch event.keyCode {
            case Key.esc: onDismiss?()
            case Key.space: Bedtime.shared.wakeForNow()
            default: flashSleepNote()
            }
            return
        }
        if settingsPanel != nil {
            if event.keyCode == Key.esc { toggleSettings() }
            return
        }
        switch event.keyCode {
        case Key.esc: onDismiss?()
        case Key.left: goBack()
        case Key.right: advance()
        case Key.space: togglePause()
        default:
            if event.charactersIgnoringModifiers?.lowercased() == "l" { toggleFavorite() } else { activateControls() }
        }
    }

    override func resetCursorRects() { addCursorRect(bounds, cursor: .arrow) }
}
