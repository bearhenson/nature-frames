// "Not for me": photos and photographers the viewer never wants to see
// again. The opposite of ♥ Favorites. Only the photo IDs and the
// photographers' Unsplash usernames (and names, for Settings) are kept, in
// the app's preferences; nothing is sent anywhere and it costs no requests.

import Foundation

final class Hidden {
    static let shared = Hidden()
    static let changed = Notification.Name("NatureFramesHiddenChanged")

    private let d = UserDefaults.standard
    /// Hidden photo IDs, newest last.
    private(set) var photoIDs: [String]
    /// Hidden photographers: Unsplash username → name, for Settings.
    private(set) var photographers: [String: String]

    private init() {
        photoIDs = d.stringArray(forKey: "HiddenPhotos") ?? []
        photographers = d.dictionary(forKey: "HiddenPhotographers") as? [String: String] ?? [:]
    }

    var isEmpty: Bool { photoIDs.isEmpty && photographers.isEmpty }

    /// True when the photo, or everything by its photographer, is hidden.
    func hides(_ photo: UPhoto) -> Bool {
        photographers[photo.username] != nil || photoIDs.contains(photo.id)
    }

    /// Never show this photo again (and drop it from Favorites).
    func hide(photo: UPhoto) {
        guard !photoIDs.contains(photo.id) else { return }
        photoIDs.append(photo.id)
        if photoIDs.count > 5000 { photoIDs.removeFirst(photoIDs.count - 5000) }
        d.set(photoIDs, forKey: "HiddenPhotos")
        if Favorites.shared.contains(photo.id) { Favorites.shared.toggle(photo) }
        post()
    }

    /// Never show photos by this photographer again.
    func hide(photographerOf photo: UPhoto) {
        guard !photo.username.isEmpty else { return hide(photo: photo) }
        photographers[photo.username] = photo.photographer
        d.set(photographers, forKey: "HiddenPhotographers")
        post()
    }

    /// Settings › "Show them again": forgets everything hidden.
    func clear() {
        photoIDs = []
        photographers = [:]
        d.removeObject(forKey: "HiddenPhotos")
        d.removeObject(forKey: "HiddenPhotographers")
        post()
    }

    /// "2 photos and 1 photographer hidden"
    var summary: String {
        func n(_ count: Int, _ one: String, _ many: String) -> String { "\(count) \(count == 1 ? one : many)" }
        var parts: [String] = []
        if !photoIDs.isEmpty { parts.append(n(photoIDs.count, "photo", "photos")) }
        if !photographers.isEmpty { parts.append(n(photographers.count, "photographer", "photographers")) }
        return parts.isEmpty ? "Nothing hidden" : parts.joined(separator: " and ") + " hidden"
    }

    private func post() { NotificationCenter.default.post(name: Self.changed, object: nil) }
}
