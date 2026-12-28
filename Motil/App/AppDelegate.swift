import FirebaseCore
import UIKit

/// Starts Firebase when the app opens.
class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        if Self.canStartFirebase { FirebaseApp.configure() }
        AppLock.shared.start()
        return true
    }

    /// Firebase crashes the app if its config file is missing, so a copy built without the file runs without Firebase.
    static let canStartFirebase: Bool = {
        #if DEBUG
        // Screenshots use sample data and shouldn't count as real use.
        if UserDefaults.standard.bool(forKey: "sample") { return false }
        #endif
        return Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil
    }()
}
