import Foundation
#if canImport(AlarmKit)
import AlarmKit
import SwiftUI
#endif

/// An optional alarm for the time limit. Unlike notifications, it rings through silent mode and Focus. Needs iOS 26.
@MainActor
enum AlarmService {
    /// One fixed id, so an alarm left over from before the app was closed can still be found and stopped.
    private static let limitID = UUID(uuidString: "6D6F7469-6C00-4000-8000-000000000001")!

    static var isAvailable: Bool {
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) { return true }
        #endif
        return false
    }

    static func requestPermission() async -> Bool {
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) {
            return (try? await AlarmManager.shared.requestAuthorization()) == .authorized
        }
        #endif
        return false
    }

    /// Returns false if the alarm couldn't be set, so the caller can fall back to a notification.
    static func scheduleLimit(at date: Date) async -> Bool {
        cancelLimit()
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) {
            guard AlarmManager.shared.authorizationState == .authorized else { return false }
            let stop = AlarmButton(text: LocalizedStringResource(stringLiteral: tr("Stop")), textColor: .white, systemImageName: "stop.circle")
            let alert = AlarmPresentation.Alert(title: LocalizedStringResource(stringLiteral: tr("Time to get up")), stopButton: stop)
            let attributes = AlarmAttributes<LimitAlarmMetadata>(
                presentation: AlarmPresentation(alert: alert), metadata: LimitAlarmMetadata(), tintColor: Theme.accent)
            return (try? await AlarmManager.shared.schedule(id: limitID, configuration: .alarm(schedule: .fixed(date), attributes: attributes))) != nil
        }
        #endif
        return false
    }

    /// Silences the alarm if it is ringing and removes it if it is still waiting.
    static func cancelLimit() {
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) {
            try? AlarmManager.shared.stop(id: limitID)
            try? AlarmManager.shared.cancel(id: limitID)
        }
        #endif
    }
}

#if canImport(AlarmKit)
@available(iOS 26.0, *)
nonisolated struct LimitAlarmMetadata: AlarmMetadata {}
#endif
