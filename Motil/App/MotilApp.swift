import SwiftUI

@main
struct MotilApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var store = MotilApp.makeStore()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            WindowReader { RootView() }
                .spoken()
                // A new language redraws everything from the start.
                .id(store.language)
                .debugCanvas()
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

extension View {
    /// Draws the app at another window size, scaled to fit, so the screenshot script can show a sideways iPad. Does nothing in the real app.
    @ViewBuilder func debugCanvas() -> some View {
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "sideways") {
            GeometryReader { geo in
                frame(width: 1194, height: 834)
                    .scaleEffect(geo.size.width / 1194, anchor: .topLeading)
            }
        } else {
            self
        }
        #else
        self
        #endif
    }
}
