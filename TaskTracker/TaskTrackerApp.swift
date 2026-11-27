//
//  TaskTrackerApp.swift
//  TaskTracker
//

import SwiftUI

@main
struct TaskTrackerApp: App {
    @State private var store = TaskStore.shared
    @State private var localizer = Localizer.shared
    @Environment(\.scenePhase) private var scenePhase

    init() {
        NotificationManager.shared.configure()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(\.locale, localizer.locale)
                .environment(\.calendar, localizer.calendar)
                .onChange(of: scenePhase, initial: true) { _, phase in
                    if phase == .active {
                        store.markUsageToday()
                        store.scheduleReminderRefresh()
                    }
                }
        }
    }
}

enum AppTab: Hashable {
    case calendar, home, analytics
}

struct RootView: View {
    @Environment(TaskStore.self) private var store
    @State private var tab: AppTab = .home

    var body: some View {
        TabView(selection: $tab) {
            Tab(L("Calendar"), systemImage: "calendar", value: AppTab.calendar) {
                CalendarView()
            }
            Tab(L("Home"), systemImage: "house", value: AppTab.home) {
                HomeView()
            }
            Tab(L("Analytics"), systemImage: "chart.pie", value: AppTab.analytics) {
                AnalyticsView()
            }
        }
        .tint(Color.ink)
        .fullScreenCover(isPresented: .constant(!store.profile.onboarded)) {
            OnboardingView()
        }
    }
}
