// Saves the photo on screen to ~/Downloads/Nature Frames: the full-size
// image, plus a Markdown note with its title, links to it and related images
// on Unsplash, the photographer's credit and profile, more photos in the
// same category, and where it was taken.
//
// Saving counts as a download under the Unsplash API guidelines, so it also
// tells Unsplash (the photo's download_location), which credits the
// photographer. That uses one API request.

import Foundation

enum Saver {
    enum Outcome {
        case saved(URL)       // the folder the files are in
        case failed(String)
    }

    static var folder: URL {
        FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Nature Frames", isDirectory: true)
    }

    /// Downloads the full-size photo and writes the image and its note.
    /// `writing` runs (on the main thread) once the download is done and the
    /// files are being written; `done` runs on the main thread at the end.
    static func save(_ photo: UPhoto, writing: @escaping () -> Void = {},
                     done: @escaping (Outcome) -> Void) {
        let urls = photo.json["urls"] as? [String: Any]
        guard let full = (urls?["full"] as? String) ?? (urls?["raw"] as? String),
              let url = URL(string: full) else {
            return done(.failed("This photo has no download link."))
        }
        Unsplash.shared.trackDownload(photo)
        Unsplash.shared.downloadImage(url) { data in
            guard let data else {
                return DispatchQueue.main.async { done(.failed(photo.isNASA ? "Couldn't download the image from NASA."
                                                          : "Couldn't download the photo from Unsplash.")) }
            }
            // Writing to Downloads can wait on macOS asking for permission
            // the first time, so it happens off the main thread.
            DispatchQueue.main.async(execute: writing)
            let result: Outcome
            do {
                let dir = folder
                try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                let base = fileBase(photo)
                try data.write(to: dir.appendingPathComponent(base + ".jpg"), options: .atomic)
                try note(photo, imageFile: base + ".jpg").write(to: dir.appendingPathComponent(base + ".md"),
                                                               atomically: true, encoding: .utf8)
                result = .saved(dir)
            } catch {
                result = .failed("Couldn't save to Downloads. Check System Settings → Privacy & Security → Files and Folders.")
            }
            DispatchQueue.main.async { done(result) }
        }
    }

    /// The note for one of NASA's images: its credit, its page at NASA, and
    /// NASA's media guidelines (most NASA imagery isn't copyrighted; an
    /// Astronomy Picture of the Day with a named owner belongs to them).
    static func nasaNote(_ photo: UPhoto, imageFile: String, date: Date) -> String {
        func text(_ s: String) -> String {
            s.replacingOccurrences(of: "[", with: "\\[").replacingOccurrences(of: "]", with: "\\]")
        }
        let title = text(photo.title)
        let source = (photo.json["nasa_source"] as? String) ?? "NASA"
        let day = DateFormatter.localizedString(from: date, dateStyle: .long, timeStyle: .none)
        var lines = [
            "# \(title)", "",
            "![\(title)](<\(imageFile)>)", "",
            "Image: \(text(photo.photographer)) · [\(source)](\(photo.profileURL))", "",
            "- **This image at NASA:** [\(title)](\(photo.pageURL))",
        ]
        if let wiki = photo.wikipediaURL {
            lines.append("- **Learn more:** [Wikipedia](\(wiki.absoluteString))")
        }
        if let about = photo.json["description"] as? String, !about.isEmpty {
            lines += ["", about.trimmingCharacters(in: .whitespacesAndNewlines), ""]
        }
        let owned = photo.photographer != "NASA" && (photo.json["nasa_kind"] as? String) == "apod"
        lines += [
            owned ? "- **Rights:** © \(text(photo.photographer)). Ask them before using it beyond personal viewing."
                  : "- **Rights:** NASA images are generally free to use with credit; see [NASA's media guidelines](https://www.nasa.gov/nasa-brand-center/images-and-media/).",
            "",
            "_Saved from Nature Frames on \(day)._",
            "",
        ]
        return lines.joined(separator: "\n")
    }

    /// "a-river-in-a-forest-by-jane-doe-AbC123"
    static func fileBase(_ photo: UPhoto) -> String {
        func slug(_ s: String, max: Int) -> String {
            let folded = s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current).lowercased()
            let words = folded.split { !$0.isLetter && !$0.isNumber }.joined(separator: "-")
            return String(words.prefix(max)).trimmingCharacters(in: CharacterSet(charactersIn: "-"))
        }
        let title = slug(photo.title, max: 50)
        let who = slug(photo.photographer, max: 30)
        let id = photo.id.replacingOccurrences(of: "/", with: "-")
        return [title.isEmpty ? "photo" : title, "by", who.isEmpty ? "unknown" : who, id]
            .joined(separator: "-")
    }

    /// The Markdown note saved next to the image.
    static func note(_ photo: UPhoto, imageFile: String, date: Date = Date()) -> String {
        if photo.isNASA { return nasaNote(photo, imageFile: imageFile, date: date) }
        func link(_ s: String) -> String { Unsplash.withUTM(s)?.absoluteString ?? s }
        // Markdown link text can't contain unescaped brackets.
        func text(_ s: String) -> String {
            s.replacingOccurrences(of: "[", with: "\\[").replacingOccurrences(of: "]", with: "\\]")
        }
        let title = text(photo.title)
        let name = text(photo.photographer)
        let unsplash = link("https://unsplash.com/")

        var category: (title: String, url: String)?
        if let slug = photo.sourceTopic ?? photo.topicSlugs.first,
           TopicStore.shared.title(for: slug) != nil {
            category = (TopicStore.shared.moreTitle(for: slug) + " on Unsplash", link(TopicStore.shared.pageURL(for: slug)))
        } else if let search = CreditView.searchSlug(photo.title) {
            category = ("More photos like this on Unsplash",
                        link("https://unsplash.com/s/photos/\(search)?license=free"))
        }

        let day = DateFormatter.localizedString(from: date, dateStyle: .long, timeStyle: .none)
        var lines = [
            "# \(title)",
            "",
            "![\(title)](<\(imageFile)>)",
            "",
            "Photo by [\(name)](\(link(photo.profileURL))) on [Unsplash](\(unsplash))",
            "",
            "- **This photo and related images:** [\(title) on Unsplash](\(link(photo.pageURL)))",
            "- **Photographer:** [\(name)](\(link(photo.profileURL))) (more of their work on Unsplash)",
        ]
        if let category {
            lines.append("- **Same category:** [\(category.title)](\(category.url))")
        }
        if let place = photo.location, let maps = place.mapsURL {
            lines.append("- **Taken in:** [\(text(place.name))](\(maps.absoluteString)) (Google Maps)")
        } else if let (place, guess) = LocationGuesser.shared.guess(for: photo), let maps = place.mapsURL {
            var note = "- **Taken in (best guess):** [\(guess.lead) \(text(place.name))](\(maps.absoluteString)) (Google Maps), "
                + "\(guess.confidenceText). The photographer gave no location; Nature Frames guessed it, so it may be wrong."
            if let clues = guess.clues, !clues.isEmpty {
                note += " Clues: " + clues.map { text($0) }.joined(separator: "; ") + "."
            }
            lines.append(note)
        }
        lines += [
            "- **License:** [Unsplash License](\(link("https://unsplash.com/license"))): free to use; credit appreciated",
            "",
            "_Saved from Nature Frames on \(day)._",
            "",
        ]
        return lines.joined(separator: "\n")
    }
}
