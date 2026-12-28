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
    @State private var accountResult: Note?
    @State private var changingEmail = false
    @State private var deletingAccount = false
    @State private var copyURL: URL?
    @State private var statistics = UsageStatistics.isOn
    @State private var lockProblem: String?
    @State private var confirmReset = false
    @State private var confirmSignOut = false
    @State private var editingBaby: Baby?
    @State private var confirmRemoveBaby = false

    var body: some View {
        NavigationStack {
            Page {
                RowGroup(tr("Language")) { LanguagePicker() }
                babySection
                if CloudSync.isAvailable { accountSection }
                if store.data.profile.onboarded { personal }
                RowGroup(tr("Reminders"), note: notificationsAllowed ? "" : tr("Notifications are off, so the timer can't alert you when your phone is locked.")) {
                    SwitchRow(tr("Daily check-in reminder"), isOn: field(\.remindersOn))
                    if store.data.profile.remindersOn {
                        Hairline()
                        DateRow(tr("Time"), date: Binding(
                            get: { store.data.profile.reminderTime.date },
                            set: { new in store.updateProfile { $0.reminderTime = ClockTime(new) } }), parts: .time)
                    }
                    if !notificationsAllowed {
                        Hairline()
                        ActionRow(tr("Turn on notifications"), icon: "bell") { Task { await allowNotifications() } }
                    }
                }
                if store.data.profile.onboarded { healthSection }
                RowGroup(tr("Privacy lock"), note: lockProblem ?? tr("Asks for Face ID, Touch ID or your passcode every time Motil opens. Only for this device.")) {
                    SwitchRow(tr("Lock Motil"), isOn: Binding(get: { AppLock.shared.isOn }, set: { on in Task { lockProblem = await AppLock.shared.set(on) } }))
                }
                RowGroup(tr("Your data"), note: privacyNote) {
                    if let exportURL {
                        share(exportURL, tr("Export logs (CSV)"))
                        Hairline()
                    }
                    if let copyURL {
                        share(copyURL, tr("Export everything (JSON)"))
                        Hairline()
                    }
                    if AppDelegate.canStartFirebase {
                        SwitchRow(tr("Share usage statistics"), isOn: $statistics).onChange(of: statistics) { _, on in UsageStatistics.isOn = on }
                        Hairline()
                    }
                    ActionRow(tr("Erase all data"), icon: "trash-2", tint: Theme.bad) { confirmErase = true }
                }
                RowGroup(tr("Terms and privacy"), note: agreementNote) {
                    ForEach(Legal.Document.allCases) { document in
                        if document != .terms { Hairline() }
                        NavigationLink { LegalPage(document: document).screen(document.title) } label: {
                            HStack {
                                IconText(document.title, icon: document == .terms ? "scroll-text" : "shield", size: 18)
                                Spacer()
                                ArrowDot()
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    if let contact = Legal.contact {
                        Hairline()
                        ValueRow(tr("Contact"), contact)
                    }
                }
                RowGroup(note: tr("Motil is a tracker for general wellness. It doesn't diagnose, treat or replace medical care.")) {
                    NavigationLink { SourcesView() } label: {
                        HStack {
                            IconText(tr("Sources"), icon: "library", size: 18)
                            Spacer()
                            ArrowDot()
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .screen(tr("Settings"), trailing: BarAction(title: tr("Done")) { dismiss() }, hasBack: false)
            .task {
                await store.cloud.refreshAccount()
                notificationsAllowed = await store.notifications.isAllowed()
                makeExport()
            }
        }
        .onDisappear { Export.clean() }
        .dialog(tr("Erase everything?"), isPresented: $confirmErase, message: store.cloud.isSignedIn
                ? tr("This deletes every log, medicine and setting here, online and on your other devices. It can't be undone.")
                : tr("This deletes every log, medicine and setting. It can't be undone."), actions: [
            DialogAction(title: tr("Erase all data"), destructive: true) { dismiss(); store.eraseEverything(keepingAgreement: true) },
        ])
        .sheet(item: $editingBaby) { BabySetupView(baby: $0).panelSheet() }
        .dialog(tr("Remove the baby?"), isPresented: $confirmRemoveBaby, message: tr("This deletes every diaper, feed and condition of your baby. It can't be undone."), actions: [
            DialogAction(title: tr("Remove"), destructive: true) { dismiss(); store.removeBaby() },
        ])
        .sheet(isPresented: $changingEmail) { ChangeEmailView().panelSheet() }
        .sheet(isPresented: $deletingAccount) { DeleteAccountView().panelSheet() }
        .dialog(tr("Reset your password?"), isPresented: $confirmReset, message: tr("We'll email you a link to choose a new one. After that, every device asks you to sign in again. Your logs stay."), actions: [
            DialogAction(title: tr("Send the link")) { resetPassword() },
        ])
        .dialog(tr("Sign out?"), isPresented: $confirmSignOut, message: tr("Your synced logs stay online for when you sign in again."), actions: signOutChoices)
    }

    /// Switches between the person's own side and the baby's.
    private var babySection: some View {
        RowGroup(tr("Who this is for"), note: store.data.baby == nil ? tr("Baby mode is for children of 2 and under, with its own logs, care and warning signs.") : "") {
            if let baby = store.data.baby {
                PillPicker(options: [(false, tr("Me")), (true, baby.name.trimmingCharacters(in: .whitespaces).isEmpty ? tr("My baby") : baby.name)],
                           selection: Binding(get: { store.data.isBabyMode }, set: { on in dismiss(); store.show(baby: on) }))
                Hairline()
                ActionRow(tr("Edit baby"), icon: "baby") { editingBaby = baby }
                Hairline()
                ActionRow(tr("Remove baby"), icon: "trash-2", tint: Theme.bad) { confirmRemoveBaby = true }
            } else {
                ActionRow(tr("Add a baby"), icon: "baby") { editingBaby = Baby(birthDate: Date()) }
            }
        }
    }

    @ViewBuilder private var personal: some View {
        RowGroup(tr("You")) {
            InputField(tr("Name"), text: field(\.name))
            PillPicker(options: FiberGroup.choices.map { ($0, $0.title) }, selection: field(\.fiberGroup))
            Hairline()
            Text(tr("Age")).font(.app(.footnote)).foregroundStyle(.muted)
            Ruler(title: tr("Age"), value: field(\.age), range: Profile.ages, numeral: 36)
            Hairline()
            ValueRow(tr("Fiber goal"), tr("\(Int(store.data.profile.fiberGoal)) g a day"))
            Hairline()
            StepRow(tr("Water goal"), text: tr("\(Format.number(store.data.profile.waterGoal / 1000)) L"), value: field(\.waterGoal), in: 750...5000, step: 250)
        }
        RowGroup(tr("Toilet timer"), note: tr("Colorectal surgeons suggest about 5 minutes, and no more than 10. \(alarmNote)")) {
            TimeLimitSteppers(nudge: field(\.nudgeMinutes), limit: field(\.limitMinutes))
            Hairline()
            SwitchRow(tr("Loud alarm at the limit"), isOn: Binding(
                get: { store.data.profile.limitAlarm == true && AlarmService.isAvailable },
                set: { on in Task { await setAlarm(on) } }))
                .disabled(!AlarmService.isAvailable)
        }
    }

    private var accountSection: some View {
        RowGroup(tr("Account"), note: accountNote) {
            if store.cloud.isSignedIn {
                ValueRow(store.cloud.usesPassword ? tr("Email") : tr("Google"), store.cloud.email ?? tr("Signed in"))
                if let accountResult { NoteRow(note: accountResult) }
                if store.cloud.usesPassword {
                    if !store.cloud.isEmailConfirmed {
                        Hairline()
                        ActionRow(tr("Confirm your email"), icon: "badge-check") { confirmEmail() }
                    }
                    Hairline()
                    ActionRow(tr("Change email"), icon: "mail") { changingEmail = true }
                    Hairline()
                    ActionRow(tr("Reset password"), icon: "key-round") { confirmReset = true }
                }
                Hairline()
                switch store.cloud.status {
                case .upToDate: ValueRow(tr("Sync"), tr("Up to date"))
                case .problem: ActionRow(tr("Try syncing again"), icon: "refresh-cw") { store.cloud.start() }
                default: ValueRow(tr("Sync"), tr("Syncing"))
                }
                Hairline()
                ActionRow(tr("Sign out"), icon: "log-out") { confirmSignOut = true }
                Hairline()
                ActionRow(tr("Delete my account"), icon: "trash-2", tint: Theme.bad) { deletingAccount = true }
            }
        }
    }

    private var accountNote: String {
        if case .problem(let text) = store.cloud.status { return text }
        let about = tr("Your logs, conditions and medicines are the same on your iPhone and iPad. They're stored in Motil's online database on Google Firebase, where the people who run Motil can technically see them. Apple Health data isn't included.")
        return store.cloud.usesPassword ? about : tr("Google looks after your email and password.") + " " + about
    }

    private var signOutChoices: [DialogAction] {
        var choices = [DialogAction(title: tr("Sign out and keep my logs here")) { store.cloud.signOut() }]
        // Only offered when everything has been sent, so nothing can be lost.
        if store.cloud.status == .upToDate {
            choices.append(DialogAction(title: tr("Sign out and remove my logs from this device"), destructive: true) {
                dismiss()
                store.cloud.signOut()
                store.eraseEverything()
            })
        }
        return choices
    }

    private var agreementNote: String {
        guard let consent = store.data.consent else { return "" }
        let day = consent.date.shown(date: .long, time: .omitted)
        return (consent.byGuardian ? tr("A parent or guardian agreed on \(day).") : tr("You agreed on \(day).")) + " " + tr("To take back your consent, delete your account.")
    }

    private func share(_ url: URL, _ title: String) -> some View {
        ShareLink(item: url) {
            HStack(spacing: 12) {
                Icon("share", size: 18)
                Text(title)
                Spacer(minLength: 0)
            }
            .frame(minHeight: 40)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func resetPassword() {
        let email = store.cloud.email ?? ""
        Task {
            let problem = await store.cloud.resetPassword(email: email)
            accountResult = problem.map { Note(text: $0) } ?? Note(text: tr("Link sent to \(email). Look in your spam folder too."), isGood: true)
        }
    }

    private func confirmEmail() {
        let email = store.cloud.email ?? ""
        Task {
            let problem = await store.cloud.confirmEmail()
            accountResult = problem.map { Note(text: $0) } ?? Note(text: tr("Link sent to \(email). Look in your spam folder too."), isGood: true)
        }
    }

    private var privacyNote: String {
        guard AppDelegate.canStartFirebase else { return tr("Everything stays on this device and in your own backups. Motil has no server.") }
        let usage = statistics ? tr(" Motil sends basic usage data, such as when the app is opened, your device model and your region, to Google Firebase.") : ""
        return (store.cloud.isSignedIn
                ? tr("Your logs are on this device and in your Motil account. Apple Health data stays on this device.")
                : tr("Your logs and Apple Health data stay on this device and in your own backups.")) + usage
    }

    private var healthSection: some View {
        let profile = store.data.profile
        let note = tr("\u{201C}All\u{201D} adds sleep, steps, exercise, energy, water, fiber, caffeine, heart rate variability, breathing rate, temperature, weight and gut symptoms. Motil only reads them, on this device. To choose one by one, open Health, tap your picture, then Apps, then Motil.")
        return RowGroup(tr("Apple Health"), note: HealthService.isAllowedBySigning ? (healthProblem ?? note) : HealthService.signingProblem) {
            if HealthService.isAllowedBySigning {
                SwitchRow(tr("Heart rate during visits"), isOn: Binding(get: { profile.healthOn }, set: { on in
                    if on { connect(everything: false) } else { store.disconnectHealth() }
                }))
                Hairline()
                SwitchRow(tr("All gut-related data"), isOn: Binding(get: { profile.healthAll == true }, set: { on in connect(everything: on) }))
            } else {
                ValueRow(tr("Apple Health"), tr("Not available"))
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
        if !AlarmService.isAvailable { return tr("The loud alarm needs iOS 26 or later.") }
        if alarmRefused { return tr("Alarms are turned off for Motil. Allow them in the Settings app, then try again.") }
        return tr("The alarm rings out loud even in silent mode or a Focus, so think about where you'll be.")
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
        if (try? Export.copy(store.data).write(to: Export.copyURL, options: [.atomic, .completeFileProtection])) != nil { copyURL = Export.copyURL }
        guard store.data.isBabyMode ? !(store.data.diaperLogs.isEmpty && store.data.feedLogs.isEmpty) : !store.data.stools.isEmpty else { return }
        let url = Export.fileURL
        if (try? Data((store.data.isBabyMode ? Export.babyCSV(store.data) : Export.csv(store.data)).utf8).write(to: url, options: [.atomic, .completeFileProtection])) != nil { exportURL = url }
    }
}

/// Keeps the nudge at or below the limit.
struct TimeLimitSteppers: View {
    @Binding var nudge: Int
    @Binding var limit: Int

    var body: some View {
        StepRow(tr("First nudge"), text: tr("\(nudge) min"), value: $nudge, in: 2...15, step: 1)
            .onChange(of: nudge) { _, new in if new > limit { limit = new } }
        Hairline()
        StepRow(tr("Firm alert"), text: tr("\(limit) min"), value: $limit, in: 3...30, step: 1)
            .onChange(of: limit) { _, new in if new < nudge { nudge = new } }
    }
}
