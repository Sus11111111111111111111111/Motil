import SwiftUI
import UIKit

struct SettingsView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var exportURL: URL?
    @State private var confirmErase = false
    @State private var notificationsAllowed = true
    @State private var alarmRefused = false
    @State private var healthProblem: String?
    @State private var signInProblem: String?
    @State private var isSigningIn = false
    @State private var confirmSignOut = false

    var body: some View {
        NavigationStack {
            Form {
                if CloudSync.isAvailable { accountSection }
                Section("You") {
                    TextField("Name", text: field(\.name))
                    Picker("Age", selection: field(\.age)) {
                        ForEach(Profile.ages, id: \.self) { Text("\($0)").tag($0) }
                    }
                    Picker("Sex", selection: field(\.fiberGroup)) {
                        ForEach(FiberGroup.choices) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    LabeledContent("Fiber goal", value: "\(Int(store.data.profile.fiberGoal)) g a day")
                    Stepper("Water goal: \(Format.number(store.data.profile.waterGoal / 1000)) L", value: field(\.waterGoal), in: 750...5000, step: 250)
                }
                Section {
                    TimeLimitSteppers(nudge: field(\.nudgeMinutes), limit: field(\.limitMinutes))
                    Toggle("Loud alarm at the limit", isOn: Binding(
                        get: { store.data.profile.limitAlarm == true && AlarmService.isAvailable },
                        set: { on in Task { await setAlarm(on) } }))
                        .disabled(!AlarmService.isAvailable)
                } header: {
                    Text("Toilet timer")
                } footer: {
                    Text("Colorectal surgeons suggest about 5 minutes, and no more than 10. \(alarmNote)")
                }
                Section {
                    Toggle("Daily check-in reminder", isOn: field(\.remindersOn))
                    if store.data.profile.remindersOn {
                        DatePicker("Time", selection: Binding(
                            get: { store.data.profile.reminderTime.date },
                            set: { new in store.updateProfile { $0.reminderTime = ClockTime(new) } }), displayedComponents: .hourAndMinute)
                    }
                    if !notificationsAllowed {
                        Button("Turn on notifications") { Task { await allowNotifications() } }
                    }
                } header: {
                    Text("Reminders")
                } footer: {
                    if !notificationsAllowed { Text("Notifications are off, so the timer can't alert you when your phone is locked.") }
                }
                healthSection
                Section {
                    if let exportURL { ShareLink("Export logs (CSV)", item: exportURL) }
                    Button("Erase all data", role: .destructive) { confirmErase = true }
                } header: {
                    Text("Your data")
                } footer: {
                    Text(privacyNote)
                }
                Section { NavigationLink("Sources") { SourcesView() } } footer: {
                    Text("Motil is a tracker for general wellness. It doesn't diagnose, treat or replace medical care.")
                }
            }
            .appForm()
            .debugAnchor()
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .task {
                notificationsAllowed = await store.notifications.isAllowed()
                makeExport()
            }
            .confirmationDialog("Erase everything?", isPresented: $confirmErase, titleVisibility: .visible) {
                Button("Erase all data", role: .destructive) { dismiss(); store.eraseEverything() }
            } message: {
                Text(store.cloud.isSignedIn
                     ? "This deletes every log, medicine and setting here, online and on your other devices. It can't be undone."
                     : "This deletes every log, medicine and setting. It can't be undone.")
            }
        }
    }

    private var accountSection: some View {
        Section {
            if store.cloud.isSignedIn {
                LabeledContent("Google", value: store.cloud.email ?? "Signed in")
                switch store.cloud.status {
                case .upToDate: LabeledContent("Sync", value: "Up to date")
                case .problem: Button("Try syncing again") { store.cloud.start() }
                default: LabeledContent("Sync", value: "Syncing")
                }
                Button("Sign out") { confirmSignOut = true }
            } else {
                Button { signIn() } label: { Label("Sign in with Google", systemImage: "person.crop.circle") }.disabled(isSigningIn)
            }
        } header: {
            Text("Account")
        } footer: {
            if case .problem(let text) = store.cloud.status {
                Text(text)
            } else {
                Text(signInProblem ?? "Signing in keeps your logs, medicines and plan the same on your iPhone and iPad. They're stored in Motil's online database on Google Firebase, where the people who run Motil can technically see them. Apple Health data isn't included.")
            }
        }
        .confirmationDialog("Sign out?", isPresented: $confirmSignOut, titleVisibility: .visible) {
            Button("Sign out and keep my logs here") { store.cloud.signOut() }
            // Only offered when everything has been sent, so nothing can be lost.
            if store.cloud.status == .upToDate {
                Button("Sign out and remove my logs from this device", role: .destructive) {
                    dismiss()
                    store.cloud.signOut()
                    store.eraseEverything()
                }
            }
        } message: {
            Text("Your synced logs stay online for when you sign in again.")
        }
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

    @ViewBuilder private var healthSection: some View {
        let profile = store.data.profile
        Section {
            if !HealthService.isAllowedBySigning {
                LabeledContent("Apple Health", value: "Not available")
            } else {
                Toggle("Heart rate during visits", isOn: Binding(get: { profile.healthOn }, set: { on in
                    if on { connect(everything: false) } else { store.disconnectHealth() }
                }))
                Toggle("All gut-related data", isOn: Binding(get: { profile.healthAll == true }, set: { on in connect(everything: on) }))
            }
        } header: {
            Text("Apple Health")
        } footer: {
            if !HealthService.isAllowedBySigning {
                Text(HealthService.signingProblem)
            } else {
                Text(healthProblem ?? "\u{201C}All\u{201D} adds sleep, steps, exercise, energy, water, fiber, caffeine, heart rate variability, breathing rate, temperature, weight and gut symptoms. Motil only reads them, on this device. To choose one by one, open Health, tap your picture, then Apps, then Motil.")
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
        Stepper("First nudge: \(nudge) min", value: $nudge, in: 2...15)
            .onChange(of: nudge) { _, new in if new > limit { limit = new } }
        Stepper("Firm alert: \(limit) min", value: $limit, in: 3...30)
            .onChange(of: limit) { _, new in if new < nudge { nudge = new } }
    }
}
