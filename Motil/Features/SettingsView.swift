import SwiftUI
import UIKit

struct SettingsView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var exportURL: URL?
    @State private var confirmErase = Debug.opensRows
    @State private var notificationsAllowed = true
    @State private var alarmRefused = false
    @State private var healthProblem: String?
    @State private var signInProblem: String?
    @State private var isSigningIn = false
    @State private var confirmSignOut = false

    var body: some View {
        NavigationStack {
            Page {
                if CloudSync.isAvailable { accountSection }
                RowGroup("You") {
                    InputField("Name", text: field(\.name))
                    PillPicker(options: FiberGroup.choices.map { ($0, $0.title) }, selection: field(\.fiberGroup))
                    Hairline()
                    Text("Age").font(.app(.footnote)).foregroundStyle(.muted)
                    Ruler(title: "Age", value: field(\.age), range: Profile.ages, numeral: 36)
                    Hairline()
                    ValueRow("Fiber goal", "\(Int(store.data.profile.fiberGoal)) g a day")
                    Hairline()
                    StepRow("Water goal", text: "\(Format.number(store.data.profile.waterGoal / 1000)) L", value: field(\.waterGoal), in: 750...5000, step: 250)
                }
                RowGroup("Toilet timer", note: "Colorectal surgeons suggest about 5 minutes, and no more than 10. \(alarmNote)") {
                    TimeLimitSteppers(nudge: field(\.nudgeMinutes), limit: field(\.limitMinutes))
                    Hairline()
                    SwitchRow("Loud alarm at the limit", isOn: Binding(
                        get: { store.data.profile.limitAlarm == true && AlarmService.isAvailable },
                        set: { on in Task { await setAlarm(on) } }))
                        .disabled(!AlarmService.isAvailable)
                }
                RowGroup("Reminders", note: notificationsAllowed ? "" : "Notifications are off, so the timer can't alert you when your phone is locked.") {
                    SwitchRow("Daily check-in reminder", isOn: field(\.remindersOn))
                    if store.data.profile.remindersOn {
                        Hairline()
                        DateRow("Time", date: Binding(
                            get: { store.data.profile.reminderTime.date },
                            set: { new in store.updateProfile { $0.reminderTime = ClockTime(new) } }), parts: .time)
                    }
                    if !notificationsAllowed {
                        Hairline()
                        ActionRow("Turn on notifications", icon: "bell") { Task { await allowNotifications() } }
                    }
                }
                healthSection
                RowGroup("Your data", note: privacyNote) {
                    if let exportURL {
                        ShareLink(item: exportURL) {
                            HStack(spacing: 12) {
                                Icon("share", size: 18)
                                Text("Export logs (CSV)")
                                Spacer(minLength: 0)
                            }
                            .frame(minHeight: 40)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        Hairline()
                    }
                    ActionRow("Erase all data", icon: "trash-2", tint: Theme.bad) { confirmErase = true }
                }
                RowGroup(note: "Motil is a tracker for general wellness. It doesn't diagnose, treat or replace medical care.") {
                    NavigationLink { SourcesView() } label: {
                        HStack {
                            IconText("Sources", icon: "library", size: 18)
                            Spacer()
                            ArrowDot()
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .screen("Settings", trailing: BarAction(title: "Done") { dismiss() }, hasBack: false)
            .task {
                notificationsAllowed = await store.notifications.isAllowed()
                makeExport()
            }
        }
        .dialog("Erase everything?", isPresented: $confirmErase, message: store.cloud.isSignedIn
                ? "This deletes every log, medicine and setting here, online and on your other devices. It can't be undone."
                : "This deletes every log, medicine and setting. It can't be undone.", actions: [
            DialogAction(title: "Erase all data", destructive: true) { dismiss(); store.eraseEverything() },
        ])
        .dialog("Sign out?", isPresented: $confirmSignOut, message: "Your synced logs stay online for when you sign in again.", actions: signOutChoices)
    }

    private var accountSection: some View {
        RowGroup("Account", note: accountNote) {
            if store.cloud.isSignedIn {
                ValueRow("Google", store.cloud.email ?? "Signed in")
                Hairline()
                switch store.cloud.status {
                case .upToDate: ValueRow("Sync", "Up to date")
                case .problem: ActionRow("Try syncing again", icon: "refresh-cw") { store.cloud.start() }
                default: ValueRow("Sync", "Syncing")
                }
                Hairline()
                ActionRow("Sign out", icon: "log-out") { confirmSignOut = true }
            } else {
                ActionRow("Sign in with Google", icon: "circle-user-round") { signIn() }.disabled(isSigningIn)
            }
        }
    }

    private var accountNote: String {
        if case .problem(let text) = store.cloud.status { return text }
        return signInProblem ?? "Signing in keeps your logs, medicines and plan the same on your iPhone and iPad. They're stored in Motil's online database on Google Firebase, where the people who run Motil can technically see them. Apple Health data isn't included."
    }

    private var signOutChoices: [DialogAction] {
        var choices = [DialogAction(title: "Sign out and keep my logs here") { store.cloud.signOut() }]
        // Only offered when everything has been sent, so nothing can be lost.
        if store.cloud.status == .upToDate {
            choices.append(DialogAction(title: "Sign out and remove my logs from this device", destructive: true) {
                dismiss()
                store.cloud.signOut()
                store.eraseEverything()
            })
        }
        return choices
    }

    private func signIn() {
        isSigningIn = true
        Task {
            signInProblem = await store.cloud.signIn()
            isSigningIn = false
        }
    }

    private var privacyNote: String {
        guard AppDelegate.canStartFirebase else { return "Everything stays on this device and in your own backups. Motil has no server." }
        let usage = " Motil sends basic usage data, such as when the app is opened, your device model and your region, to Google Firebase."
        return (store.cloud.isSignedIn
                ? "Your logs are on this device and in your Motil account. Apple Health data stays on this device."
                : "Your logs and Apple Health data stay on this device and in your own backups.") + usage
    }

    private var healthSection: some View {
        let profile = store.data.profile
        let note = "\u{201C}All\u{201D} adds sleep, steps, exercise, energy, water, fiber, caffeine, heart rate variability, breathing rate, temperature, weight and gut symptoms. Motil only reads them, on this device. To choose one by one, open Health, tap your picture, then Apps, then Motil."
        return RowGroup("Apple Health", note: HealthService.isAllowedBySigning ? (healthProblem ?? note) : HealthService.signingProblem) {
            if HealthService.isAllowedBySigning {
                SwitchRow("Heart rate during visits", isOn: Binding(get: { profile.healthOn }, set: { on in
                    if on { connect(everything: false) } else { store.disconnectHealth() }
                }))
                Hairline()
                SwitchRow("All gut-related data", isOn: Binding(get: { profile.healthAll == true }, set: { on in connect(everything: on) }))
            } else {
                ValueRow("Apple Health", "Not available")
            }
        }
    }

    private func connect(everything: Bool) {
        Task { healthProblem = await store.connectHealth(everything: everything) }
    }

    private func field<Value>(_ path: WritableKeyPath<Profile, Value>) -> Binding<Value> {
        Binding(get: { store.data.profile[keyPath: path] }, set: { new in store.updateProfile { $0[keyPath: path] = new } })
    }

    private var alarmNote: String {
        if !AlarmService.isAvailable { return "The loud alarm needs iOS 26 or later." }
        if alarmRefused { return "Alarms are turned off for Motil. Allow them in the Settings app, then try again." }
        return "The alarm rings out loud even in silent mode or a Focus, so think about where you'll be."
    }

    private func setAlarm(_ on: Bool) async {
        let allowed = on ? await AlarmService.requestPermission() : false
        alarmRefused = on && !allowed
        store.updateProfile { $0.limitAlarm = allowed }
    }

    private func allowNotifications() async {
        notificationsAllowed = await store.notifications.requestPermission()
        // After a first refusal iOS won't ask again, so the switch lives in the Settings app.
        if !notificationsAllowed, let url = URL(string: UIApplication.openNotificationSettingsURLString) {
            await UIApplication.shared.open(url)
        }
    }

    private func makeExport() {
        guard !store.data.stools.isEmpty else { return }
        let url = Export.fileURL
        if (try? Data(Export.csv(store.data).utf8).write(to: url, options: [.atomic, .completeFileProtection])) != nil { exportURL = url }
    }
}

/// Keeps the nudge at or below the limit.
struct TimeLimitSteppers: View {
    @Binding var nudge: Int
    @Binding var limit: Int

    var body: some View {
        StepRow("First nudge", text: "\(nudge) min", value: $nudge, in: 2...15, step: 1)
            .onChange(of: nudge) { _, new in if new > limit { limit = new } }
        Hairline()
        StepRow("Firm alert", text: "\(limit) min", value: $limit, in: 3...30, step: 1)
            .onChange(of: limit) { _, new in if new < nudge { nudge = new } }
    }
}
