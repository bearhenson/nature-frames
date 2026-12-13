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

    init(title: String? = nil, symbol: String? = nil, size: CGFloat, accessibility: String) {
        round = title == nil
        self.size = size
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerCurve = .continuous
        layer?.borderWidth = 1
        setHover(false)

        let content: NSView
        if let title {
            content = Style.label(Style.text(title + "  ↗", font: .systemFont(ofSize: size, weight: .medium)))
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

    // The whole line is one target, so clicks on the icon or text both count.
    override func hitTest(_ point: NSPoint) -> NSView? {
        frame.contains(point) ? self : nil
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
        if hit === self || hit === stack { return nil }
        if let hit, linkRow.alphaValue < 0.05, hit.isDescendant(of: linkRow) { return nil }
        return hit
    }

    func show(_ photo: UPhoto) {
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        linkRow.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let s = scale

        let selected = Settings.shared.topicSlugs
        let topicSlug = photo.sourceTopic ?? photo.topicSlugs.first { selected.contains($0) } ?? photo.topicSlugs.first
        let topicTitle = topicSlug.flatMap { TopicStore.shared.title(for: $0) }

        var kickerText = topicTitle ?? "Unsplash"
        if photo.fromFavorites { kickerText = topicTitle.map { "♥ Favorites · \($0)" } ?? "♥ Favorites" }
        let kicker = Style.label(Style.text(kickerText.uppercased(),
                                            font: .systemFont(ofSize: 12 * s, weight: .semibold),
                                            alpha: 0.75, kern: 2.4 * s))
        let title = Style.label(Style.text(photo.title, font: Style.serif(34 * s, .regular)))
        let byline = Style.label(Style.text("Photo by \(photo.photographer) on Unsplash",
                                            font: .systemFont(ofSize: 16 * s, weight: .regular), alpha: 0.9))
        stack.addArrangedSubview(kicker)
        stack.addArrangedSubview(title)
        stack.addArrangedSubview(byline)
        stack.setCustomSpacing(10 * s, after: kicker)
        var lastLine: NSView = byline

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
                + "for a best guess from the photo. Each guess uses your Anthropic API key "
                + "and costs a fraction of a cent; nothing is sent unless you click."
            ask.action = { [weak self] in self?.onGuess?(photo) }
            guessLine = ask
        case .asking?:
            guessLine = Style.label(Style.text("Looking at the photo for clues…",
                                               font: .systemFont(ofSize: 15 * s, weight: .regular), alpha: 0.75))
        case .noGuess?:
            guessLine = Style.label(Style.text("No location given · Claude couldn't tell from the photo",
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
        if case .guessed(let g)? = guessState { place = g }
        if let place, let maps = place.mapsURL {
            let text = place.guessed ? "Best guess: \(place.name) · no location given" : place.name
            let link = TextLink(symbol: place.guessed ? "questionmark.circle" : "mappin.and.ellipse", text: text,
                                font: .systemFont(ofSize: 15 * s, weight: .regular),
                                accessibility: place.guessed
                                    ? "Best guess: \(place.name). The photographer gave no location. Open in Google Maps"
                                    : "\(place.name), open in Google Maps")
            link.toolTip = place.guessed
                ? "The photographer gave no location. This is a best guess from looking at the photo. Open in Google Maps"
                : "Open in Google Maps"
            link.action = { [weak self] in self?.onOpen?(maps) }
            stack.addArrangedSubview(link)
            stack.setCustomSpacing(8 * s, after: byline)
            lastLine = link
        }

        var links: [(String, URL?)] = [
            ("More by \(photo.photographer)", Unsplash.withUTM(photo.profileURL)),
            ("This photo & related images", Unsplash.withUTM(photo.pageURL)),
        ]
        if let topicSlug, topicTitle != nil {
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
    private let fade: TimeInterval = 2.0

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
    private let saveNote = NSTextField(labelWithString: "")
    private let saveNotePill = NSView()
    private var saving = false
    private var saveNoteWork: DispatchWorkItem?
    private let statusLabel = NSTextField(wrappingLabelWithString: "")
    private var settingsPanel: SettingsPanel?

    private var current: Feed.Item?
    /// Photos already shown on this screen, for the arrow keys.
    private var shown: [Feed.Item] = []
    private var shownIndex = -1
    private let shownLimit = 12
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
        let hint = Style.label(Style.text("Press Esc to exit   ·   ← → previous / next photo   ·   L ♥ favorite",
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
        chrome.alphaValue = 0
        chrome.translatesAutoresizingMaskIntoConstraints = false
        addSubview(chrome)

        statusLabel.attributedStringValue = Style.text("", font: .systemFont(ofSize: 18 * s))
        statusLabel.alignment = .center
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        statusLabel.isHidden = true
        addSubview(statusLabel)

        NSLayoutConstraint.activate([
            chrome.topAnchor.constraint(equalTo: topAnchor, constant: 28 * s),
            chrome.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -32 * s),
            statusLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            statusLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            statusLabel.widthAnchor.constraint(lessThanOrEqualToConstant: 620 * s),
        ])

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
        nc.addObserver(forName: Settings.topicsChanged, object: nil, queue: .main) { [weak self] _ in
            self?.switchCategories()
        }
        nc.addObserver(forName: Feed.statusChanged, object: feed, queue: .main) { [weak self] _ in
            self?.updateStatus()
        }
        nc.addObserver(forName: Favorites.changed, object: nil, queue: .main) { [weak self] _ in
            self?.updateHeart()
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
        for l in [front, back] {
            l.bounds = CGRect(origin: .zero, size: bounds.size)
            l.position = CGPoint(x: bounds.midX, y: bounds.midY)
        }
        shade.frame = bounds
        CATransaction.commit()
    }

    // MARK: Running

    func start() {
        guard !running else { return }
        running = true
        let scale = window?.backingScaleFactor ?? 2
        feed.target = CGSize(width: bounds.width * scale, height: bounds.height * scale)
        updateStatus()
        advance()
        flashHint()
        // NF_TEST_SAVE=1 shows the controls and presses Save on the first photo (for testing).
        if ProcessInfo.processInfo.environment["NF_TEST_SAVE"] != nil {
            DispatchQueue.main.asyncAfter(deadline: .now() + 6) { [weak self] in self?.saveCurrent() }
        }
        // NF_OPEN_SETTINGS=1 opens Settings at launch (for testing and screenshots).
        if ProcessInfo.processInfo.environment["NF_OPEN_SETTINGS"] != nil {
            DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [weak self] in
                self?.activateControls()
                if self?.settingsPanel == nil { self?.toggleSettings() }
            }
        }
    }

    func stop() {
        running = false
        advanceTimer?.invalidate()
        advanceTimer = nil
    }

    /// Next photo: forward through photos already shown (after going back
    /// with ←), otherwise a new one from the feed.
    private func advance() {
        guard running else { return }
        if shownIndex < shown.count - 1 {
            shownIndex += 1
            show(shown[shownIndex])
            return
        }
        guard !loadingNext else { return }
        loadingNext = true
        feed.next { [weak self] item in
            guard let self else { return }
            self.loadingNext = false
            guard self.running else { return }
            self.shown.append(item)
            if self.shown.count > self.shownLimit { self.shown.removeFirst(self.shown.count - self.shownLimit) }
            self.shownIndex = self.shown.count - 1
            self.show(item)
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
        guard running, shownIndex > 0 else { return }
        shownIndex -= 1
        show(shown[shownIndex], backward: true)
    }

    private func show(_ item: Feed.Item, backward: Bool = false) {
        let filter = Settings.shared.filter
        DispatchQueue.global(qos: .userInitiated).async {
            let image = Filters.apply(filter, to: item.image)
            DispatchQueue.main.async {
                guard self.running else { return }
                self.present(item, image, backward: backward)
                self.scheduleAdvance()
            }
        }
    }

    private func scheduleAdvance() {
        guard running, current != nil else { return }
        advanceTimer?.invalidate()
        let t = Timer(timeInterval: Settings.shared.duration, repeats: false) { [weak self] _ in self?.advance() }
        RunLoop.main.add(t, forMode: .common)
        advanceTimer = t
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
        statusLabel.isHidden = text == nil
    }

    // MARK: Presenting photos

    /// Shows a photo with the transition chosen in Settings. `backward`
    /// (going back with ←) makes Slide and Push come in from the left.
    private func present(_ item: Feed.Item, _ image: CGImage, backward: Bool = false) {
        current = item
        updateStatus()
        updateHeart()
        let incoming = back
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        incoming.removeAllAnimations()
        incoming.contents = image
        incoming.transform = CATransform3DIdentity
        incoming.bounds = CGRect(origin: .zero, size: bounds.size)
        incoming.position = CGPoint(x: bounds.midX, y: bounds.midY)
        incoming.zPosition = 1
        front.zPosition = 0
        CATransaction.commit()

        // Slow drift: a gentle zoom toward a random point.
        let zoom: CGFloat = 1.08
        let dx = CGFloat.random(in: -0.022...0.022) * bounds.width
        let dy = CGFloat.random(in: -0.022...0.022) * bounds.height
        let end = CATransform3DTranslate(CATransform3DMakeScale(zoom, zoom, 1), dx, dy, 0)
        let drift = CABasicAnimation(keyPath: "transform")
        drift.fromValue = CATransform3DIdentity
        drift.toValue = end
        drift.duration = Settings.shared.duration + fade + 1
        incoming.transform = end
        incoming.add(drift, forKey: "drift")

        let outgoing = front
        let length = transition(from: outgoing, to: incoming, backward: backward)
        DispatchQueue.main.asyncAfter(deadline: .now() + length) { [weak self] in
            guard let self else { return }
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            if outgoing !== self.front {
                outgoing.opacity = 0
                outgoing.removeAnimation(forKey: "move")
                outgoing.position = CGPoint(x: self.bounds.midX, y: self.bounds.midY)
            }
            CATransaction.commit()
        }
        front = incoming
        back = outgoing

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

        switch Settings.shared.transition {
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
        }
        scheduleControlsHide(after: creditSeconds)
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

    private func deactivateControls() {
        // Stay up while Settings is open or the pointer rests on a control.
        if settingsPanel != nil || saving || pointerOverControls() {
            scheduleControlsHide(after: 1)
            return
        }
        controlsActive = false
        setOverlay(visible: false, duration: 1.6)
        credit.setLinksVisible(false, duration: 1.6)
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 1.6
            chrome.animator().alphaValue = 0
        }
        NSCursor.setHiddenUntilMouseMoves(true)
    }

    private func pointerOverControls() -> Bool {
        guard let window else { return false }
        let p = convert(window.mouseLocationOutsideOfEventStream, from: nil)
        let creditRect = credit.convert(credit.stack.frame, to: self).insetBy(dx: -20, dy: -20)
        return creditRect.contains(p) || chrome.frame.insetBy(dx: -20, dy: -20).contains(p)
    }

    // MARK: Saving

    /// Saves the photo on screen (full size, plus a Markdown note with its
    /// credits and links) to ~/Downloads/Nature Frames.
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
            self.showSaveNote("Allow Nature Frames to use your Downloads folder to save", for: nil)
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
                self.showSaveNote("Saved to Downloads › Nature Frames", for: 3)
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
        let panel = SettingsPanel(scale: s, feed: feed)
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

    override func mouseMoved(with event: NSEvent) { activateControls() }

    // Only Esc ends the slideshow. Clicks and other keys just show the controls.
    override func mouseDown(with event: NSEvent) {
        if settingsPanel != nil { toggleSettings(); return }
        activateControls()
    }

    private enum Key { static let esc: UInt16 = 53, left: UInt16 = 123, right: UInt16 = 124 }

    override func keyDown(with event: NSEvent) {
        if settingsPanel != nil {
            if event.keyCode == Key.esc { toggleSettings() }
            return
        }
        switch event.keyCode {
        case Key.esc: onDismiss?()
        case Key.left: goBack()
        case Key.right: advance()
        default:
            if event.charactersIgnoringModifiers?.lowercased() == "l" { toggleFavorite() } else { activateControls() }
        }
    }

    override func resetCursorRects() { addCursorRect(bounds, cursor: .arrow) }
}
