import SwiftUI

enum ListRoute: Hashable { case allTasks }

struct TodayView: View {
    @Binding var tab: AppTab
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
                    heroCard
                    todaySection(today)
                    tiles
                    QuoteCard(day: today)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .background(Color.appBackground)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: UUID.self) { TaskDetailView(taskID: $0) }
            .navigationDestination(for: ListRoute.self) { _ in AllTasksView() }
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

    // MARK: Hero & tiles

    private var heroCard: some View {
        Button { showEditor = true } label: {
            ZStack {
                LinearGradient(colors: [Color(hex: 0xD9C7AE), Color(hex: 0xA88C6C), Color(hex: 0x5E4A3A)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                Image(systemName: "book.pages")
                    .font(.system(size: 150, weight: .ultraLight))
                    .foregroundStyle(.white.opacity(0.16))
                    .offset(x: -90, y: 20)
                Image(systemName: "cup.and.heat.waves")
                    .font(.system(size: 90, weight: .ultraLight))
                    .foregroundStyle(.white.opacity(0.2))
                    .offset(x: 110, y: 30)
                LinearGradient(colors: [.clear, .black.opacity(0.35)], startPoint: .top, endPoint: .bottom)
                VStack(spacing: 6) {
                    Spacer()
                    Text(L("PLANNER"))
                        .font(.system(size: 32, weight: .regular, design: .serif))
                        .tracking(1.5)
                        .foregroundStyle(Color(hex: 0xF5E9D6))
                    Text(L("Create a task or add a habit"))
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.92))
                    Label(L("New task"), systemImage: "plus")
                        .font(.footnote.weight(.semibold))
                        .padding(.horizontal, 14).padding(.vertical, 7)
                        .background(.ultraThinMaterial, in: Capsule())
                        .foregroundStyle(.white)
                        .padding(.top, 6)
                }
                .padding(.bottom, 22)
            }
            .frame(height: 190)
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var tiles: some View {
        HStack(spacing: 10) {
            NavigationLink(value: ListRoute.allTasks) {
                Tile(title: L("TASKS"), symbol: "checklist")
            }
            Button { tab = .planner } label: { Tile(title: L("CALENDAR"), symbol: "calendar") }
            Button { tab = .analytics } label: { Tile(title: L("ANALYTICS"), symbol: "chart.pie") }
        }
        .buttonStyle(.plain)
    }

    // MARK: Today's tasks

    @ViewBuilder
    private func todaySection(_ today: Day) -> some View {
        let tasks = store.tasks(on: today)
        VStack(spacing: 10) {
            HStack {
                SerifTitle(text: L("Today"))
                if !tasks.isEmpty {
                    Button { showEditor = true } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Color.ink)
                            .frame(width: 34, height: 34)
                            .background(Color.card, in: Circle())
                    }
                    .accessibilityLabel(L("New task"))
                }
            }
            .padding(.top, 6)

            if tasks.isEmpty {
                EmptyStateCard(symbol: "sun.max",
                               title: store.activeTasks.isEmpty ? L("No tasks yet") : L("Free day"),
                               message: store.activeTasks.isEmpty
                                   ? L("Create your first task and choose when to repeat it.")
                                   : L("Nothing is scheduled for today."),
                               actionTitle: L("New task")) { showEditor = true }
            } else {
                ForEach(groups(tasks), id: \.0) { title, items in
                    if let title {
                        Text(title.uppercased())
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color.inkSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, 4)
                    }
                    ForEach(items) { TaskRowView(task: $0, day: today) }
                }
            }
        }
    }

    /// Groups tasks by their first time of day; untimed tasks go last under "Any time".
    private func groups(_ tasks: [TaskItem]) -> [(String?, [TaskItem])] {
        let hasTimes = tasks.contains { !$0.timesOfDay.isEmpty }
        guard hasTimes else { return [(nil, tasks)] }
        var result: [(String?, [TaskItem])] = []
        for tod in TimeOfDay.allCases {
            let items = tasks.filter { $0.timesOfDay.min() == tod }
            if !items.isEmpty { result.append((tod.title, items)) }
        }
        let rest = tasks.filter { $0.timesOfDay.isEmpty }
        if !rest.isEmpty { result.append((L("Any time"), rest)) }
        return result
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
                .foregroundStyle(Color.gold)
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

/// Dark taupe tile with serif gold caption.
struct Tile: View {
    let title: String
    let symbol: String

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0x8C8279), Color(hex: 0x5F5750), Color(hex: 0x4A433D)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Image(systemName: symbol)
                .font(.system(size: 64, weight: .ultraLight))
                .foregroundStyle(.white.opacity(0.1))
                .offset(y: -24)
            Text(title)
                .font(.system(size: 14, weight: .medium, design: .serif))
                .tracking(0.6)
                .foregroundStyle(Color(hex: 0xE3C99B))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, 6)
        }
        .frame(height: 120)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

struct QuoteCard: View {
    let day: Day

    private static let quotes: [(en: String, ru: String, author: String, authorRu: String)] = [
        ("We become just by doing just acts, temperate by doing temperate acts, brave by doing brave acts.",
         "Мы становимся справедливыми, совершая справедливые поступки, умеренными — умеренные, храбрыми — смелые.",
         "Aristotle", "Аристотель"),
        ("Well begun is half done.", "Хорошее начало — половина дела.", "Aristotle", "Аристотель"),
        ("It does not matter how slowly you go as long as you do not stop.",
         "Неважно, как медленно ты идёшь, главное — не останавливаться.", "Confucius", "Конфуций"),
        ("A journey of a thousand miles begins with a single step.",
         "Путь в тысячу ли начинается с первого шага.", "Lao Tzu", "Лао-цзы"),
        ("While we are postponing, life speeds by.", "Пока мы откладываем, жизнь проходит мимо.", "Seneca", "Сенека"),
        ("We are what we repeatedly do.", "Мы — то, что мы делаем постоянно.", "Aristotle", "Аристотель"),
        ("Small deeds done are better than great deeds planned.",
         "Маленькое сделанное дело лучше большого задуманного.", "Peter Marshall", "Питер Маршалл"),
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
