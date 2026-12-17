// Pale Blue used to be called Nature Frames. On the first launch after the
// rename, this moves the app's own folders to their new names so Favorites,
// the photo cache, the ← history and location guesses all carry over:
//   ~/Library/Application Support/Nature Frames  ->  .../Pale Blue
//   ~/Library/Caches/Nature Frames               ->  .../Pale Blue
// Photos you saved in ~/Downloads/Nature Frames are yours, so they stay put.
// Settings need no move: the preferences domain (local.natureframes) is kept.

import Foundation

enum Rebrand {
    static let oldName = "Nature Frames"
    static let newName = "Pale Blue"

    static func migrateFolders() {
        let fm = FileManager.default
        for dir in [FileManager.SearchPathDirectory.applicationSupportDirectory, .cachesDirectory] {
            guard let base = fm.urls(for: dir, in: .userDomainMask).first else { continue }
            let old = base.appendingPathComponent(oldName, isDirectory: true)
            let new = base.appendingPathComponent(newName, isDirectory: true)
            guard fm.fileExists(atPath: old.path), !fm.fileExists(atPath: new.path) else { continue }
            try? fm.moveItem(at: old, to: new)
        }
    }
}
