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
    enum Status: Equatable { case signedOut, syncing, upToDate, problem(String) }

    private(set) var status = Status.signedOut
    private(set) var email: String?
    var isSignedIn: Bool { status != .signedOut }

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
            isFreshInstall = false
            // Saves the file, so the next launch knows this isn't a new install.
            if let data = read() { _ = write(data) }
            start()
            return nil
        } catch {
            return tr("Couldn't sign in. \(error.localizedDescription)")
        }
    }

    func signOut() {
        stop()
        forget()
        try? Auth.auth().signOut()
        email = nil
        status = .signedOut
    }

    /// The data file was missing or unreadable. Starts over from the server's copy instead of treating everything as deleted.
    func dataWasLost(newInstall: Bool) {
        isFreshInstall = newInstall
        forget()
    }

    // MARK: Syncing

    /// Safe to call often. Picks up where it left off, and tries again after a problem.
    func start() {
        guard AppDelegate.canStartFirebase, listener == nil else { return }
        guard let user = Auth.auth().currentUser else { return }
        if isFreshInstall {
            // iOS keeps the sign-in after an app is deleted. A new install should ask again.
            try? Auth.auth().signOut()
            return
        }
        let saved = Self.load()
        let state = saved?.user == user.uid ? saved! : SyncState(user: user.uid)
        self.state = state
        email = user.email
        status = .syncing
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
        try? raw.write(to: Self.url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    private func forget() {
        state = nil
        try? FileManager.default.removeItem(at: Self.url)
    }
}
