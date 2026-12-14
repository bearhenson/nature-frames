// The sleep schedule (Settings › Sleep overnight): between the chosen
// times the slideshow shows only black and loads no photos, then carries on
// in the morning. Space shows photos anyway until the morning, and so does
// a start from the menu-bar button.

import Foundation

final class Bedtime {
    static let shared = Bedtime()
    static let changed = Notification.Name("NatureFramesBedtimeChanged")

    /// True while the screen should be black.
    private(set) var asleep = false
    /// Photos anyway, until this night's sleep time is over.
    private var awakeForNow = false
    private var timer: Timer?

    /// `awake`: started on purpose (the menu-bar button), so photos show
    /// even at night.
    func start(awake: Bool) {
        awakeForNow = awake
        update()
        let t = Timer(timeInterval: 20, repeats: true) { [weak self] _ in self?.update() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
        NotificationCenter.default.addObserver(forName: Settings.sleepChanged, object: nil, queue: .main) {
            [weak self] _ in self?.update()
        }
    }

    /// Space while asleep: show photos until the morning.
    func wakeForNow() {
        awakeForNow = true
        update()
    }

    private func update() {
        let night = Settings.shared.isSleepTime()
        if !night { awakeForNow = false }
        let now = night && !awakeForNow
        guard now != asleep else { return }
        asleep = now
        NotificationCenter.default.post(name: Self.changed, object: nil)
    }

    /// "7:00 AM": when the photos come back.
    var wakeTimeText: String {
        let m = Settings.shared.sleepUntil
        let date = Calendar.current.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: Date()) ?? Date()
        let f = DateFormatter()
        f.timeStyle = .short
        f.dateStyle = .none
        return f.string(from: date)
    }
}
