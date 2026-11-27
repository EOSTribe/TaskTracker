import PhotosUI
import QuickLook
import SwiftUI
import UniformTypeIdentifiers

// MARK: - List

/// "Медитации": named folders of videos, audio, documents and links.
struct MeditationsView: View {
    @Environment(TaskStore.self) private var store
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var showEditor = false

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                if store.meditations.isEmpty {
                    EmptyStateCard(symbol: "figure.mind.and.body",
                                   title: L("No meditations yet"),
                                   message: L("Create a folder with a name and add videos, audio, documents or links."),
                                   actionTitle: L("Add meditation")) { showEditor = true }
                } else if sizeClass == .regular {
                    // iPad: folder cards in a grid.
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 16)], spacing: 16) {
                        ForEach(store.meditations) { m in
                            NavigationLink(value: HomeRoute.meditation(m.id)) { MeditationFolderCard(meditation: m) }
                                .buttonStyle(.plain)
                        }
                        Button { showEditor = true } label: {
                            Label(L("Add meditation"), systemImage: "plus")
                                .font(.headline)
                                .foregroundStyle(Color.lavender)
                                .frame(maxWidth: .infinity, minHeight: 180)
                                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous)
                                    .strokeBorder(Color.lavender.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [6, 4])))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.top, 8)
                } else {
                    ForEach(store.meditations) { m in
                        NavigationLink(value: HomeRoute.meditation(m.id)) { MeditationRow(meditation: m) }
                            .buttonStyle(.plain)
                    }
                    AddRowButton(title: L("Add meditation")) { showEditor = true }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .background(Color.appBackground)
        .navigationTitle(L("Meditations"))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showEditor = true } label: { Image(systemName: "plus") }
                    .accessibilityLabel(L("Add meditation"))
            }
        }
        .sheet(isPresented: $showEditor) { MeditationEditorView(original: nil) }
    }
}

/// iPad folder card: a large folder icon, the name and how many items it holds.
private struct MeditationFolderCard: View {
    let meditation: Meditation

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            IconTile(symbol: "folder.fill", color: Color.lavender, size: 64)
            Spacer(minLength: 0)
            Text(meditation.title)
                .font(.title3.weight(.semibold))
                .foregroundStyle(Color.ink)
                .lineLimit(2)
            Text(meditation.items.isEmpty ? L("Empty folder") : Fmt.items(meditation.items.count))
                .font(.subheadline)
                .foregroundStyle(Color.inkSecondary)
        }
        .frame(maxWidth: .infinity, minHeight: 180, alignment: .leading)
        .padding(20)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .contentShape(Rectangle())
    }
}

private struct MeditationRow: View {
    let meditation: Meditation

    var body: some View {
        HStack(spacing: 12) {
            IconTile(symbol: "folder.fill", color: Color.lavender, size: 42)
            VStack(alignment: .leading, spacing: 3) {
                Text(meditation.title)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.ink)
                    .lineLimit(2)
                Text(meditation.items.isEmpty ? L("Empty folder") : Fmt.items(meditation.items.count))
                    .font(.footnote)
                    .foregroundStyle(Color.inkSecondary)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.inkSecondary)
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 12)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .contentShape(Rectangle())
    }
}

// MARK: - Folder

/// Opens a folder: tap an item to play it, preview it, or open the link.
struct MeditationDetailView: View {
    let meditationID: UUID
    @Environment(TaskStore.self) private var store
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var showEditor = false
    @State private var confirmDelete = false
    @State private var playing: PlayableVideo?
    @State private var previewURL: URL?
    @State private var missing = false

    var body: some View {
        Group {
            if let m = store.meditation(meditationID) {
                content(m)
            } else {
                Color.clear.onAppear { dismiss() }
            }
        }
        .background(Color.appBackground)
    }

    private func content(_ m: Meditation) -> some View {
        ScrollView {
            VStack(spacing: 10) {
                if m.items.isEmpty {
                    EmptyStateCard(symbol: "folder",
                                   title: L("Empty folder"),
                                   message: L("Any file type works: video, audio, PDF, documents or images. Files are copied into the app."),
                                   actionTitle: L("Add files")) { showEditor = true }
                } else if sizeClass == .regular {
                    // iPad: item cards in a grid.
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 16)], spacing: 16) {
                        ForEach(m.items) { item in
                            Button { open(item) } label: { MeditationItemCard(item: item, action: actionTitle(item)) }
                                .buttonStyle(.plain)
                        }
                    }
                    .padding(.top, 8)
                } else {
                    ForEach(m.items) { item in
                        Button { open(item) } label: { MeditationItemRow(item: item, trailing: trailingSymbol(item)) }
                            .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .navigationTitle(m.title)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(L("Edit")) { showEditor = true }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button(L("Delete"), systemImage: "trash", role: .destructive) { confirmDelete = true }
                } label: { Image(systemName: "ellipsis") }
            }
        }
        .sheet(isPresented: $showEditor) { MeditationEditorView(original: m) }
        .fullScreenCover(item: $playing) { VideoPlayerScreen(url: $0.url) }
        .quickLookPreview($previewURL)
        .alert(L("File not found"), isPresented: $missing) {
            Button(L("Done"), role: .cancel) {}
        }
        .confirmationDialog(L("Delete this meditation?"), isPresented: $confirmDelete, titleVisibility: .visible) {
            Button(L("Delete"), role: .destructive) { store.deleteMeditation(m.id) }
        } message: {
            Text(L("The folder and its files will be removed from the app."))
        }
    }

    private func actionTitle(_ item: MeditationItem) -> (String, String) {
        if item.link != nil { return (L("Open link"), "arrow.up.right.square") }
        return item.isPlayable ? (L("Play video"), "play.fill") : (L("Open file"), "eye")
    }

    private func trailingSymbol(_ item: MeditationItem) -> String {
        if item.link != nil { return "arrow.up.right.square" }
        return item.isPlayable ? "play.circle.fill" : "eye"
    }

    private func open(_ item: MeditationItem) {
        if let url = item.linkURL {
            openURL(url)
        } else if let file = item.storedFile, MediaStore.exists(file) {
            if item.isPlayable {
                playing = PlayableVideo(url: MediaStore.url(for: file))
            } else {
                previewURL = MediaStore.previewURL(for: file, title: item.title)
            }
        } else {
            missing = true
        }
    }
}

/// iPad item card: large type icon, title, details and what tapping does.
private struct MeditationItemCard: View {
    let item: MeditationItem
    let action: (String, String)

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            IconTile(symbol: item.symbol, color: item.link != nil ? .pink : Color.lavender, size: 64)
            Spacer(minLength: 0)
            Text(item.title)
                .font(.title3.weight(.semibold))
                .foregroundStyle(Color.ink)
                .lineLimit(2)
            Text(MeditationItemRow.detail(for: item))
                .font(.subheadline)
                .foregroundStyle(Color.inkSecondary)
                .lineLimit(1)
            Label(action.0, systemImage: action.1)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.lavender)
                .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, minHeight: 220, alignment: .leading)
        .padding(20)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .contentShape(Rectangle())
    }
}

private struct MeditationItemRow: View {
    let item: MeditationItem
    var trailing: String? = nil

    var body: some View {
        HStack(spacing: 12) {
            IconTile(symbol: item.symbol, color: item.link != nil ? .pink : Color.lavender, size: 38)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .foregroundStyle(Color.ink)
                    .lineLimit(2)
                Text(Self.detail(for: item))
                    .font(.caption)
                    .foregroundStyle(Color.inkSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            if let trailing {
                Image(systemName: trailing)
                    .font(.title3)
                    .foregroundStyle(Color.lavender)
            }
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 12)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .contentShape(Rectangle())
    }

    static func detail(for item: MeditationItem) -> String {
        if let link = item.link {
            return link.replacingOccurrences(of: "https://", with: "").replacingOccurrences(of: "http://", with: "")
        }
        return item.storedFile.map(MediaKind.kindName) ?? L("File")
    }
}

// MARK: - Editor

/// Create / edit a folder: its name plus files (Photos or Files, any type) and links.
struct MeditationEditorView: View {
    let original: Meditation?
    @Environment(TaskStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Meditation
    @State private var photoItems: [PhotosPickerItem] = []
    @State private var showFiles = false
    @State private var showLink = false
    @State private var linkText = ""
    @State private var importing = false
    @State private var errorText: String?
    @FocusState private var nameFocused: Bool

    init(original: Meditation?) {
        self.original = original
        _draft = State(initialValue: original ?? Meditation())
    }

    private var canSave: Bool { !draft.title.trimmingCharacters(in: .whitespaces).isEmpty && !importing }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 8) {
                    TextField(L("Meditation name"), text: $draft.title)
                        .font(.title3)
                        .focused($nameFocused)
                        .submitLabel(.done)
                        .padding(.horizontal, 16)
                        .frame(height: 60)
                        .background(Color.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .padding(.bottom, 8)

                    EditorSectionTitle(text: L("Files and links"))
                    ForEach(draft.items) { item in
                        HStack(spacing: 8) {
                            MeditationItemRow(item: item)
                            Button {
                                withAnimation { draft.items.removeAll { $0.id == item.id } }
                            } label: {
                                Image(systemName: "minus.circle.fill")
                                    .font(.title2)
                                    .foregroundStyle(.red)
                            }
                            .accessibilityLabel(L("Delete"))
                        }
                    }

                    EditorCard {
                        PhotosPicker(selection: $photoItems, maxSelectionCount: 10,
                                     matching: .any(of: [.videos, .images]), preferredItemEncoding: .current) {
                            actionRow(L("Choose from Photos"), symbol: "photo.on.rectangle")
                        }
                        EditorDivider(inset: 0)
                        Button { showFiles = true } label: {
                            actionRow(L("Choose from Files"), symbol: "folder")
                        }
                        EditorDivider(inset: 0)
                        Button { linkText = ""; showLink = true } label: {
                            actionRow(L("Add link"), symbol: "link")
                        }
                    }
                    .disabled(importing)
                    .padding(.top, 4)

                    if importing {
                        HStack(spacing: 8) {
                            ProgressView()
                            Text(L("Copying files…")).font(.footnote).foregroundStyle(Color.inkSecondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 8)
                    }
                    EditorFootnote(text: L("Any file type works: video, audio, PDF, documents or images. Files are copied into the app."))
                }
                .padding(16)
            }
            .background(Color.appBackground)
            .buttonStyle(.plain)
            .navigationTitle(original == nil ? L("New meditation") : L("Edit meditation"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel(L("Cancel"))
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        store.upsertMeditation(draft)
                        dismiss()
                    } label: { Image(systemName: "checkmark") }
                        .buttonStyle(.borderedProminent)
                        .tint(Color.lavender)
                        .disabled(!canSave)
                        .accessibilityLabel(L("Save"))
                }
            }
            .onChange(of: photoItems) { _, items in
                if !items.isEmpty { importFromPhotos(items) }
            }
            .fileImporter(isPresented: $showFiles, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
                switch result {
                case .success(let urls): importFromFiles(urls)
                case .failure(let error): errorText = error.localizedDescription
                }
            }
            .alert(L("Add link"), isPresented: $showLink) {
                TextField(text: $linkText, prompt: Text(verbatim: "https://…")) { EmptyView() }
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button(L("Add")) { addLink() }
                Button(L("Cancel"), role: .cancel) {}
            } message: {
                Text(L("Paste a link to a video, audio or web page."))
            }
            .alert(L("Couldn't add the file"), isPresented: Binding(get: { errorText != nil }, set: { if !$0 { errorText = nil } })) {
                Button(L("Done"), role: .cancel) {}
            } message: {
                Text(errorText ?? "")
            }
            .onAppear { if original == nil { nameFocused = true } }
        }
        .tint(Color.ink)
    }

    private func actionRow(_ title: String, symbol: String) -> some View {
        Label(title, systemImage: symbol)
            .foregroundStyle(Color.lavender)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 14)
            .contentShape(Rectangle())
    }

    private func addLink() {
        guard let url = VideoLink.normalized(linkText) else {
            errorText = L("This link doesn't look valid.")
            return
        }
        let title = VideoLink.displayHost(url.absoluteString) ?? url.absoluteString
        draft.items.append(MeditationItem(title: title, link: url.absoluteString))
    }

    private func importFromPhotos(_ items: [PhotosPickerItem]) {
        importing = true
        Task {
            defer { importing = false; photoItems = [] }
            for item in items {
                do {
                    if let picked = try await item.loadTransferable(type: PickedMedia.self) {
                        let isVideo = UTType(filenameExtension: (picked.storedName as NSString).pathExtension)?
                            .conforms(to: .movie) ?? true
                        draft.items.append(MeditationItem(title: isVideo ? L("Video from Photos") : L("Photo from Photos"),
                                                          storedFile: picked.storedName))
                    }
                } catch {
                    errorText = error.localizedDescription
                }
            }
        }
    }

    private func importFromFiles(_ urls: [URL]) {
        importing = true
        Task {
            defer { importing = false }
            for url in urls {
                do {
                    let name = try await Task.detached { try MediaStore.importPicked(url, defaultExtension: "") }.value
                    draft.items.append(MeditationItem(title: url.deletingPathExtension().lastPathComponent, storedFile: name))
                } catch {
                    errorText = error.localizedDescription
                }
            }
        }
    }
}
