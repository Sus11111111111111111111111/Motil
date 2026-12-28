import FirebaseAnalytics
import Foundation

/// Basic counts, such as how often the app is opened. Off until someone turns it on. Info.plist keeps Firebase quiet until then.
@MainActor
enum UsageStatistics {
    private static let key = "usageStatistics"

    static var isOn: Bool {
        get { UserDefaults.standard.bool(forKey: key) }
        set {
            UserDefaults.standard.set(newValue, forKey: key)
            guard AppDelegate.canStartFirebase else { return }
            Analytics.setAnalyticsCollectionEnabled(newValue)
            if !newValue { Analytics.resetAnalyticsData() }
        }
    }
}
