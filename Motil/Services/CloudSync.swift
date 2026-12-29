import FirebaseAuth
import FirebaseCore
import FirebaseFirestore
import Foundation
import Observation

/// Keeps a signed-in person's logs the same on all their devices, through Firestore.
/// `Sync` decides what to send and how to merge. This class only carries it back and forth.
@MainActor
@Observable
final class CloudSync {
    enum Status: Equatable {
        case signedOut
        /// Signed in, but the link in the email wasn't opened yet. Nothing goes online until then.
        case unconfirmed
        case syncing, upToDate, problem(String)
    }

    private(set) var status = Status.signedOut
    private(set) var email: String?
    var isSignedIn: Bool { status != .signedOut }
    /// False until the saved sign-in has been looked up, so the sign-in page doesn't flash by.
    private(set) var hasChecked = false
    /// True while a new sign-in waits for the server's copy.
    private(set) var isLoading = false
    /// True when this device holds logs of a different account than the one that just signed in.
    private(set) var foundOtherLogs = false
    /// Signed in with an email and password, not only with Google.
    private(set) var usesPassword = false
    /// When this device last asked for a confirmation link.
    private(set) var linkSent: Date?
    /// Why the sign-in page is back, if it wasn't the person's own choice.
    private(set) var signedOutNote: String?

    /// Change this whenever the logs move to another online database.
    private static let home = "dammam"

    /// The app is for signed-in people only. A copy built without Firebase has no accounts, so it opens without one.
    var needsLogin: Bool {
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "sample") { return UserDefaults.standard.string(forKey: "screen") == "login" }
        #endif
        return Self.isAvailable && !isSignedIn
    }

    var needsConfirmation: Bool { status == .unconfirmed }

    /// Set by the store: the current data, and a way to save merged data. Saving returns false if it failed.
    @ObservationIgnored var read: () -> AppData? = { nil }
    @ObservationIgnored var write: (AppData) -> Bool = { _ in false }

    @ObservationIgnored private var state: SyncState?
    @ObservationIgnored private var listener: ListenerRegistration?
    /// Nothing is sent until the server's copy has arrived once, so an old device can't overwrite newer data.
    @ObservationIgnored private var isReady = false
    @ObservationIgnored private var sending: Task<Void, Never>?
    @ObservationIgnored private var waiting: Task<Void, Never>?
    @ObservationIgnored private var isFreshInstall = false
    @ObservationIgnored private let login = GoogleLogin()
    @ObservationIgnored private var watcher: AuthStateDidChangeListenerHandle?
    @ObservationIgnored private var isSigningOut = false
    /// Google's window closing makes the app active again, which would start syncing in the middle of a deletion.
    @ObservationIgnored private var isDeleting = false
    @ObservationIgnored private lazy var database: Firestore = {
        let database = Firestore.firestore()
        let settings = database.settings
        // Motil keeps its own protected file, so Firestore doesn't need a second copy on disk.
        settings.cacheSettings = MemoryCacheSettings()
        database.settings = settings
        return database
    }()

    static var isAvailable: Bool {
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "sample") { return true } // So screenshots show the sign-in button.
        #endif
        return AppDelegate.canStartFirebase && FirebaseApp.app()?.options.clientID != nil
    }

    // MARK: Signing in and out

    /// Returns what went wrong, or nil. Closing Google's window isn't an error.
    func signIn() async -> String? {
        guard AppDelegate.canStartFirebase, let clientID = FirebaseApp.app()?.options.clientID else { return tr("Signing in isn't available in this copy of Motil.") }
        do {
            guard let tokens = try await login.signIn(clientID: clientID) else { return nil }
            try await Auth.auth().signIn(with: GoogleAuthProvider.credential(withIDToken: tokens.id_token, accessToken: tokens.access_token))
            signedIn()
            return nil
        } catch {
            return Self.explainLogin(error)
        }
    }

    func signIn(email: String, password: String) async -> String? {
        await enter(email, password) { try await Auth.auth().signIn(withEmail: $0, password: $1) }
    }

    func createAccount(email: String, password: String) async -> String? {
        switch Passwords.weakness(password, email: email.trimmingCharacters(in: .whitespacesAndNewlines)) {
        case .short: return tr("Choose a password of at least \(Passwords.shortest) characters.")
        case .common: return tr("This password is too easy to guess. Try three or four words that don't belong together.")
        case .likeEmail: return tr("Don't use your email in your password. It's one of the first things people try.")
        case nil: break
        }
        return await enter(email, password) {
            let result = try await Auth.auth().createUser(withEmail: $0, password: $1)
            // If this fails, the next page offers to send it again.
            if (try? await result.user.sendEmailVerification()) != nil { self.linkSent = Date() }
        }
    }

    private func enter(_ email: String, _ password: String, _ step: (String, String) async throws -> Void) async -> String? {
        guard AppDelegate.canStartFirebase else { return tr("Signing in isn't available in this copy of Motil.") }
        let email = email.trimmingCharacters(in: .whitespacesAndNewlines)
        if email.isEmpty || password.isEmpty { return tr("Fill in your email and password.") }
        do {
            Auth.auth().languageCode = Language.current.rawValue
            try await step(email, password)
            signedIn()
            return nil
        } catch {
            return Self.explainLogin(error)
        }
    }

    private func signedIn() {
        isFreshInstall = false
        signedOutNote = nil
        // Saves the file, so the next launch knows this isn't a new install.
        if let data = read() { _ = write(data) }
        start()
    }

    /// Sends a link to choose a new password. Firebase doesn't say whether the address has an account.
    func resetPassword(email: String) async -> String? {
        guard AppDelegate.canStartFirebase else { return tr("Signing in isn't available in this copy of Motil.") }
        let email = email.trimmingCharacters(in: .whitespacesAndNewlines)
        if email.isEmpty { return tr("Type your email first, then tap again.") }
        do {
            Auth.auth().languageCode = Language.current.rawValue
            try await Auth.auth().sendPasswordReset(withEmail: email)
            return nil
        } catch {
            return Self.explainLogin(error)
        }
    }

    /// Sends a link to the new address. The change happens when it's opened.
    func changeEmail(to new: String, password: String) async -> String? {
        guard AppDelegate.canStartFirebase, let user = Auth.auth().currentUser, let old = user.email else { return tr("Sign in again first.") }
        if new.lowercased() == old.lowercased() { return tr("That's already your email.") }
        do {
            Auth.auth().languageCode = Language.current.rawValue
            _ = try await user.reauthenticate(with: EmailAuthProvider.credential(withEmail: old, password: password))
            try await user.sendEmailVerification(beforeUpdatingEmail: new)
            return nil
        } catch {
            return Self.explainLogin(error)
        }
    }

    /// Sends the link that proves the address belongs to the person who typed it.
    func sendConfirmation() async -> String? {
        guard AppDelegate.canStartFirebase, let user = Auth.auth().currentUser else { return tr("Sign in again first.") }
        do {
            Auth.auth().languageCode = Language.current.rawValue
            try await user.sendEmailVerification()
            linkSent = Date()
            return nil
        } catch {
            return Self.explainLogin(error)
        }
    }

    func signOut() {
        isSigningOut = true
        stop()
        forget()
        if AppDelegate.canStartFirebase { try? Auth.auth().signOut() }
        isSigningOut = false
        foundOtherLogs = false
        signedOutNote = nil
        linkSent = nil
        email = nil
        status = .signedOut
    }

    /// Deletes everything stored online for this account, then the account. Returns what went wrong, or nil.
    func deleteAccount(password: String) async -> String? {
        guard AppDelegate.canStartFirebase, let user = Auth.auth().currentUser else { return tr("Sign in again first.") }
        isDeleting = true
        defer { isDeleting = false }
        do {
            // Firebase only deletes an account right after a fresh sign-in.
            if usesPassword {
                _ = try await user.reauthenticate(with: EmailAuthProvider.credential(withEmail: user.email ?? "", password: password))
            } else {
                guard let clientID = FirebaseApp.app()?.options.clientID, let tokens = try await login.signIn(clientID: clientID) else { return tr("Nothing was deleted, because Google didn't confirm that it's you.") }
                _ = try await user.reauthenticate(with: GoogleAuthProvider.credential(withIDToken: tokens.id_token, accessToken: tokens.access_token))
            }
        } catch {
            return Self.explainLogin(error)
        }
        stop()
        isSigningOut = true
        defer { isSigningOut = false }
        do {
            while true {
                let page = try await collection(user.uid).limit(to: 300).getDocuments(source: .server)
                if page.documents.isEmpty { break }
                let batch = database.batch()
                for document in page.documents { batch.deleteDocument(document.reference) }
                try await batch.commit()
            }
            try await user.delete()
        } catch {
            // Part of it may be gone. Starting over sends what's on this device again, so nothing is lost.
            forget()
            isDeleting = false
            start()
            return tr("Your account couldn't be deleted. Your logs are still here. Check your connection and try again. \(error.localizedDescription)")
        }
        forget()
        Self.owner = nil
        signedOutNote = nil
        linkSent = nil
        email = nil
        status = .signedOut
        return nil
    }

    private static func explainLogin(_ error: Error) -> String {
        let error = error as NSError
        guard error.domain == "FIRAuthErrorDomain" else { return tr("Couldn't sign in. \(error.localizedDescription)") }
        switch error.code {
        case 17004, 17009, 17011: return tr("The email or password isn't right. Check both, reset your password, or use Google if you signed up that way.")
        case 17005: return tr("This account has been turned off.")
        case 17006: return tr("Signing in with an email isn't switched on in Firebase yet.")
        case 17007, 17012: return tr("There's already an account with this email. Sign in instead, or use Google if you signed up that way.")
        case 17008, 17034: return tr("That doesn't look like an email address.")
        case 17010: return tr("Too many tries. Wait a few minutes, then try again.")
        case 17014, 17021: return tr("Sign in again first.")
        case 17020: return tr("There's no internet connection. Signing in needs one, but only the first time.")
        case 17024: return tr("That's a different Google account. Choose the one you use for Motil.")
        case 17026, 17211: return tr("This password is too easy to guess. Choose a longer one.")
        case 17995: return tr("iOS wouldn't store the sign-in. This can happen when the app was signed without keychain access. Sign the app again and retry.")
        default: return tr("Couldn't sign in. \(error.localizedDescription)")
        }
    }

    // MARK: Whose logs are on this device

    /// The account the logs on this device belong to. It stays after signing out, so two people's logs never mix.
    private static var owner: String? {
        get { UserDefaults.standard.string(forKey: "logsOwner") }
        set { UserDefaults.standard.set(newValue, forKey: "logsOwner") }
    }

    /// Call after the other account's logs were removed from this device.
    func startWithoutOtherLogs() {
        foundOtherLogs = false
        Self.owner = nil
        start()
    }

    private func adopt(_ user: User) {
        email = user.email
        usesPassword = user.providerData.contains { $0.providerID == "password" }
    }

    /// Notices when the email was changed, or when a new password signed this device out.
    private func watch() {
        guard watcher == nil else { return }
        watcher = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            // Firebase calls this on the main queue.
            MainActor.assumeIsolated {
                guard let self, user == nil, self.isSignedIn, !self.isSigningOut else { return }
                self.stop()
                self.email = nil
                self.linkSent = nil
                self.signedOutNote = tr("Your email or password was changed, so please sign in again. Your logs are still here.")
                self.status = .signedOut
            }
        }
    }

    /// Asks the server for the latest email, whether it was confirmed, and whether the sign-in still counts.
    func refreshAccount() async {
        guard AppDelegate.canStartFirebase, isSignedIn, let user = Auth.auth().currentUser else { return }
        try? await user.reload()
        guard let user = Auth.auth().currentUser else { return }
        adopt(user)
        guard needsConfirmation, user.isEmailVerified else { return }
        // The database rules look at the token, and the old one still says the address isn't confirmed.
        guard (try? await user.getIDToken(forcingRefresh: true)) != nil, needsConfirmation else { return }
        linkSent = nil
        start()
    }

    #if DEBUG
    /// So screenshots show what signed-in people see.
    func pretendToBeSignedIn() {
        email = "sam@example.com"
        usesPassword = true
        linkSent = Date()
        status = .upToDate
    }
    #endif

    /// The data file was missing or unreadable. Starts over from the server's copy instead of treating everything as deleted.
    func dataWasLost(newInstall: Bool) {
        isFreshInstall = newInstall
        forget()
    }

    // MARK: Syncing

    /// Safe to call often. Picks up where it left off, and tries again after a problem.
    func start() {
        defer { hasChecked = true }
        guard AppDelegate.canStartFirebase, listener == nil, !isDeleting else { return }
        guard let user = Auth.auth().currentUser else { return }
        if isFreshInstall {
            // iOS keeps the sign-in after an app is deleted. A new install should ask again.
            try? Auth.auth().signOut()
            return
        }
        if let owner = Self.owner, owner != user.uid, let data = read(), data.profile.onboarded || data.baby != nil {
            foundOtherLogs = true
            return
        }
        watch()
        adopt(user)
        guard user.isEmailVerified else {
            status = .unconfirmed
            return
        }
        Self.owner = user.uid
        let state = SyncState.resume(Self.load(), user: user.uid, home: Self.home)
        self.state = state
        status = .syncing
        if state.newest == nil { waitForFirstCopy() }
        var query: Query = collection(user.uid)
        if let newest = state.newest {
            // Looks back a little, because server times aren't perfectly in order.
            query = query.whereField("updated", isGreaterThan: Timestamp(date: newest.addingTimeInterval(-600)))
        }
        listener = query.addSnapshotListener(includeMetadataChanges: true) { [weak self] snapshot, error in
            // Firestore calls this on the main queue.
            MainActor.assumeIsolated { self?.received(snapshot, error) }
        }
    }

    /// Without a connection the first copy never comes, so this gives up after a while.
    private func waitForFirstCopy() {
        isLoading = true
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(12))
            self?.isLoading = false
        }
    }

    /// Call after every change. Waits a moment, so a burst of taps goes out together.
    func dataChanged() {
        guard listener != nil, isReady else { return }
        waiting?.cancel()
        waiting = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1))
            if !Task.isCancelled { self?.send() }
        }
    }

    private func received(_ snapshot: QuerySnapshot?, _ error: Error?) {
        guard listener != nil else { return }
        guard let snapshot else {
            stop()
            status = .problem(Self.explain(error))
            return
        }
        var documents: [QueryDocumentSnapshot]
        if isReady {
            documents = snapshot.documentChanges(includeMetadataChanges: true).filter { $0.type != .removed }.map(\.document)
        } else {
            if snapshot.metadata.isFromCache { return } // Not from the server yet, so it may be incomplete.
            documents = snapshot.documents
        }
        documents.removeAll { $0.metadata.hasPendingWrites }
        guard merge(documents) else {
            stop()
            status = .problem(tr("This device couldn't save what came in. Check that it has free space."))
            return
        }
        isReady = true
        isLoading = false
        send()
    }

    private func merge(_ documents: [QueryDocumentSnapshot]) -> Bool {
        guard var new = state, let old = read() else { return false }
        var data = old
        let records = documents.map { SyncRecord(key: $0.documentID, json: $0.data()["json"] as? String) }
        Sync.apply(records, to: &data, known: &new.known)
        // The data file is always saved first. If the app stops in between, merging again does no harm.
        if data != old && !write(data) { return false }
        let times = documents.compactMap { ($0.data()["updated"] as? Timestamp)?.dateValue() }
        new.newest = (times + [new.newest].compactMap { $0 }).max()
        if new != state { state = new; save() }
        return true
    }

    private func send() {
        guard isReady, sending == nil, let state, let data = read() else { return }
        let changes = Sync.changes(data, known: state.known)
        guard !changes.isEmpty else { status = .upToDate; return }
        status = .syncing
        let batch = Array(changes.prefix(400)) // Firestore takes at most 500 at once.
        sending = Task { [weak self] in
            var problem: Error?
            do { try await self?.commit(batch, user: state.user) } catch { problem = error }
            guard let self, !Task.isCancelled, self.state?.user == state.user else { return }
            self.sending = nil
            if let problem {
                self.stop()
                self.status = .problem(Self.explain(problem))
                return
            }
            // If another device's version came in meanwhile, leave it, so this edit is sent again on top of it.
            for change in batch where self.state?.known[change.key] == state.known[change.key] { self.state?.known[change.key] = change.json }
            self.save()
            self.send()
        }
    }

    private func commit(_ changes: [SyncRecord], user: String) async throws {
        let batch = database.batch()
        for change in changes {
            var fields: [String: Any] = ["updated": FieldValue.serverTimestamp()]
            if let json = change.json { fields["json"] = json } else { fields["deleted"] = true }
            batch.setData(fields, forDocument: collection(user).document(change.key))
        }
        try await batch.commit()
    }

    private func collection(_ user: String) -> CollectionReference {
        database.collection("users").document(user).collection("records")
    }

    private func stop() {
        listener?.remove()
        listener = nil
        sending?.cancel()
        sending = nil
        waiting?.cancel()
        waiting = nil
        isReady = false
        isLoading = false
    }

    private static func explain(_ error: Error?) -> String {
        guard let error = error as NSError? else { return tr("Couldn't reach your synced logs.") }
        if error.domain == "FIRFirestoreErrorDomain" && error.code == 7 {
            return tr("The online database refused access. Its rules need to be published in Firebase.")
        }
        return tr("Couldn't sync. \(error.localizedDescription)")
    }

    // MARK: The note of what was last synced

    private static let url = Storage.standard.url.deletingLastPathComponent().appendingPathComponent("sync.json")

    private static func load() -> SyncState? {
        (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode(SyncState.self, from: $0) }
    }

    private func save() {
        guard let state, let raw = try? JSONEncoder().encode(state) else { return }
        try? raw.write(to: Self.url, options: [.atomic, .completeFileProtection])
    }

    private func forget() {
        state = nil
        try? FileManager.default.removeItem(at: Self.url)
    }
}
