import LocalAuthentication
import Observation
import SwiftUI
import UIKit

/// Keeps the logs out of sight: behind Face ID, Touch ID or the passcode if someone wants that, and always hidden in the app switcher.
@MainActor
@Observable
final class AppLock {
    static let shared = AppLock()

    private static let key = "appLock"
    private(set) var isOn = UserDefaults.standard.bool(forKey: AppLock.key)
    private(set) var isLocked = UserDefaults.standard.bool(forKey: AppLock.key)
    /// A cancelled question isn't asked again until the button is tapped or the app is opened again.
    @ObservationIgnored private var hasAsked = false
    @ObservationIgnored private var isAsking = false
    @ObservationIgnored private var covers: [ObjectIdentifier: UIWindow] = [:]
    @ObservationIgnored private var watchers: [NSObjectProtocol] = []

    private enum Moment { case entering, active, leaving, background, gone }

    /// Call once, when the app opens.
    func start() {
        guard watchers.isEmpty else { return }
        let moments: [(Notification.Name, Moment)] = [
            (UIScene.willEnterForegroundNotification, .entering), (UIScene.didActivateNotification, .active),
            (UIScene.willDeactivateNotification, .leaving), (UIScene.didEnterBackgroundNotification, .background), (UIScene.didDisconnectNotification, .gone),
        ]
        for (name, moment) in moments {
            watchers.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: nil) { note in
                // iOS posts these on the main thread, and the cover has to be there before this returns.
                MainActor.assumeIsolated {
                    if let scene = note.object as? UIWindowScene { AppLock.shared.scene(scene, moment) }
                }
            })
        }
    }

    private func scene(_ scene: UIWindowScene, _ moment: Moment) {
        switch moment {
        case .entering: cover(scene, isLocked)
        case .active:
            cover(scene, isLocked)
            if isLocked && !hasAsked { Task { await unlock() } }
        case .leaving: if isOn { cover(scene, true) }
        case .background:
            if isOn { isLocked = true; hasAsked = false }
            cover(scene, true)
        case .gone: covers[ObjectIdentifier(scene)] = nil
        }
    }

    /// A window of its own, so it also hides panels and questions that are open.
    private func cover(_ scene: UIWindowScene, _ isShown: Bool) {
        let id = ObjectIdentifier(scene)
        guard isShown else {
            covers[id]?.isHidden = true
            covers[id] = nil
            return
        }
        guard covers[id] == nil else { return }
        let window = UIWindow(windowScene: scene)
        window.windowLevel = .alert + 1
        window.overrideUserInterfaceStyle = .light
        window.rootViewController = UIHostingController(rootView: LockCover())
        window.isHidden = false
        covers[id] = window
    }

    // MARK: Asking

    func unlock() async {
        guard isLocked, !isAsking else { return }
        hasAsked = true
        guard await ask() == nil else { return }
        isLocked = false
        for window in covers.values { window.isHidden = true }
        covers = [:]
    }

    /// Switching it on or off needs the same proof. Returns what went wrong, or nil.
    func set(_ on: Bool) async -> String? {
        guard on != isOn else { return nil }
        if let problem = await ask(mustExist: on) { return problem }
        isOn = on
        isLocked = false
        UserDefaults.standard.set(on, forKey: Self.key)
        return nil
    }

    private func ask(mustExist: Bool = false) async -> String? {
        isAsking = true
        defer { isAsking = false }
        let context = LAContext()
        var problem: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &problem) else {
            // Without a passcode on the device there's nothing to check, and nobody should lose their logs over that.
            if problem?.code == LAError.Code.passcodeNotSet.rawValue && !mustExist { return nil }
            return tr("Set a passcode for this device in the Settings app first.")
        }
        do {
            return try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: tr("Unlock your logs")) ? nil : tr("That didn't work. Try again.")
        } catch {
            return tr("That didn't work. Try again.")
        }
    }
}

/// What's seen instead of the logs.
struct LockCover: View {
    /// Test pictures show the locked look without locking anything.
    var isLocked: Bool?
    private let lock = AppLock.shared

    init(isLocked: Bool? = nil) { self.isLocked = isLocked }

    var body: some View {
        VStack(spacing: 22) {
            PulseGlyph()
                .stroke(Theme.ink, style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
                .frame(width: 34, height: 34)
                .frame(width: 84, height: 84)
                .background(Color.white, in: Circle())
                .overlay(Circle().strokeBorder(Theme.hairline, lineWidth: 1))
                .accessibilityHidden(true)
            if isLocked ?? lock.isLocked {
                Text(tr("Motil is locked")).font(.app(.title2))
                Button(tr("Unlock")) { Task { await lock.unlock() } }.buttonStyle(PrimaryButtonStyle()).frame(maxWidth: 260)
            }
        }
        .foregroundStyle(Theme.ink)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { Backdrop() }
        .spoken()
    }
}
