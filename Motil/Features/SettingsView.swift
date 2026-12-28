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

    var body: some View {
        NavigationStack {
            Form {
                Section("You") {
                    TextField("Name", text: field(\.name))
                    Stepper("Age: \(store.data.profile.age)", value: field(\.age), in: 18...110)
                    Picker("Sex, for fiber goal", selection: field(\.fiberGroup)) {
                        ForEach(FiberGroup.allCases) { Text($0.title).tag($0) }
                    }
                    LabeledContent("Fiber goal", value: "\(Int(store.data.profile.fiberGoal)) g a day")
                    Stepper("Water goal: \(Format.number(store.data.profile.waterGoal / 1000)) L", value: field(\.waterGoal), in: 1000...5000, step: 250)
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
                Section {
                    if !HealthService.isAllowedBySigning {
                        LabeledContent("Apple Health", value: "Not available")
                    } else if store.data.profile.healthOn {
                        LabeledContent("Apple Health", value: "Connected")
                    } else {
                        Button("Connect Apple Health") { Task { healthProblem = await store.connectHealth() } }
                    }
                } footer: {
                    if !HealthService.isAllowedBySigning {
                        Text(HealthService.signingProblem)
                    } else {
                        Text(healthProblem ?? "Motil only reads heart rate. If nothing shows up, check Health, then your profile picture, Apps, Motil.")
                    }
                }
                Section {
                    if let exportURL { ShareLink("Export logs (CSV)", item: exportURL) }
                    Button("Erase all data", role: .destructive) { confirmErase = true }
                } header: {
                    Text("Your data")
                } footer: {
                    Text("Everything stays on this iPhone and in your own backups. Motil has no account and no server.")
                }
                Section { NavigationLink("Sources") { SourcesView() } } footer: {
                    Text("Motil is a tracker for general wellness. It doesn't diagnose, treat or replace medical care.")
                }
            }
            .appForm()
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
                Text("This deletes every log, medicine and setting. It can't be undone.")
            }
        }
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
