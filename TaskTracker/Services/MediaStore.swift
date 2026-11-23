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

    /// Copies a file into the media folder and returns its stored name.
    static func importCopy(of source: URL) throws -> String {
        let ext = source.pathExtension.isEmpty ? "mov" : source.pathExtension.lowercased()
        let name = UUID().uuidString + "." + ext
        try FileManager.default.copyItem(at: source, to: url(for: name))
        return name
    }

    /// Copies a user-picked file from Files, handling security-scoped access.
    static func importPicked(_ source: URL) throws -> String {
        let scoped = source.startAccessingSecurityScopedResource()
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }
        return try importCopy(of: source)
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

/// A video picked from the Photos library, already copied into `MediaStore`.
nonisolated struct PickedVideo: Transferable {
    let storedName: String

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .movie) { received in
            PickedVideo(storedName: try MediaStore.importCopy(of: received.file))
        }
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
