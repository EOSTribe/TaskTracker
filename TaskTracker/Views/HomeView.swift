import SwiftUI

/// Screens reachable from the Home tab.
enum HomeRoute: Hashable {
    case habits, todos, meditations
    case meditation(UUID)
}

/// "Главное": greeting, the Habits banner, and the To-dos and Meditations tiles.
struct HomeView: View {
    @Environment(TaskStore.self) private var store
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var showEditor = false
    @State private var showProfile = false

    /// iPad (and other wide windows): the banner and tiles sit side by side and everything is larger.
    private var wide: Bool { sizeClass == .regular }

    /// Visible height of the scroll area; on iPad the banner and tiles stretch to fill the screen.
    @State private var viewHeight: CGFloat = 0
    private var wideHeroHeight: CGFloat { max(536, viewHeight - 210) }
    private var wideTileHeight: CGFloat { (wideHeroHeight - 16) / 2 }

    var body: some View {
        let today = Day.today
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    header(today)
                    if wide {
                        HStack(alignment: .top, spacing: 16) {
                            habitsHero
                            VStack(spacing: 16) {
                                todosTile
                                meditationsTile
                            }
                            .frame(maxWidth: 380)
                        }
                    } else {
                        habitsHero
                        HStack(spacing: 10) {
                            todosTile
                            meditationsTile
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { viewHeight = $0 }
            .background(Color.appBackground)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: UUID.self) { TaskDetailView(taskID: $0) }
            .navigationDestination(for: HomeRoute.self) { route in
                switch route {
                case .habits: HabitsView()
                case .todos: TodosView()
                case .meditations: MeditationsView()
                case .meditation(let id): MeditationDetailView(meditationID: id)
                }
            }
        }
        .sheet(isPresented: $showEditor) { TaskEditorView(original: nil) }
        .sheet(isPresented: $showProfile) { ProfileView() }
    }

    // MARK: Header

    private func header(_ today: Day) -> some View {
        HStack {
            Button { showProfile = true } label: {
                AvatarView(gender: store.profile.gender, size: wide ? 72 : 52)
            }
            .accessibilityLabel(L("Profile"))
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(Fmt.longDay(today))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.ink)
                Text(greeting)
                    .font(.footnote)
                    .foregroundStyle(Color.inkSecondary)
            }
        }
        .padding(.top, 8)
    }

    private var greeting: String {
        var hour = Calendar.current.component(.hour, from: Date())
        #if DEBUG
        // For App Store screenshots: SIMCTL_CHILD_SCREENSHOT_HOUR=9 xcrun simctl launch … sets the greeting's hour.
        if let fixed = ProcessInfo.processInfo.environment["SCREENSHOT_HOUR"].flatMap(Int.init) { hour = fixed }
        #endif
        let base: String
        switch hour {
        case 5..<12: base = L("Good morning")
        case 12..<18: base = L("Good afternoon")
        case 18..<23: base = L("Good evening")
        default: base = L("Good night")
        }
        let name = store.profile.name.trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? base : "\(base), \(name)"
    }

    // MARK: Habits banner & tiles

    /// Tapping the banner opens the habits list; the capsule creates a new habit.
    private var habitsHero: some View {
        ZStack(alignment: .bottom) {
            NavigationLink(value: HomeRoute.habits) {
                ZStack {
                    LinearGradient(colors: [Color(hex: 0xDCD2F2), Color(hex: 0xA894DA), Color(hex: 0x5D4D8E)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                    Image(systemName: "checklist")
                        .font(.system(size: wide ? 260 : 140, weight: .ultraLight))
                        .foregroundStyle(.white.opacity(0.16))
                        .offset(x: wide ? -120 : -100, y: wide ? -90 : 16)
                    Image(systemName: "sparkles")
                        .font(.system(size: wide ? 150 : 80, weight: .ultraLight))
                        .foregroundStyle(.white.opacity(0.22))
                        .offset(x: wide ? 190 : 115, y: wide ? -60 : 24)
                    LinearGradient(colors: [.clear, .black.opacity(0.25)], startPoint: .top, endPoint: .bottom)
                    VStack(spacing: 4) {
                        Spacer()
                        Text(L("HABITS"))
                            .font(.system(size: wide ? 52 : 32, weight: .regular, design: .serif))
                            .tracking(1.5)
                            .foregroundStyle(Color(hex: 0xF5F0FF))
                        Spacer().frame(height: wide ? max(130, wideHeroHeight * 0.3) : 62)
                    }
                }
                .frame(height: wide ? wideHeroHeight : 190)
                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            }
            .buttonStyle(.plain)

            Button { showEditor = true } label: {
                Label(L("New habit"), systemImage: "plus")
                    .font(wide ? .body.weight(.semibold) : .footnote.weight(.semibold))
                    .padding(.horizontal, wide ? 20 : 14).padding(.vertical, wide ? 11 : 7)
                    .background(.ultraThinMaterial, in: Capsule())
                    .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
            .padding(.bottom, wide ? 40 : 22)
        }
    }

    private var todosTile: some View {
        NavigationLink(value: HomeRoute.todos) {
            Tile(title: L("TO-DOS"), symbol: "checklist.checked",
                 subtitle: store.openTodoCount > 0 ? LF("%ld left", store.openTodoCount) : nil,
                 large: wide, height: wide ? wideTileHeight : nil)
        }
        .buttonStyle(.plain)
    }

    private var meditationsTile: some View {
        NavigationLink(value: HomeRoute.meditations) {
            Tile(title: L("MEDITATIONS"), symbol: "figure.mind.and.body",
                 subtitle: store.meditations.isEmpty ? nil
                     : plural(store.meditations.count, en: ("folder", "folders"), ru: ("папка", "папки", "папок")),
                 large: wide, height: wide ? wideTileHeight : nil)
        }
        .buttonStyle(.plain)
    }
}

/// Deep lavender tile with a serif caption.
struct Tile: View {
    let title: String
    let symbol: String
    var subtitle: String? = nil
    /// Bigger version for iPad.
    var large = false
    /// Overrides the default height (iPad stretches tiles to the screen).
    var height: CGFloat? = nil

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0x9A8DBE), Color(hex: 0x6A5D93), Color(hex: 0x4B416C)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Image(systemName: symbol)
                .font(.system(size: large ? 120 : 64, weight: .ultraLight))
                .foregroundStyle(.white.opacity(0.12))
                .offset(y: large ? -64 : -24)
            VStack(spacing: large ? 8 : 4) {
                Text(title)
                    .font(.system(size: large ? 26 : 15, weight: .medium, design: .serif))
                    .tracking(0.6)
                    .foregroundStyle(Color(hex: 0xEDE6FF))
                if let subtitle {
                    Text(subtitle)
                        .font(large ? .body : .caption)
                        .foregroundStyle(.white.opacity(0.75))
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.horizontal, 6)
        }
        .frame(height: height ?? (large ? 260 : 120))
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}
