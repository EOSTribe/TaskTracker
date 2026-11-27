import AVKit
import PhotosUI
import QuickLook
import SwiftUI
import UniformTypeIdentifiers

/// A local video file ready to play full screen.
struct PlayableVideo: Identifiable {
    let url: URL
    var id: URL { url }
}

extension TaskItem {
    /// URL of the attached local file, or nil if none / it went missing.
    var localVideoURL: URL? {
        guard let videoFile, MediaStore.exists(videoFile) else { return nil }
        return MediaStore.url(for: videoFile)
    }

    /// True when the attached file is video or audio (plays in the player); documents open in Quick Look.
    var contentIsPlayable: Bool { videoFile.map(MediaKind.isPlayable) ?? false }

    var contentSymbol: String { videoFile.map(MediaKind.symbol) ?? "doc.fill" }
}

/// Opens a habit's attached content: video/audio in the player, documents in Quick Look, links in Safari/YouTube.
struct ContentOpener: ViewModifier {
    @Binding var request: TaskItem?
    @Environment(\.openURL) private var openURL
    @State private var playing: PlayableVideo?
    @State private var previewURL: URL?
    @State private var missing = false

    func body(content: Content) -> some View {
        content
            .onChange(of: request) { _, task in
                guard let task else { return }
                request = nil
                open(task)
            }
            .fullScreenCover(item: $playing) { VideoPlayerScreen(url: $0.url) }
            .quickLookPreview($previewURL)
            .alert(L("File not found"), isPresented: $missing) {
                Button(L("Done"), role: .cancel) {}
            }
    }

    private func open(_ task: TaskItem) {
        if let file = task.videoFile {
            guard MediaStore.exists(file) else { missing = true; return }
            if task.contentIsPlayable {
                playing = PlayableVideo(url: MediaStore.url(for: file))
            } else {
                previewURL = MediaStore.previewURL(for: file, title: task.videoFileTitle ?? L("File"))
            }
        } else if let url = task.videoURL {
            openURL(url)
        }
    }
}

extension View {
    /// Set `request` to a habit to open its attached file (or link).
    func contentOpener(_ request: Binding<TaskItem?>) -> some View { modifier(ContentOpener(request: request)) }
}

// MARK: - Editor

/// Editor sub-screen "Comments and notes": free-text notes plus optional content — a link and/or a file of any type.
struct VideoEditorView: View {
    @Binding var task: TaskItem
    @Environment(\.openURL) private var openURL
    @State private var linkText = ""
    @State private var photoItem: PhotosPickerItem?
    @State private var openRequest: TaskItem?
    @State private var showFiles = false
    @State private var importing = false
    @State private var errorText: String?
    @FocusState private var linkFocused: Bool
    @FocusState private var notesFocused: Bool

    private var linkInvalid: Bool { !linkText.isEmpty && VideoLink.normalized(linkText) == nil }

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                EditorSectionTitle(text: L("Notes"))
                TextEditor(text: $task.notes)
                    .focused($notesFocused)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 140)
                    .overlay(alignment: .topLeading) {
                        if task.notes.isEmpty {
                            Text(L("Write comments or notes about this habit…"))
                                .foregroundStyle(Color.inkSecondary)
                                .padding(.top, 8).padding(.leading, 5)
                                .allowsHitTesting(false)
                        }
                    }
                    .card(padding: 12)
                    .padding(.bottom, 8)

                EditorSectionTitle(text: L("Content link"))
                EditorCard {
                    HStack(spacing: 10) {
                        TextField("", text: $linkText,
                                  prompt: Text(verbatim: "https://youtube.com/…").foregroundStyle(Color.inkSecondary.opacity(0.6)))
                            .foregroundStyle(Color.ink)
                            .keyboardType(.URL)
                            .textContentType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .submitLabel(.done)
                            .focused($linkFocused)
                            .padding(.vertical, 14)
                        if !linkText.isEmpty {
                            Button { linkText = "" } label: {
                                Image(systemName: "xmark.circle.fill").foregroundStyle(Color.inkSecondary)
                            }
                            .accessibilityLabel(L("Remove link"))
                        }
                    }
                    if let url = VideoLink.normalized(linkText) {
                        EditorDivider(inset: 0)
                        Button { openURL(url) } label: {
                            Label(L("Open link"), systemImage: "arrow.up.right.square")
                                .foregroundStyle(Color.lavender)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.vertical, 14)
                        }
                    }
                }
                EditorFootnote(text: linkInvalid
                               ? L("This link doesn't look valid.")
                               : L("Paste a link to a video, document or web page. It opens in the YouTube app or Safari."))

                EditorSectionTitle(text: L("Content on this iPhone"))
                EditorCard {
                    if task.videoFile != nil {
                        HStack(spacing: 12) {
                            IconTile(symbol: task.contentSymbol, color: .pink, size: 36)
                            Text(task.videoFileTitle ?? L("File"))
                                .foregroundStyle(Color.ink)
                                .lineLimit(1)
                            Spacer()
                            Button { openRequest = task } label: {
                                Image(systemName: task.contentIsPlayable ? "play.circle.fill" : "eye.circle.fill")
                                    .font(.title2).foregroundStyle(Color.lavender)
                            }
                            .accessibilityLabel(task.contentIsPlayable ? L("Play video") : L("Open file"))
                        }
                        .padding(.vertical, 10)
                        EditorDivider(inset: 0)
                        Button {
                            task.videoFile = nil
                            task.videoFileTitle = nil
                        } label: {
                            actionRow(L("Remove content"), symbol: "trash", color: .red)
                        }
                        EditorDivider(inset: 0)
                    }
                    PhotosPicker(selection: $photoItem, matching: .any(of: [.videos, .images]), preferredItemEncoding: .current) {
                        actionRow(L("Choose from Photos"), symbol: "photo.on.rectangle", color: Color.lavender)
                    }
                    EditorDivider(inset: 0)
                    Button { showFiles = true } label: {
                        actionRow(L("Choose from Files"), symbol: "folder", color: Color.lavender)
                    }
                }
                .disabled(importing)
                if importing {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text(L("Copying files…")).font(.footnote).foregroundStyle(Color.inkSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 8)
                }
                EditorFootnote(text: L("Any file works: video, audio, PDF or documents. It is copied into the app, so it stays available even if you delete the original."))
            }
            .padding(16)
        }
        .navigationTitle(L("Comments and notes"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { linkText = task.videoLink ?? "" }
        .onChange(of: linkText) { _, new in task.videoLink = new.isEmpty ? nil : new }
        .onChange(of: photoItem) { _, item in
            if let item { importFromPhotos(item) }
        }
        .fileImporter(isPresented: $showFiles, allowedContentTypes: [.item]) { result in
            switch result {
            case .success(let url): importFromFiles(url)
            case .failure(let error): errorText = error.localizedDescription
            }
        }
        .contentOpener($openRequest)
        .alert(L("Couldn't add the file"), isPresented: Binding(get: { errorText != nil }, set: { if !$0 { errorText = nil } })) {
            Button(L("Done"), role: .cancel) {}
        } message: {
            Text(errorText ?? "")
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button(L("Done")) { linkFocused = false; notesFocused = false }
            }
        }
    }

    private func actionRow(_ title: String, symbol: String, color: Color) -> some View {
        Label(title, systemImage: symbol)
            .foregroundStyle(color)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 14)
            .contentShape(Rectangle())
    }

    private func importFromPhotos(_ item: PhotosPickerItem) {
        importing = true
        Task {
            defer { importing = false; photoItem = nil }
            do {
                if let picked = try await item.loadTransferable(type: PickedMedia.self) {
                    let isVideo = MediaKind.isPlayable(picked.storedName)
                    attach(picked.storedName, title: isVideo ? L("Video from Photos") : L("Photo from Photos"))
                }
            } catch {
                errorText = error.localizedDescription
            }
        }
    }

    private func importFromFiles(_ url: URL) {
        importing = true
        Task {
            defer { importing = false }
            do {
                let name = try await Task.detached { try MediaStore.importPicked(url, defaultExtension: "") }.value
                attach(name, title: url.deletingPathExtension().lastPathComponent)
            } catch {
                errorText = error.localizedDescription
            }
        }
    }

    /// The previously attached file is deleted when the task is saved (or pruned on next launch if cancelled).
    private func attach(_ name: String, title: String) {
        task.videoFile = name
        task.videoFileTitle = title
    }
}

// MARK: - Playback

/// Detail-screen card with buttons to open the attached file (video, audio or document) or the link.
struct VideoCard: View {
    let task: TaskItem
    @Environment(\.openURL) private var openURL
    @State private var openRequest: TaskItem?

    var body: some View {
        if task.hasVideo {
            VStack(alignment: .leading, spacing: 12) {
                Label(L("Content"), systemImage: "paperclip")
                    .font(.headline)
                    .foregroundStyle(Color.ink)
                if task.videoFile != nil {
                    Button { openRequest = task } label: {
                        Label(task.contentIsPlayable ? L("Play video") : L("Open file"),
                              systemImage: task.contentIsPlayable ? "play.fill" : task.contentSymbol)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                }
                if let url = task.videoURL {
                    Button { openURL(url) } label: {
                        Label(LF("Open on %@", VideoLink.displayHost(url.absoluteString) ?? ""),
                              systemImage: "arrow.up.right.square")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }
            }
            .controlSize(.large)
            .tint(task.color.color)
            .card()
            .contentOpener($openRequest)
        }
    }
}

/// Compact round button for task rows: opens the attached file, or the link.
struct VideoRowButton: View {
    let task: TaskItem
    @State private var openRequest: TaskItem?

    var body: some View {
        Button { openRequest = task } label: {
            Image(systemName: task.videoFile == nil || task.contentIsPlayable ? "play.rectangle.fill" : "doc.text.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(task.color.color)
                .frame(width: 34, height: 34)
                .background(task.color.color.opacity(0.12), in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L("Open content"))
        .contentOpener($openRequest)
    }
}

/// Full-screen player for a local video file.
struct VideoPlayerScreen: View {
    let url: URL
    @Environment(\.dismiss) private var dismiss
    @State private var player = AVPlayer()

    var body: some View {
        VideoPlayer(player: player)
            .ignoresSafeArea()
            .background(Color.black.ignoresSafeArea())
            .overlay(alignment: .topLeading) {
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .background(.black.opacity(0.45), in: Circle())
                }
                .accessibilityLabel(L("Close"))
                .padding(.leading, 16)
                .padding(.top, 8)
            }
            .onAppear {
                try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
                player.replaceCurrentItem(with: AVPlayerItem(url: url))
                player.play()
            }
            .onDisappear { player.pause() }
    }
}
