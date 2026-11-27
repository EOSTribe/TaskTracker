import Charts
import SwiftUI

struct AnalyticsView: View {
    @Environment(TaskStore.self) private var store

    private struct DayPoint: Identifiable {
        let day: Day
        let done: Int
        let scheduled: Int
        var id: String { day.key }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    summary
                    chart
                    perTask
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .background(Color.appBackground)
            .navigationTitle(L("Analytics"))
            .navigationDestination(for: UUID.self) { TaskDetailView(taskID: $0) }
        }
    }

    private var summary: some View {
        let week = store.completionRate(lastDays: 7)
        let month = store.completionRate(lastDays: 30)
        let best = store.activeTasks.map { store.currentStreak($0) }.max() ?? 0
        return LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            StatTile(symbol: "calendar", title: L("Last 7 days"), value: percent(week), tint: .green)
            StatTile(symbol: "calendar.circle", title: L("Last 30 days"), value: percent(month), tint: .blue)
            StatTile(symbol: "flame.fill", title: L("Top streak"), value: Fmt.days(best), tint: .orange)
            StatTile(symbol: "checkmark.seal", title: L("Completed"), value: Fmt.times(store.totalCompletions), tint: Color.lavender)
            StatTile(symbol: "timer", title: L("Focused time"), value: Fmt.duration(store.totalSeconds / 60), tint: .teal)
            StatTile(symbol: "sun.max", title: L("Days with app"), value: Fmt.days(max(1, store.profile.usageDays.count)), tint: .yellow)
        }
    }

    private var chart: some View {
        let today = Day.today
        let points = (0..<14).reversed().map { offset -> DayPoint in
            let d = today.adding(days: -offset)
            let t = store.dayTotals(d)
            return DayPoint(day: d, done: t.done, scheduled: t.scheduled)
        }
        return VStack(alignment: .leading, spacing: 12) {
            Text(L("Last 14 days")).font(.headline).foregroundStyle(Color.ink)
            Chart {
                ForEach(points) { p in
                    // Stacked: done (gold) + still-open part of the plan (grey) = planned total.
                    BarMark(x: .value("Day", p.day.date, unit: .day), y: .value("Count", p.done))
                        .foregroundStyle(Color.lavender)
                    BarMark(x: .value("Day", p.day.date, unit: .day), y: .value("Count", max(0, p.scheduled - p.done)))
                        .foregroundStyle(Color.pill)
                }
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .day, count: 2)) { _ in
                    AxisValueLabel(format: .dateTime.day(), centered: true)
                }
            }
            .chartYAxis { AxisMarks(position: .leading) }
            .frame(height: 180)
            HStack(spacing: 16) {
                legend(Color.lavender, L("Done"))
                legend(Color.pill, L("Planned"))
            }
            .font(.caption)
            .foregroundStyle(Color.inkSecondary)
        }
        .card()
    }

    private func legend(_ color: Color, _ text: String) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 3).fill(color).frame(width: 12, height: 12)
            Text(text)
        }
    }

    @ViewBuilder
    private var perTask: some View {
        let tasks = store.activeTasks
        if tasks.isEmpty {
            EmptyStateCard(symbol: "chart.pie", title: L("No data yet"),
                           message: L("Create habits and complete them to see your progress here."))
        } else {
            VStack(alignment: .leading, spacing: 10) {
                SerifTitle(text: L("Habits"))
                ForEach(tasks) { task in
                    let today = Day.today
                    let s = store.stats(task, from: today.adding(days: -29), to: today)
                    let rate = (s.success + s.missed) == 0 ? 0 : Double(s.success) / Double(s.success + s.missed)
                    NavigationLink(value: task.id) {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 12) {
                                IconTile(symbol: task.icon, color: task.color.color, size: 34)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(task.title).font(.body.weight(.semibold)).foregroundStyle(Color.ink)
                                    Text(LF("%@ in 30 days", Fmt.times(s.completions)))
                                        .font(.caption).foregroundStyle(Color.inkSecondary)
                                }
                                Spacer()
                                Label("\(store.currentStreak(task))", systemImage: "flame.fill")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.orange)
                            }
                            ProgressView(value: rate).tint(task.color.color)
                        }
                        .card(padding: 14)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func percent(_ v: Double) -> String {
        v.formatted(.percent.precision(.fractionLength(0)).locale(Localizer.shared.locale))
    }
}
