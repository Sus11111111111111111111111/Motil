import SwiftUI

@main
struct MotilApp: App {
    @State private var store = MotilApp.makeStore()
    @Environment(\.scenePhase) private var phase

    init() { Typeface.applyToSystemBars() }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .font(.app(.body))
                .tint(Theme.ink)
        }
        .onChange(of: phase, initial: true) { _, new in
            if new == .active { Task { await store.becameActive() } }
        }
    }

    @MainActor
    private static func makeStore() -> AppStore {
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "sample") { return AppStore(sample: SampleData.make()) }
        #endif
        return AppStore()
    }
}
