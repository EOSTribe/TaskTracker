import CoreTransferable
import Foundation
import UniformTypeIdentifiers

/// Videos attached to tasks are copied into the app's own storage (Application Support/Media),
/// so they keep playing even if the original is deleted from Photos or Files.
nonisolated enum MediaStore {
    static var directory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("Media", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static func url(for name: String) -> URL {
        directory.appendingPathComponent(name)
    }

    static func exists(_ name: String) -> Bool {
        FileManager.default.fileExists(atPath: url(for: name).path)
    }

    /// Copies a file into the media folder and returns its stored name (a UUID plus the original extension).
    static func importCopy(of source: URL, defaultExtension: String = "mov") throws -> String {
        let ext = source.pathExtension.isEmpty ? defaultExtension : source.pathExtension.lowercased()
        let name = ext.isEmpty ? UUID().uuidString : UUID().uuidString + "." + ext
        try FileManager.default.copyItem(at: source, to: url(for: name))
        return name
    }

    /// A temporary link to a stored file under a readable name, so Quick Look shows that name.
    static func previewURL(for name: String, title: String) -> URL {
        let source = url(for: name)
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("Preview", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let ext = (name as NSString).pathExtension
        let safe = title.replacingOccurrences(of: "/", with: "-").trimmingCharacters(in: .whitespaces)
        let target = dir.appendingPathComponent(ext.isEmpty || safe.lowercased().hasSuffix("." + ext) ? safe : safe + "." + ext)
        try? FileManager.default.removeItem(at: target)
        do {
            try FileManager.default.linkItem(at: source, to: target)
            return target
        } catch {
            return source
        }
    }

    /// Copies a user-picked file from Files, handling security-scoped access.
    static func importPicked(_ source: URL, defaultExtension: String = "mov") throws -> String {
        let scoped = source.startAccessingSecurityScopedResource()
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }
        return try importCopy(of: source, defaultExtension: defaultExtension)
    }

    static func delete(_ name: String?) {
        guard let name, !name.isEmpty else { return }
        try? FileManager.default.removeItem(at: url(for: name))
    }

    /// Removes stored files that no task refers to (e.g. picked in an editor that was cancelled).
    static func prune(keeping names: Set<String>) {
        let files = (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
        for file in files where !names.contains(file) {
            try? FileManager.default.removeItem(at: url(for: file))
        }
    }
}

/// A video or photo picked from the Photos library, already copied into `MediaStore`.
nonisolated struct PickedMedia: Transferable {
    let storedName: String

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .movie) { received in
            PickedMedia(storedName: try MediaStore.importCopy(of: received.file))
        }
        FileRepresentation(importedContentType: .image) { received in
            PickedMedia(storedName: try MediaStore.importCopy(of: received.file, defaultExtension: "jpg"))
        }
    }
}

/// What kind of content a stored file is, judged by its extension.
nonisolated enum MediaKind {
    static func type(_ name: String) -> UTType? { UTType(filenameExtension: (name as NSString).pathExtension) }

    /// Video and audio play in the built-in player; everything else opens in Quick Look.
    static func isPlayable(_ name: String) -> Bool { type(name)?.conforms(to: .audiovisualContent) ?? false }

    /// Short kind label in the app's own language (the system's type names follow the device language instead).
    static func kindName(_ name: String) -> String {
        let ext = (name as NSString).pathExtension.uppercased()
        guard let type = type(name) else { return ext.isEmpty ? L("File") : ext }
        if type.conforms(to: .movie) || type.conforms(to: .video) { return L("Video") }
        if type.conforms(to: .audio) { return L("Audio") }
        if type.conforms(to: .image) { return L("Image") }
        if type.conforms(to: .pdf) { return L("PDF document") }
        if type.conforms(to: .presentation) { return L("Presentation") }
        if type.conforms(to: .spreadsheet) { return L("Spreadsheet") }
        if type.conforms(to: .text) || type.conforms(to: .compositeContent) { return L("Document") }
        return ext.isEmpty ? L("File") : ext
    }

    static func symbol(_ name: String) -> String {
        guard let type = type(name) else { return "doc.fill" }
        if type.conforms(to: .movie) || type.conforms(to: .video) { return "film.fill" }
        if type.conforms(to: .audio) { return "waveform" }
        if type.conforms(to: .image) { return "photo.fill" }
        if type.conforms(to: .pdf) { return "doc.richtext.fill" }
        if type.conforms(to: .presentation) { return "rectangle.on.rectangle" }
        if type.conforms(to: .spreadsheet) { return "tablecells.fill" }
        return "doc.text.fill"
    }
}

/// Turns user input like "youtu.be/abc" into a usable web URL, or nil if it isn't one.
nonisolated enum VideoLink {
    static func normalized(_ raw: String) -> URL? {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !text.contains(" ") else { return nil }
        if !text.lowercased().hasPrefix("http://") && !text.lowercased().hasPrefix("https://") {
            text = "https://" + text
        }
        guard let url = URL(string: text), let host = url.host(), host.contains(".") else { return nil }
        return url
    }

    static func displayHost(_ raw: String) -> String? {
        guard let host = normalized(raw)?.host() else { return nil }
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }
}
