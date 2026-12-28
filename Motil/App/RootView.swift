import SwiftUI

struct RootView: View {
    enum Tab: String { case today, food, trends, care }

    @Environment(AppStore.self) private var store
    @State private var tab = RootView.initialTab

    var body: some View {
        #if DEBUG
        switch UserDefaults.standard.string(forKey: "screen") {
        case "medicines", "welcome": OnboardingView()
        case "settings": SettingsView()
        case "condition":
            if let first = store.data.conditions.first { NavigationStack { ConditionView(conditionID: first.id) } }
        default: main
        }
        #else
        main
        #endif
    }

    @ViewBuilder private var main: some View {
        if store.data.profile.onboarded {
            TabView(selection: $tab) {
                TodayView(openCare: { tab = .care }, openFood: { tab = .food })
                    .tabItem { Label("Today", systemImage: "circle.circle") }.tag(Tab.today)
                FoodView()
                    .tabItem { Label("Food", systemImage: "fork.knife") }.tag(Tab.food)
                TrendsView()
                    .tabItem { Label("Trends", systemImage: "chart.xyaxis.line") }.tag(Tab.trends)
                CareView()
                    .tabItem { Label("Care", systemImage: "heart.text.square") }.tag(Tab.care)
            }
            .fullScreenCover(isPresented: flowShown) { FlowView() }
            .alert("Motil", isPresented: noticeShown) {
                Button("OK") { store.notice = nil }
            } message: {
                Text(store.notice ?? "")
            }
            #if DEBUG
            .task { openDebugScreen() }
            #endif
        } else {
            OnboardingView()
        }
    }

    private var flowShown: Binding<Bool> {
        Binding(get: { store.flow != nil }, set: { if !$0 { store.flow = nil } })
    }

    private var noticeShown: Binding<Bool> {
        Binding(get: { store.notice != nil }, set: { if !$0 { store.notice = nil } })
    }

    private static var initialTab: Tab {
        #if DEBUG
        if let name = UserDefaults.standard.string(forKey: "screen"), let tab = Tab(rawValue: name) { return tab }
        #endif
        return .today
    }

    #if DEBUG
    private func openDebugScreen() {
        switch UserDefaults.standard.string(forKey: "screen") {
        case "session": store.startSession()
        case "wrapup": store.startSession(at: Date(timeIntervalSinceNow: -6 * 60 - 42))
        case "over": store.startSession(at: Date(timeIntervalSinceNow: -12 * 60 - 8))
        case "log": store.newManualLog()
        case "result": if let last = store.data.movements.last { store.flow = .result(last.id) }
        default: break
        }
    }
    #endif
}

/// Timer, then log, then result, all in one cover so steps never race each other.
struct FlowView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        Group {
            switch store.flow {
            case .session: SessionView()
            case .log(let draft, let isNew): StoolLogView(log: draft, isNew: isNew)
            case .result(let id): ResultView(logID: id)
            case nil: Color.clear
            }
        }
        .interactiveDismissDisabled()
    }
}
