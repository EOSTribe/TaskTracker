import Foundation
import UniformTypeIdentifiers

// MARK: - To-dos ("Дела")

/// A one-off to-do: a title, a date and comments. Checked off once; no reminders.
struct TodoItem: Codable, Hashable, Identifiable {
    var id = UUID()
    var title: String = ""
    var day: Day = .today
    var notes: String = ""
    var isDone = false
    var doneAt: Date? = nil
    var createdAt = Date()
}

// MARK: - Meditations

/// A named folder of files and links (videos, audio, documents, web pages).
struct Meditation: Codable, Hashable, Identifiable {
    var id = UUID()
    var title: String = ""
    var items: [MeditationItem] = []
    var createdAt = Date()

    var storedFiles: [String] { items.compactMap(\.storedFile) }
}

/// One entry in a meditation folder: either a file copied into the app, or a web link.
struct MeditationItem: Codable, Hashable, Identifiable {
    var id = UUID()
    var title: String
    /// File name inside `MediaStore`, for files.
    var storedFile: String? = nil
    /// Web address, for links.
    var link: String? = nil

    var linkURL: URL? { link.flatMap(VideoLink.normalized) }

    var contentType: UTType? {
        guard let storedFile else { return nil }
        return UTType(filenameExtension: (storedFile as NSString).pathExtension)
    }

    /// Video and audio play in the built-in player; everything else opens in Quick Look.
    var isPlayable: Bool { contentType?.conforms(to: .audiovisualContent) ?? false }

    var symbol: String {
        if link != nil {
            let host = linkURL?.host() ?? ""
            return host.contains("youtu") ? "play.rectangle.fill" : "link"
        }
        guard let type = contentType else { return "doc.fill" }
        if type.conforms(to: .movie) || type.conforms(to: .video) { return "film.fill" }
        if type.conforms(to: .audio) { return "waveform" }
        if type.conforms(to: .image) { return "photo.fill" }
        if type.conforms(to: .pdf) { return "doc.richtext.fill" }
        if type.conforms(to: .presentation) { return "rectangle.on.rectangle" }
        if type.conforms(to: .spreadsheet) { return "tablecells.fill" }
        return "doc.text.fill"
    }
}
