// The Settings panel, shown over the slideshow from the gear button:
// photo duration, idle start time, play time, Unsplash categories (topics), transition
// and photo filter.
// The access key field is hidden for now (see `showKeyField`); the key comes
// from the project's .env file.

import AppKit

final class SettingsPanel: NSVisualEffectView {
    /// Set to true to show the Unsplash access key field again.
    static let showKeyField = false

    var onClose: (() -> Void)?

    private let feed: Feed
    private let s: CGFloat
    private let durationSlider = NSSlider()
    private let durationValue = NSTextField(labelWithString: "")
    private let idlePopup = NSPopUpButton()
    private var idleValues: [Double] = []
    private let playPopup = NSPopUpButton()
    private var playValues: [Double] = []
    private let topicsBox = NSStackView()
    private var topicChecks: [(slug: String, button: NSButton)] = []
    private let searchField = NSTextField()
    private let filterControl: NSSegmentedControl
    private let transitionControl: NSSegmentedControl
    private let clockControl: NSSegmentedControl
    private let keyField = NSSecureTextField()
    private let keyStatus = NSTextField(labelWithString: "")
    private var applyTopicsWork: DispatchWorkItem?

    init(scale: CGFloat, feed: Feed) {
        self.feed = feed
        s = max(0.8, min(scale, 1.4))
        filterControl = NSSegmentedControl(labels: PhotoFilter.allCases.map(\.title),
                                           trackingMode: .selectOne, target: nil, action: nil)
        transitionControl = NSSegmentedControl(labels: PhotoTransition.allCases.map(\.title),
                                               trackingMode: .selectOne, target: nil, action: nil)
        clockControl = NSSegmentedControl(labels: ClockStyle.allCases.map(\.title),
                                          trackingMode: .selectOne, target: nil, action: nil)
        super.init(frame: .zero)
        material = .hudWindow
        blendingMode = .withinWindow
        state = .active
        appearance = NSAppearance(named: .darkAqua)
        wantsLayer = true
        layer?.cornerRadius = 20
        layer?.cornerCurve = .continuous
        layer?.masksToBounds = true
        layer?.borderWidth = 1
        layer?.borderColor = NSColor.white.withAlphaComponent(0.12).cgColor
        build()
    }

    required init?(coder: NSCoder) { fatalError() }

    // Clicks inside the panel stay in the panel.
    override func mouseDown(with event: NSEvent) {}
    override func cancelOperation(_ sender: Any?) { onClose?() }

    private func header(_ text: String, _ note: String? = nil) -> NSView {
        let title = NSTextField(labelWithString: text)
        title.font = .systemFont(ofSize: 13 * s, weight: .semibold)
        title.textColor = .white
        guard let note else { return title }
        let n = NSTextField(labelWithString: note)
        n.font = .systemFont(ofSize: 11.5 * s)
        n.textColor = .secondaryLabelColor
        let row = NSStackView(views: [title, n])
        row.spacing = 8
        row.alignment = .firstBaseline
        return row
    }

    private func build() {
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10 * s
        stack.edgeInsets = NSEdgeInsets(top: 26 * s, left: 30 * s, bottom: 24 * s, right: 30 * s)
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
            widthAnchor.constraint(equalToConstant: 660 * s),
        ])

        let title = NSTextField(labelWithString: "Settings")
        title.font = Style.serif(26 * s, .regular)
        title.textColor = .white
        stack.addArrangedSubview(title)
        stack.setCustomSpacing(18 * s, after: title)

        // Duration
        stack.addArrangedSubview(header("Time on each photo"))
        // The slider moves through the steps in Settings.durationSteps (its
        // value is the step's position), so it snaps to each time.
        let steps = Settings.durationSteps
        durationSlider.minValue = 0
        durationSlider.maxValue = Double(steps.count - 1)
        durationSlider.numberOfTickMarks = steps.count
        durationSlider.allowsTickMarkValuesOnly = true
        durationSlider.doubleValue = Double(Settings.nearestDurationStep(Settings.shared.duration))
        durationSlider.isContinuous = true
        durationSlider.target = self
        durationSlider.action = #selector(durationChanged)
        durationSlider.controlSize = .regular
        durationSlider.widthAnchor.constraint(equalToConstant: 460 * s).isActive = true
        durationValue.font = .monospacedDigitSystemFont(ofSize: 13 * s, weight: .regular)
        durationValue.textColor = .white
        updateDurationLabel()
        let durRow = NSStackView(views: [durationSlider, durationValue])
        durRow.spacing = 14 * s
        stack.addArrangedSubview(durRow)
        stack.setCustomSpacing(20 * s, after: durRow)

        // Idle start and play time, side by side
        var choices = Settings.idleChoices
        let current = Settings.shared.idleSeconds
        if !choices.contains(where: { $0.seconds == current }) {
            // A custom time (from ./install.sh) stays selectable.
            let title = current < 60 ? "\(Int(current)) seconds" : "\(Int(current / 60)) min \(Int(current) % 60) s"
            choices.insert((current, title), at: choices.firstIndex { $0.seconds == 0 || $0.seconds > current } ?? 0)
        }
        idleValues = choices.map(\.seconds)
        idlePopup.addItems(withTitles: choices.map(\.title))
        idlePopup.selectItem(at: idleValues.firstIndex(of: current) ?? 1)
        idlePopup.font = .systemFont(ofSize: 13 * s)
        idlePopup.target = self
        idlePopup.action = #selector(idleChanged)

        var plays = Settings.playChoices
        let playing = Settings.shared.playMinutes
        if !plays.contains(where: { $0.minutes == playing }) {
            plays.insert((playing, "\(Int(playing)) minutes"), at: plays.firstIndex { $0.minutes == 0 || $0.minutes > playing } ?? 0)
        }
        playValues = plays.map(\.minutes)
        playPopup.addItems(withTitles: plays.map(\.title))
        playPopup.selectItem(at: playValues.firstIndex(of: playing) ?? 1)
        playPopup.font = .systemFont(ofSize: 13 * s)
        playPopup.target = self
        playPopup.action = #selector(playChanged)

        func column(_ head: NSView, _ popup: NSView) -> NSStackView {
            let c = NSStackView(views: [head, popup])
            c.orientation = .vertical
            c.alignment = .leading
            c.spacing = 10 * s
            c.widthAnchor.constraint(equalToConstant: 290 * s).isActive = true
            return c
        }
        let timing = NSStackView(views: [
            column(header("Start automatically", "when idle for"), idlePopup),
            column(header("Play for", "then the Mac's screen saver or sleep"), playPopup),
        ])
        timing.alignment = .top
        timing.spacing = 20 * s
        stack.addArrangedSubview(timing)
        stack.setCustomSpacing(20 * s, after: timing)

        // Categories
        stack.addArrangedSubview(header("Categories", "Unsplash topics · ♥ Favorites: photos you loved · none checked shows any photo"))
        topicsBox.orientation = .vertical
        topicsBox.alignment = .leading
        stack.addArrangedSubview(topicsBox)
        stack.setCustomSpacing(20 * s, after: topicsBox)
        let loading = NSTextField(labelWithString: "Loading categories from Unsplash…")
        loading.textColor = .secondaryLabelColor
        topicsBox.addArrangedSubview(loading)
        TopicStore.shared.refresh { [weak self] topics in self?.showTopics(topics) }

        // Your own category: any word, searched on Unsplash like the others.
        searchField.placeholderString = "Add your own: any word, such as lighthouses or foxes"
        searchField.font = .systemFont(ofSize: 12.5 * s)
        searchField.target = self
        searchField.action = #selector(addSearch)
        searchField.widthAnchor.constraint(equalToConstant: 380 * s).isActive = true
        let addButton = NSButton(title: "Add", target: self, action: #selector(addSearch))
        addButton.bezelStyle = .rounded
        let searchRow = NSStackView(views: [searchField, addButton])
        searchRow.spacing = 8 * s
        stack.addArrangedSubview(searchRow)
        stack.setCustomSpacing(20 * s, after: searchRow)
        stack.setCustomSpacing(10 * s, after: topicsBox)

        // Transition
        stack.addArrangedSubview(header("Transition", "how one photo gives way to the next"))
        transitionControl.selectedSegment = PhotoTransition.allCases.firstIndex(of: Settings.shared.transition) ?? 0
        transitionControl.target = self
        transitionControl.action = #selector(transitionChanged)
        transitionControl.segmentDistribution = .fillEqually
        transitionControl.widthAnchor.constraint(equalToConstant: 600 * s).isActive = true
        stack.addArrangedSubview(transitionControl)
        stack.setCustomSpacing(20 * s, after: transitionControl)

        // Filter
        stack.addArrangedSubview(header("Filter"))
        filterControl.selectedSegment = PhotoFilter.allCases.firstIndex(of: Settings.shared.filter) ?? 0
        filterControl.target = self
        filterControl.action = #selector(filterChanged)
        filterControl.segmentDistribution = .fillEqually
        filterControl.widthAnchor.constraint(equalToConstant: 600 * s).isActive = true
        stack.addArrangedSubview(filterControl)
        stack.setCustomSpacing(20 * s, after: filterControl)

        // Clock
        stack.addArrangedSubview(header("Clock", "in the bottom-right corner"))
        clockControl.selectedSegment = ClockStyle.allCases.firstIndex(of: Settings.shared.clock) ?? 0
        clockControl.target = self
        clockControl.action = #selector(clockChanged)
        clockControl.segmentDistribution = .fillEqually
        clockControl.widthAnchor.constraint(equalToConstant: 360 * s).isActive = true
        stack.addArrangedSubview(clockControl)
        stack.setCustomSpacing(22 * s, after: clockControl)

        // Access key (hidden for now)
        if Self.showKeyField {
        stack.addArrangedSubview(header("Unsplash access key"))
        keyField.placeholderString = Unsplash.shared.key == nil
            ? "Paste your Unsplash Access Key"
            : "Using your saved key · paste a new one to replace it"
        keyField.widthAnchor.constraint(equalToConstant: 600 * s).isActive = true
        keyField.target = self
        keyField.action = #selector(done)
        stack.addArrangedSubview(keyField)
        keyStatus.font = .systemFont(ofSize: 11.5 * s)
        keyStatus.textColor = .secondaryLabelColor
        updateKeyStatus()
        stack.addArrangedSubview(keyStatus)
        stack.setCustomSpacing(22 * s, after: keyStatus)
        }

        // Done
        let doneButton = NSButton(title: "Done", target: self, action: #selector(done))
        doneButton.keyEquivalent = "\r"
        doneButton.bezelStyle = .rounded
        doneButton.controlSize = .large
        let spacer = NSView()
        let buttons = NSStackView(views: [spacer, doneButton])
        buttons.translatesAutoresizingMaskIntoConstraints = false
        stack.addArrangedSubview(buttons)
        buttons.widthAnchor.constraint(equalToConstant: 600 * s).isActive = true
    }

    private func showTopics(_ topics: [Topic]) {
        topicsBox.arrangedSubviews.forEach { $0.removeFromSuperview() }
        topicChecks.removeAll()
        guard !topics.isEmpty else {
            let l = NSTextField(labelWithString: Unsplash.shared.key == nil
                                ? "No Unsplash access key found, so categories can't load."
                                : "Couldn't load categories from Unsplash. Try again later.")
            l.textColor = .secondaryLabelColor
            topicsBox.addArrangedSubview(l)
            return
        }
        let selected = Set(Settings.shared.topicSlugs)
        let columns = 4
        let grid = NSGridView()
        grid.rowSpacing = 7 * s
        grid.columnSpacing = 14 * s
        var row: [NSView] = []
        // Favorites first, then the Unsplash topics A to Z.
        let n = Favorites.shared.count
        let favorites = Topic(id: Favorites.slug, slug: Favorites.slug,
                              title: n == 0 ? "♥ Favorites (none yet)" : "♥ Favorites (\(n))")
        // Then the viewer's own searches, most recent first.
        let searches = Settings.shared.searches.map {
            Topic(id: Settings.searchPrefix + $0, slug: Settings.searchPrefix + $0, title: "🔍 " + $0)
        }
        for t in [favorites] + searches + topics.sorted(by: { $0.title < $1.title }) {
            let b = NSButton(checkboxWithTitle: t.title, target: self, action: #selector(topicsChanged))
            if t.slug.hasPrefix(Settings.searchPrefix) {
                b.toolTip = "Photos found on Unsplash for “\(t.title.dropFirst(2))”"
            }
            if t.slug == Favorites.slug {
                b.toolTip = n == 0 ? "Click ♥ on a photo (or press L) to add it to Favorites"
                                   : "Show the photos you added with ♥"
            }
            b.state = selected.contains(t.slug) ? .on : .off
            b.font = .systemFont(ofSize: 12.5 * s)
            b.widthAnchor.constraint(equalToConstant: 138 * s).isActive = true
            b.lineBreakMode = .byTruncatingTail
            topicChecks.append((t.slug, b))
            row.append(b)
            if row.count == columns { grid.addRow(with: row); row = [] }
        }
        if !row.isEmpty {
            while row.count < columns { row.append(NSView()) }
            grid.addRow(with: row)
        }
        topicsBox.addArrangedSubview(grid)
    }

    private var durationStepValue: Double {
        let steps = Settings.durationSteps
        return steps[max(0, min(steps.count - 1, Int(durationSlider.doubleValue.rounded())))]
    }

    private func updateDurationLabel() {
        durationValue.stringValue = Settings.durationTitle(durationStepValue)
    }

    private func updateKeyStatus() {
        var text = Unsplash.shared.keySource
        if let n = Unsplash.shared.remaining { text += " · \(n) API requests left this hour" }
        keyStatus.stringValue = text
    }

    @objc private func durationChanged() {
        updateDurationLabel()
        let v = durationStepValue
        if v != Settings.shared.duration { Settings.shared.duration = v }
    }

    @objc private func playChanged() {
        let i = playPopup.indexOfSelectedItem
        if playValues.indices.contains(i) { Settings.shared.playMinutes = playValues[i] }
    }

    @objc private func idleChanged() {
        let i = idlePopup.indexOfSelectedItem
        if idleValues.indices.contains(i) { Settings.shared.idleSeconds = idleValues[i] }
    }

    @objc private func transitionChanged() {
        let i = transitionControl.selectedSegment
        if PhotoTransition.allCases.indices.contains(i) { Settings.shared.transition = PhotoTransition.allCases[i] }
    }

    @objc private func filterChanged() {
        let i = filterControl.selectedSegment
        if PhotoFilter.allCases.indices.contains(i) { Settings.shared.filter = PhotoFilter.allCases[i] }
    }

    @objc private func clockChanged() {
        let i = clockControl.selectedSegment
        if ClockStyle.allCases.indices.contains(i) { Settings.shared.clock = ClockStyle.allCases[i] }
    }

    @objc private func done() { onClose?() }

    /// Adds the words in the search field as a category, ticked, and shows
    /// photos for it right away. The last 8 searches stay in the list.
    @objc private func addSearch() {
        let words = searchField.stringValue.lowercased()
            .split { $0.isWhitespace }.joined(separator: " ")
        guard !words.isEmpty else { return }
        let term = String(words.prefix(40))
        searchField.stringValue = ""
        applyTopics()  // keep any boxes just ticked
        Settings.shared.searches = [term] + Settings.shared.searches.filter { $0 != term }
        let slug = Settings.searchPrefix + term
        var chosen = Settings.shared.topicSlugs.filter { slug != $0 }
        // A search dropped from the list is no longer chosen either.
        chosen.removeAll { $0.hasPrefix(Settings.searchPrefix) && !Settings.shared.searches.contains(String($0.dropFirst(Settings.searchPrefix.count))) }
        Settings.shared.topicSlugs = chosen + [slug]
        showTopics(TopicStore.shared.topics)
    }

    /// A category was checked or unchecked: switch the slideshow to the new
    /// categories right away. Clicks within a moment of each other are
    /// applied together, so ticking several boxes costs one API request.
    @objc private func topicsChanged() {
        applyTopicsWork?.cancel()
        let w = DispatchWorkItem { [weak self] in self?.applyTopics() }
        applyTopicsWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6, execute: w)
    }

    /// Returns true if the categories changed.
    @discardableResult
    private func applyTopics() -> Bool {
        applyTopicsWork?.cancel()
        applyTopicsWork = nil
        guard !topicChecks.isEmpty else { return false }
        let chosen = topicChecks.filter { $0.button.state == .on }.map(\.slug)
        guard Set(chosen) != Set(Settings.shared.topicSlugs) else { return false }
        Settings.shared.topicSlugs = chosen  // the feed and slideshow switch over
        return true
    }

    /// Runs when the panel closes: applies anything still waiting.
    func commit() {
        let newKey = keyField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if !newKey.isEmpty { Unsplash.saveKey(newKey) }
        if applyTopics() { return }
        if !newKey.isEmpty {
            feed.reset()
            TopicStore.shared.refresh { _ in }
        }
    }
}
