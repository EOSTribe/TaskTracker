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

    var contentType: UTType? { storedFile.flatMap(MediaKind.type) }

    /// Video and audio play in the built-in player; everything else opens in Quick Look.
    var isPlayable: Bool { storedFile.map(MediaKind.isPlayable) ?? false }

    var symbol: String {
        if link != nil {
            let host = linkURL?.host() ?? ""
            return host.contains("youtu") ? "play.rectangle.fill" : "link"
        }
        return storedFile.map(MediaKind.symbol) ?? "doc.fill"
    }
}
