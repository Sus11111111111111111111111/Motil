import Foundation
import UserNotifications

/// All reminders are local. Wording is kept discreet because it can appear on the lock screen.
@MainActor
final class NotificationService: NSObject, UNUserNotificationCenterDelegate {
    private let center = UNUserNotificationCenter.current()
    /// Changes whenever a session starts or ends, so a slow start can't schedule alerts for a finished session.
    private var generation = 0
    private let sessionIDs = ["session-nudge", "session-limit"] + (1...4).map { "session-over-\($0)" }

    override init() {
        super.init()
        center.delegate = self
    }

    @discardableResult
    func requestPermission() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
    }

    func isAllowed() async -> Bool {
        let status = await center.notificationSettings().authorizationStatus
        return status == .authorized || status == .provisional
    }

    // MARK: Session timer

    /// Scheduled up front, so the alerts arrive even if the app is closed or the phone is locked.
    func startSession(nudge: Int, limit: Int, alarm: Bool) async {
        endSession()
        let mine = generation
        var alarmSet = false
        if alarm {
            alarmSet = await AlarmService.scheduleLimit(at: Date().addingTimeInterval(TimeInterval(limit * 60)))
            if mine != generation { AlarmService.cancelLimit(); return }
        }
        guard await requestPermission() else { return }
        if nudge < limit {
            await add("session-nudge", tr("\(nudge) minutes"), tr("Time to start wrapping up."), after: nudge)
        }
        // The alarm replaces this one. If it couldn't be set, the notification still comes.
        if !alarmSet {
            await add("session-limit", tr("\(limit) minutes. Time to get up"), tr("Long sits put pressure on the veins. You can always try again later."), after: limit)
        }
        for i in 1...4 {
            await add("session-over-\(i)", tr("Still sitting? \(limit + i * 5) minutes"), tr("Stand up, stretch and end your session."), after: limit + i * 5)
        }
        if mine != generation { center.removePendingNotificationRequests(withIdentifiers: sessionIDs) }
    }

    func endSession() {
        generation += 1
        AlarmService.cancelLimit()
        center.removePendingNotificationRequests(withIdentifiers: sessionIDs)
        center.removeDeliveredNotifications(withIdentifiers: sessionIDs)
    }

    private func add(_ id: String, _ title: String, _ body: String, after minutes: Int) async {
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: TimeInterval(minutes * 60), repeats: false)
        try? await center.add(UNNotificationRequest(identifier: id, content: content(title, body), trigger: trigger))
    }

    // MARK: Daily reminders

    private var nudges: [String] { [
        tr("Small steps add up. A minute is enough."), tr("How is your plan going today?"), tr("A quick check-in keeps your picture complete."),
        tr("You've got this. One small step tonight."), tr("Missed a day? Today is a fine day to restart."),
    ] }

    /// Rebuilds the log reminder and medicine reminders from the current data.
    func refresh(_ data: AppData, now: Date = Date()) async {
        let pending = await center.pendingNotificationRequests().map(\.identifier)
        center.removePendingNotificationRequests(withIdentifiers: pending.filter { $0.hasPrefix("daily-") || $0.hasPrefix("med-") })
        guard await isAllowed() else { return }

        let calendar = Calendar.app
        if data.profile.remindersOn && (data.profile.onboarded || data.baby != nil) {
            let streak = Streak.compute(data, now: now)
            for offset in 0..<7 {
                // Skip today once something is logged.
                if offset == 0 && data.hasLogged(on: now) { continue }
                let time = data.profile.reminderTime
                let day = Day.adding(offset, to: now)
                guard let when = calendar.date(bySettingHour: time.hour, minute: time.minute, second: 0, of: day), when > now else { continue }
                let days = streak.current
                let upNext = offset == (streak.loggedToday ? 1 : 0)
                let body = upNext && days >= 2 ? tr("Open Motil today to keep your \(days)-day streak.") : nudges[offset % nudges.count]
                let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: when)
                let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
                try? await center.add(UNNotificationRequest(identifier: "daily-\(offset)", content: content(tr("Time to check in"), body), trigger: trigger))
            }
        }

        let slots = Set(data.activeMedications.flatMap(\.times)).sorted().prefix(40)
        for slot in slots {
            let trigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: slot.hour, minute: slot.minute), repeats: true)
            try? await center.add(UNNotificationRequest(identifier: "med-\(slot.key)", content: content(tr("Medicine time"), tr("Open Motil to see what's due and tick it off.")), trigger: trigger))
        }
    }

    private func content(_ title: String, _ body: String) -> UNMutableNotificationContent {
        let c = UNMutableNotificationContent()
        c.title = title
        c.body = body
        c.sound = .default
        return c
    }

    // Show alerts even while the timer is on screen.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}
