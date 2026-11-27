import SwiftUI

/// Screens reachable from the Home tab.
enum HomeRoute: Hashable {
    case habits, todos, meditations
    case meditation(UUID)
}

/// "Главное": greeting, today's stats, the Habits banner, To-dos and Meditations tiles, and a quote.
struct HomeView: View {
    @Environment(TaskStore.self) private var store
    @State private var showEditor = false
    @State private var showProfile = false

    var body: some View {
        let today = Day.today
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    header(today)
                    statCards(today)
                    habitsHero
                    tiles
                    QuoteCard(day: today)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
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
                Group {
                    if let initial = store.profile.name.trimmingCharacters(in: .whitespaces).first {
                        Text(String(initial).uppercased())
                            .font(.system(.title3, design: .serif).weight(.semibold))
                    } else {
                        Image(systemName: "person").font(.title3)
                    }
                }
                .foregroundStyle(Color.ink)
                .frame(width: 52, height: 52)
                .background(Color.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.cardBorder))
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
        let hour = Calendar.current.component(.hour, from: Date())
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

    // MARK: Stats

    private func statCards(_ today: Day) -> some View {
        let totals = store.dayTotals(today)
        let minutes = store.secondsOn(today) / 60
        return HStack(spacing: 10) {
            StatChip(symbol: "flame", value: Fmt.days(max(1, store.profile.usageDays.count)), caption: L("with the app"))
            StatChip(symbol: "checkmark.seal", value: "\(totals.done) / \(totals.scheduled)", caption: L("done today"))
            if minutes > 0 {
                StatChip(symbol: "timer", value: Fmt.duration(minutes), caption: L("focused"))
            }
        }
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
                        .font(.system(size: 140, weight: .ultraLight))
                        .foregroundStyle(.white.opacity(0.16))
                        .offset(x: -100, y: 16)
                    Image(systemName: "sparkles")
                        .font(.system(size: 80, weight: .ultraLight))
                        .foregroundStyle(.white.opacity(0.22))
                        .offset(x: 115, y: 24)
                    LinearGradient(colors: [.clear, .black.opacity(0.25)], startPoint: .top, endPoint: .bottom)
                    VStack(spacing: 4) {
                        Spacer()
                        Text(L("HABITS"))
                            .font(.system(size: 32, weight: .regular, design: .serif))
                            .tracking(1.5)
                            .foregroundStyle(Color(hex: 0xF5F0FF))
                        let totals = store.dayTotals(.today)
                        if totals.scheduled > 0 {
                            Text(LF("%ld of %ld done", totals.done, totals.scheduled))
                                .font(.subheadline)
                                .foregroundStyle(.white.opacity(0.9))
                        }
                        Spacer().frame(height: 62)
                    }
                }
                .frame(height: 190)
                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            }
            .buttonStyle(.plain)

            Button { showEditor = true } label: {
                Label(L("New habit"), systemImage: "plus")
                    .font(.footnote.weight(.semibold))
                    .padding(.horizontal, 14).padding(.vertical, 7)
                    .background(.ultraThinMaterial, in: Capsule())
                    .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
            .padding(.bottom, 22)
        }
    }

    private var tiles: some View {
        HStack(spacing: 10) {
            NavigationLink(value: HomeRoute.todos) {
                Tile(title: L("TO-DOS"), symbol: "checklist.checked",
                     subtitle: store.openTodoCount > 0 ? LF("%ld left", store.openTodoCount) : nil)
            }
            NavigationLink(value: HomeRoute.meditations) {
                Tile(title: L("MEDITATIONS"), symbol: "figure.mind.and.body",
                     subtitle: store.meditations.isEmpty ? nil
                         : plural(store.meditations.count, en: ("folder", "folders"), ru: ("папка", "папки", "папок")))
            }
        }
        .buttonStyle(.plain)
    }
}

struct StatChip: View {
    let symbol: String
    let value: String
    let caption: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .light))
                .foregroundStyle(Color.lavender)
            VStack(alignment: .leading, spacing: 1) {
                Text(value).font(.subheadline.weight(.bold)).foregroundStyle(Color.ink)
                Text(caption).font(.caption).foregroundStyle(Color.inkSecondary)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

/// Deep lavender tile with a serif caption.
struct Tile: View {
    let title: String
    let symbol: String
    var subtitle: String? = nil

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0x9A8DBE), Color(hex: 0x6A5D93), Color(hex: 0x4B416C)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Image(systemName: symbol)
                .font(.system(size: 64, weight: .ultraLight))
                .foregroundStyle(.white.opacity(0.12))
                .offset(y: -24)
            VStack(spacing: 4) {
                Text(title)
                    .font(.system(size: 15, weight: .medium, design: .serif))
                    .tracking(0.6)
                    .foregroundStyle(Color(hex: 0xEDE6FF))
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.75))
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.horizontal, 6)
        }
        .frame(height: 120)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

/// Daily quote from well-known billionaires about the habits behind success.
struct QuoteCard: View {
    let day: Day

    private static let quotes: [(en: String, ru: String, author: String, authorRu: String)] = [
        ("Go to bed smarter than when you woke up.",
         "Ложитесь спать чуть умнее, чем проснулись.",
         "Charlie Munger", "Чарли Мангер"),
        ("Chains of habit are too light to be felt until they are too heavy to be broken.",
         "Цепи привычки слишком легки, чтобы их почувствовать, пока они не станут слишком тяжёлыми, чтобы их разорвать.",
         "Warren Buffett", "Уоррен Баффетт"),
        ("All overnight success takes about ten years.",
         "Любой успех «за одну ночь» занимает около десяти лет.",
         "Jeff Bezos", "Джефф Безос"),
        ("Someone's sitting in the shade today because someone planted a tree a long time ago.",
         "Кто-то сидит сегодня в тени, потому что кто-то давно посадил дерево.",
         "Warren Buffett", "Уоррен Баффетт"),
        ("Pain + Reflection = Progress.",
         "Боль + размышление = прогресс.",
         "Ray Dalio", "Рэй Далио"),
        ("You don't learn to walk by following rules. You learn by doing, and by falling over.",
         "Ходить учатся не по правилам, а на практике — и падая.",
         "Richard Branson", "Ричард Брэнсон"),
        ("Doing the best at this moment puts you in the best place for the next moment.",
         "Делая всё возможное сейчас, вы оказываетесь в лучшем положении для следующего момента.",
         "Oprah Winfrey", "Опра Уинфри"),
        ("The best investment you can make is an investment in yourself.",
         "Лучшая инвестиция — это инвестиция в себя.",
         "Warren Buffett", "Уоррен Баффетт"),
        ("If something is important enough, you should try, even if the probable outcome is failure.",
         "Если что-то достаточно важно, стоит попробовать, даже если вероятный исход — неудача.",
         "Elon Musk", "Илон Маск"),
    ]

    var body: some View {
        let q = Self.quotes[abs(day.year * 400 + day.month * 31 + day.day) % Self.quotes.count]
        let ru = Localizer.shared.isRussian
        VStack(spacing: 10) {
            Text(ru ? q.ru : q.en)
                .font(.system(.title3, design: .serif))
                .multilineTextAlignment(.center)
                .foregroundStyle(Color.ink)
            Text(ru ? q.authorRu : q.author)
                .font(.footnote)
                .foregroundStyle(Color.inkSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(20)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color.cardBorder))
    }
}
