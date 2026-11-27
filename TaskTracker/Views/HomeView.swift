import SwiftUI

/// Screens reachable from the Home tab.
enum HomeRoute: Hashable {
    case habits, todos, meditations
    case meditation(UUID)
}

/// "Главное": greeting, today's stats, the Habits banner, To-dos and Meditations tiles, and a quote.
struct HomeView: View {
    @Environment(TaskStore.self) private var store
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var showEditor = false
    @State private var showProfile = false

    /// iPad (and other wide windows): the banner and tiles sit side by side and everything is larger.
    private var wide: Bool { sizeClass == .regular }

    var body: some View {
        let today = Day.today
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    header(today)
                    statCards(today)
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
                    QuoteCard(day: today, large: wide)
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
                        .font(.system(size: wide ? 260 : 140, weight: .ultraLight))
                        .foregroundStyle(.white.opacity(0.16))
                        .offset(x: wide ? -120 : -100, y: wide ? 10 : 16)
                    Image(systemName: "sparkles")
                        .font(.system(size: wide ? 150 : 80, weight: .ultraLight))
                        .foregroundStyle(.white.opacity(0.22))
                        .offset(x: wide ? 190 : 115, y: wide ? 40 : 24)
                    LinearGradient(colors: [.clear, .black.opacity(0.25)], startPoint: .top, endPoint: .bottom)
                    VStack(spacing: 4) {
                        Spacer()
                        Text(L("HABITS"))
                            .font(.system(size: wide ? 52 : 32, weight: .regular, design: .serif))
                            .tracking(1.5)
                            .foregroundStyle(Color(hex: 0xF5F0FF))
                        let totals = store.dayTotals(.today)
                        if totals.scheduled > 0 {
                            Text(LF("%ld of %ld done", totals.done, totals.scheduled))
                                .font(wide ? .title3 : .subheadline)
                                .foregroundStyle(.white.opacity(0.9))
                        }
                        Spacer().frame(height: wide ? 130 : 62)
                    }
                }
                .frame(height: wide ? 536 : 190)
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
                 large: wide)
        }
        .buttonStyle(.plain)
    }

    private var meditationsTile: some View {
        NavigationLink(value: HomeRoute.meditations) {
            Tile(title: L("MEDITATIONS"), symbol: "figure.mind.and.body",
                 subtitle: store.meditations.isEmpty ? nil
                     : plural(store.meditations.count, en: ("folder", "folders"), ru: ("папка", "папки", "папок")),
                 large: wide)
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
    /// Bigger version for iPad.
    var large = false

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
        .frame(height: large ? 260 : 120)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

/// Daily quotes: concrete advice from successful businesspeople, three a day from three different people.
/// The Russian version uses Russian entrepreneurs and business coaches; the English version uses international ones.
struct QuoteCard: View {
    let day: Day
    /// Bigger type and height for iPad.
    var large = false
    @State private var page = 0

    struct Quote: Equatable {
        let text: String
        let author: String
    }

    static let english: [Quote] = [
        Quote(text: "Read 500 pages like this every day. That's how knowledge works. It builds up, like compound interest.",
              author: "Warren Buffett"),
        Quote(text: "Eight hours of sleep makes a big difference for me, and I try hard to make that a priority.",
              author: "Jeff Bezos"),
        Quote(text: "Spend each day trying to be a little wiser than you were when you woke up.",
              author: "Charlie Munger"),
        Quote(text: "Meditation more than anything in my life was the biggest ingredient of whatever success I've had.",
              author: "Ray Dalio"),
        Quote(text: "If somebody offers you an amazing opportunity but you are not sure you can do it, say yes – then learn how to do it later!",
              author: "Richard Branson"),
        Quote(text: "It takes 20 years to build a reputation and five minutes to ruin it. If you think about that, you'll do things differently.",
              author: "Warren Buffett"),
    ]

    /// Ordered so that neighbouring quotes come from different people.
    static let russian: [Quote] = [
        Quote(text: "Никогда не пейте алкоголь.", author: "Павел Дуров"),
        Quote(text: "Задумал — действуй.", author: "Игорь Рыбаков"),
        Quote(text: "Пожалуйста, не ищите причин, почему у вас не получилось сейчас. Ищите всегда, что нужно делать, чтобы получилось завтра.",
              author: "Максим Батырев"),
        Quote(text: "Каждый день по полчаса — чтение книг и статей.", author: "Игорь Манн"),
        Quote(text: "Если ты ошибся, не надо бояться менять ситуацию и долго терпеть.", author: "Сергей Галицкий"),
        Quote(text: "Важно, чтобы в голосе звучала забота, желание понять, желание помочь.", author: "Анна Сорокина"),
        Quote(text: "Недосыпание в течение недели не может быть компенсировано чрезмерным сном в выходные.", author: "Павел Дуров"),
        Quote(text: "Либо вы управляете цифрами и метриками в реальном времени, либо рынок управляет вами через снижение маржи.",
              author: "Владимир Кривов"),
        Quote(text: "Если не попробуешь, то точно не добьёшься успеха.", author: "Евгений Касперский"),
        Quote(text: "Делай, смотри, что получается, а что нет.", author: "Игорь Рыбаков"),
        Quote(text: "Оправдания убивают действия.", author: "Максим Батырев"),
        Quote(text: "Умеренные, но регулярные упражнения делают людей здоровее и способствуют долголетию.", author: "Павел Дуров"),
        Quote(text: "Хороший руководитель всегда хороший продажник, даже если он не звонит клиентам.", author: "Анна Сорокина"),
        Quote(text: "Кратковременное удовольствие не стоит вашего будущего.", author: "Павел Дуров"),
    ]

    /// Up to three quotes for a day, each by a different author; the starting point moves every day.
    static func quotes(for day: Day, russian: Bool) -> [Quote] {
        let list = russian ? Self.russian : Self.english
        let start = abs(day.year * 372 + day.month * 31 + day.day) * 5   // 5 is coprime with both list sizes, so every quote gets a turn
        var picked: [Quote] = []
        for offset in 0..<list.count where picked.count < 3 {
            let q = list[(start + offset) % list.count]
            if !picked.contains(where: { $0.author == q.author }) { picked.append(q) }
        }
        return picked
    }

    private var todays: [Quote] { Self.quotes(for: day, russian: Localizer.shared.isRussian) }

    var body: some View {
        let quotes = todays
        VStack(spacing: 8) {
            TabView(selection: $page) {
                ForEach(Array(quotes.enumerated()), id: \.offset) { i, q in
                    VStack(spacing: 10) {
                        Text(q.text)
                            .font(.system(large ? .title : .title3, design: .serif))
                            .multilineTextAlignment(.center)
                            .foregroundStyle(Color.ink)
                            .minimumScaleFactor(0.75)
                        Text(q.author)
                            .font(large ? .body : .footnote)
                            .foregroundStyle(Color.inkSecondary)
                    }
                    .padding(.horizontal, large ? 80 : 20)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(height: large ? 360 : 170)

            HStack(spacing: 7) {
                ForEach(quotes.indices, id: \.self) { i in
                    Circle()
                        .fill(i == page ? Color.lavender : Color.lavender.opacity(0.25))
                        .frame(width: 7, height: 7)
                        .onTapGesture { withAnimation { page = i } }
                }
            }
            .animation(.snappy, value: page)
            .accessibilityElement()
            .accessibilityLabel(LF("Quote %ld of %ld", page + 1, quotes.count))
        }
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color.cardBorder))
        .onChange(of: day) { page = 0 }
    }
}
