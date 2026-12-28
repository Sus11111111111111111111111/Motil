import SwiftUI

/// Shown until someone signs in. Everything else in the app comes after this.
struct LoginView: View {
    private enum Mode: Hashable { case signIn, create }
    private enum Field: Hashable { case email, password }

    @Environment(AppStore.self) private var store
    @State private var mode = Mode.signIn
    @State private var email = ""
    @State private var password = ""
    @State private var note: Note?
    @State private var isWorking = false
    @FocusState private var focus: Field?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                GutPicture(figure: .adult, showsLabel: false).frame(maxHeight: 230).frame(maxWidth: .infinity).padding(.top, -10)
                VStack(alignment: .leading, spacing: 8) {
                    Text(mode == .signIn ? tr("Welcome to Motil") : tr("Create your account")).font(.app(.largeTitle, .regular)).accessibilityAddTraits(.isHeader)
                    Text(tr("Your account keeps your logs safe and the same on your iPhone and iPad.")).foregroundStyle(.muted)
                }
                LanguagePicker()
                PillPicker(options: [(Mode.signIn, tr("Sign in")), (Mode.create, tr("New account"))], selection: $mode)
                VStack(spacing: 12) {
                    EmailField(text: $email)
                        .focused($focus, equals: .email)
                        .submitLabel(.next)
                        .onSubmit { focus = .password }
                    PasswordField(prompt: mode == .create ? tr("New password") : tr("Password"), text: $password, isNew: mode == .create)
                        .focused($focus, equals: .password)
                        .submitLabel(.go)
                        .onSubmit { submit() }
                    if mode == .create {
                        Text(tr("At least \(CloudSync.shortestPassword) characters.")).font(.app(.footnote)).foregroundStyle(.muted)
                            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 6)
                    }
                }
                if let note { NoteRow(note: note) }
                VStack(spacing: 10) {
                    Button(isWorking ? tr("One moment") : mode == .signIn ? tr("Sign in") : tr("Create account")) { submit() }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(isWorking)
                    if mode == .signIn {
                        Button(tr("Forgot your password?")) { reset() }.buttonStyle(QuietButtonStyle()).disabled(isWorking)
                    }
                    HStack(spacing: 12) {
                        Hairline()
                        Text(tr("or")).font(.app(.footnote)).foregroundStyle(.muted)
                        Hairline()
                    }
                    Button(tr("Continue with Google")) { run { await store.cloud.signIn() } }.buttonStyle(QuietButtonStyle()).disabled(isWorking)
                }
                .frame(maxWidth: .infinity)
                Text(tr("Your logs are stored in Motil's online database on Google Firebase, where the people who run Motil can technically see them. Apple Health data isn't included. Under 18? Use a parent's or guardian's email."))
                    .font(.app(.footnote)).foregroundStyle(.muted)
                LegalLinks()
            }
            .padding(24)
            .readableWidth(520)
        }
        .debugAnchor()
        .scrollDismissesKeyboard(.interactively)
        .foregroundStyle(Theme.ink)
        .background { Backdrop() }
        .onAppear { if let text = store.cloud.signedOutNote { note = Note(text: text) } }
        .onChange(of: mode) { _, _ in note = nil }
        .dialog(tr("Logs from another account"), isPresented: otherLogsShown,
                message: tr("This device still has logs that belong to a different account. Remove them from this device to continue. What was synced stays in that account."), actions: [
            DialogAction(title: tr("Remove them and continue"), destructive: true) { store.replaceLogs() },
        ])
    }

    /// Closing it without removing the logs goes back to signing in. The button's own action runs first.
    private var otherLogsShown: Binding<Bool> {
        Binding(get: { store.cloud.foundOtherLogs }, set: { shown in
            if !shown { Task { @MainActor in if store.cloud.foundOtherLogs { store.cloud.signOut() } } }
        })
    }

    private func submit() {
        focus = nil
        let mode = mode, email = email, password = password
        run { mode == .signIn ? await store.cloud.signIn(email: email, password: password) : await store.cloud.createAccount(email: email, password: password) }
    }

    private func reset() {
        focus = nil
        run {
            if let problem = await store.cloud.resetPassword(email: email) { return problem }
            note = Note(text: tr("If there's an account for \(email.trimmingCharacters(in: .whitespacesAndNewlines)), a link to choose a new password is on its way. Look in your spam folder too."), isGood: true)
            return nil
        }
    }

    /// Runs one step at a time and shows what went wrong.
    private func run(_ step: @escaping () async -> String?) {
        guard !isWorking else { return }
        note = nil
        isWorking = true
        Task {
            if let problem = await step() { note = Note(text: problem) }
            isWorking = false
        }
    }
}

struct Note: Equatable {
    var text: String
    var isGood = false
}

struct NoteRow: View {
    var note: Note

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Icon(note.isGood ? "circle-check" : "circle-alert", size: 16).foregroundStyle(note.isGood ? Theme.good : Theme.bad)
            Text(note.text).font(.app(.subheadline))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

struct EmailField: View {
    var prompt = tr("Email")
    @Binding var text: String

    var body: some View {
        InputField(prompt, text: $text, icon: "mail")
            .textContentType(.username)
            .keyboardType(.emailAddress)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .environment(\.layoutDirection, .leftToRight) // Addresses always run left to right.
    }
}

/// Hides the password, with an eye to show it.
struct PasswordField: View {
    var prompt: String
    @Binding var text: String
    var isNew = false
    @State private var isShown = false

    var body: some View {
        HStack(spacing: 10) {
            Icon("lock", size: 17).foregroundStyle(.muted)
            Group {
                if isShown {
                    TextField("", text: $text, prompt: Text(prompt).foregroundStyle(Theme.faint))
                } else {
                    SecureField("", text: $text, prompt: Text(prompt).foregroundStyle(Theme.faint))
                }
            }
            .textFieldStyle(.plain)
            .tint(Theme.coral)
            .textContentType(isNew ? .newPassword : .password)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .accessibilityLabel(prompt)
            Button { isShown.toggle() } label: { Icon(isShown ? "eye-off" : "eye", size: 17).foregroundStyle(.muted).frame(width: 36, height: 36) }
                .buttonStyle(.plain)
                .accessibilityLabel(isShown ? tr("Hide password") : tr("Show password"))
        }
        .environment(\.layoutDirection, .leftToRight)
        .fieldBox()
    }
}

/// Changes the address people sign in with. Firebase only switches once the link in the new inbox was opened.
struct ChangeEmailView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var email = ""
    @State private var password = ""
    @State private var note: Note?
    @State private var isWorking = false

    var body: some View {
        NavigationStack {
            Page {
                RowGroup(tr("New email"), note: tr("We'll send a link to the new address. Your email changes when you open it. Then sign in again with the new address. Your logs stay the same.")) {
                    ValueRow(tr("Now"), store.cloud.email ?? "")
                    EmailField(prompt: tr("New email"), text: $email)
                    PasswordField(prompt: tr("Your password"), text: $password)
                }
                if let note { NoteRow(note: note).padding(.horizontal, 6) }
                Button(isWorking ? tr("One moment") : tr("Send the link")) { send() }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(isWorking || email.isEmpty || password.isEmpty)
                    .opacity(email.isEmpty || password.isEmpty ? 0.35 : 1)
            }
            .screen(tr("Change email"), trailing: BarAction(title: tr("Done")) { dismiss() }, hasBack: false)
        }
    }

    private func send() {
        let email = email.trimmingCharacters(in: .whitespacesAndNewlines)
        isWorking = true
        note = nil
        Task {
            if let problem = await store.cloud.changeEmail(to: email, password: password) {
                note = Note(text: problem)
            } else {
                note = Note(text: tr("Link sent to \(email). Open it to finish."), isGood: true)
                password = ""
            }
            isWorking = false
        }
    }
}
