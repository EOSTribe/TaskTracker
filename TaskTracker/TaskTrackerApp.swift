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
    case planner, today, analytics
}

struct RootView: View {
    @Environment(TaskStore.self) private var store
    @State private var tab: AppTab = .today

    var body: some View {
        TabView(selection: $tab) {
            Tab(L("Planner"), systemImage: "calendar", value: AppTab.planner) {
                PlannerView()
            }
            Tab(L("Today"), systemImage: "house", value: AppTab.today) {
                TodayView(tab: $tab)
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
