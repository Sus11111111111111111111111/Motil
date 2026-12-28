import Foundation

/// One saved thing, such as a log, a medicine or the profile, as it travels between a person's devices.
struct SyncRecord: Equatable, Sendable {
    var key: String
    /// Nil means it was deleted.
    var json: String?
}

/// What this device and the server last agreed on. Anything that differs from it was changed here and still has to be sent.
struct SyncState: Codable, Equatable, Sendable {
    var user: String
    var known: [String: String] = [:]
    var newest: Date?
    /// Which online database this was agreed with. After a move to another one, everything is sent again.
    var home: String?

    /// The saved state if it still counts, or a fresh start for a different person or database.
    static func resume(_ saved: SyncState?, user: String, home: String) -> SyncState {
        if let saved, saved.user == user, saved.home == home { return saved }
        return SyncState(user: user, home: home)
    }
}

/// Splits the app's data into records, finds what changed, and merges what arrives from other devices.
enum Sync {
    static let profileKey = "profile"

    // MARK: Taking the data apart

    static func records(_ data: AppData) -> [String: String] {
        var out: [String: String] = [:]
        for kind in kinds { kind.collect(data, &out) }
        // A device that hasn't been set up has nothing to say about the profile.
        if data.profile.onboarded { out[profileKey] = encode(shared(data.profile)) }
        return out
    }

    static func changes(_ data: AppData, known: [String: String]) -> [SyncRecord] {
        let now = records(data)
        let edited = now.filter { known[$0.key] != $0.value }.map { SyncRecord(key: $0.key, json: $0.value) }
        let deleted = known.keys.filter { now[$0] == nil }.map { SyncRecord(key: $0, json: nil) }
        return (edited + deleted).sorted { $0.key < $1.key }
    }

    // MARK: Putting it back together

    /// Merges records from the server. An edit made here that hasn't been sent yet wins over the server's copy.
    static func apply(_ incoming: [SyncRecord], to data: inout AppData, known: inout [String: String]) {
        let mine = records(data)
        let isFirst = known.isEmpty
        var accepted: [String: String?] = [:]
        for record in incoming {
            let theirs = record.json.flatMap { canonical(record.key, $0) }
            // Written by a newer version of Motil in a way this one can't read. Leave it alone.
            if record.json != nil && theirs == nil { continue }
            let base = known[record.key]
            if theirs == nil && base == nil {
                // Deleted elsewhere before this device joined. A profile that was erased and set up again here stays.
                if isFirst && mine[record.key] != nil && record.key != profileKey { accepted[record.key] = .some(nil) }
                continue
            }
            if base == theirs { continue }
            known[record.key] = theirs
            if base != nil && mine[record.key] != base { continue }
            accepted[record.key] = .some(theirs)
        }
        for kind in kinds { kind.merge(accepted, &data) }
        if let change = accepted[profileKey] { mergeProfile(change, into: &data) }
        if isFirst { dropTwins(in: &data, known: known) }
        data.stools.sort { $0.date < $1.date }
        data.foods.sort { $0.date < $1.date }
        data.water.sort { $0.date < $1.date }
        data.doses.sort { $0.date < $1.date }
        data.checkIns.sort { $0.date < $1.date }
        data.diapers?.sort { $0.date < $1.date }
        data.feeds?.sort { $0.date < $1.date }
    }

    /// Settings that depend on permissions given on one device stay on that device.
    private static func shared(_ profile: Profile) -> Profile {
        var p = profile
        p.healthOn = false
        p.healthAll = nil
        p.limitAlarm = nil
        return p
    }

    private static func mergeProfile(_ json: String?, into data: inout AppData) {
        var new = json.flatMap { decode(Profile.self, $0) } ?? Profile()
        new.healthOn = data.profile.healthOn
        new.healthAll = data.profile.healthAll
        new.limitAlarm = data.profile.limitAlarm
        data.profile = new
    }

    /// Two devices set up separately both list the same medicine. Keeps the server's copy.
    private static func dropTwins(in data: inout AppData, known: [String: String]) {
        let medications = data.medications
        func isShared(_ kind: String, _ id: UUID) -> Bool { known[key(kind, id.uuidString)] != nil }
        for mine in medications where !isShared("medication", mine.id) && mine.isActive {
            guard let twin = medications.first(where: {
                $0.medicationID == mine.medicationID && $0.name == mine.name && $0.isActive && isShared("medication", $0.id)
            }) else { continue }
            data.medications.removeAll { $0.id == mine.id }
            for i in data.doses.indices where data.doses[i].medicationID == mine.id { data.doses[i].medicationID = twin.id }
        }
    }

    // MARK: Kinds

    private struct Kind {
        var name: String
        var collect: (AppData, inout [String: String]) -> Void
        var merge: ([String: String?], inout AppData) -> Void
        /// Decodes and encodes again, so the same content always gives the same text.
        var tidy: (String) -> String?
    }

    private static let kinds: [Kind] = [
        // Heart rate comes from Apple Health, which never leaves the device.
        list("stool", \.stools, id: { $0.id.uuidString }, clean: { var log = $0; log.heart = nil; return log },
             keep: { old, new in var log = new; log.heart = old.heart; return log }),
        list("food", \.foods, id: { $0.id.uuidString }),
        list("water", \.water, id: { $0.id.uuidString }),
        list("customFood", \.customFoods, id: { $0.id }),
        list("condition", \.conditions, id: { $0.id.uuidString }),
        list("medication", \.medications, id: { $0.id.uuidString }),
        list("dose", \.doses, id: { $0.id.uuidString }),
        list("checkIn", \.checkIns, id: { $0.id.uuidString }),
        list("tick", \.planTicks, id: { $0.day + "." + $0.taskID }),
        list("dismissed", \.dismissedAlerts, id: { $0 }),
        list("baby", \.babyList, id: { _ in "one" }),
        list("diaper", \.diaperLogs, id: { $0.id.uuidString }),
        list("feed", \.feedLogs, id: { $0.id.uuidString }),
        // The first acceptance of a version is the one that counts, whichever device it was on.
        list("consent", \.consentList, id: { String($0.version) }, keep: { $0.date < $1.date ? $0 : $1 }),
        list("babyCondition", \.babyCare, id: { $0.id.uuidString }),
    ]

    private static func list<T: Codable>(_ name: String, _ path: WritableKeyPath<AppData, [T]>, id: @escaping (T) -> String,
                                         clean: @escaping (T) -> T = { $0 }, keep: @escaping (_ old: T, _ new: T) -> T = { $1 }) -> Kind {
        Kind(name: name, collect: { data, out in
            for item in data[keyPath: path] { out[key(name, id(item))] = encode(clean(item)) }
        }, merge: { changes, data in
            let changes = changes.filter { $0.key.hasPrefix(name + ".") }
            guard !changes.isEmpty else { return }
            var seen: Set<String> = []
            var items: [T] = []
            for item in data[keyPath: path] {
                let itemKey = key(name, id(item))
                guard let change = changes[itemKey] else { items.append(item); continue }
                seen.insert(itemKey)
                if let json = change, let new = decode(T.self, json) { items.append(keep(item, new)) }
            }
            for (itemKey, change) in changes.sorted(by: { $0.key < $1.key }) where !seen.contains(itemKey) {
                if let json = change, let new = decode(T.self, json) { items.append(new) }
            }
            data[keyPath: path] = items
        }, tidy: { json in decode(T.self, json).flatMap { encode(clean($0)) } })
    }

    private static func canonical(_ key: String, _ json: String) -> String? {
        if key == profileKey { return decode(Profile.self, json).flatMap { encode(shared($0)) } }
        return kinds.first { key.hasPrefix($0.name + ".") }?.tidy(json)
    }

    // MARK: Text

    /// Safe to use as a document name: plain letters, digits and a few signs.
    static func key(_ kind: String, _ id: String) -> String {
        kind + "." + (id.addingPercentEncoding(withAllowedCharacters: safe) ?? id)
    }
    private static let safe = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_.")

    private static func encode<T: Encodable>(_ value: T) -> String? {
        (try? encoder.encode(value)).map { String(decoding: $0, as: UTF8.self) }
    }

    private static func decode<T: Decodable>(_ type: T.Type, _ json: String) -> T? {
        try? decoder.decode(type, from: Data(json.utf8))
    }

    /// Sorted keys and whole milliseconds, so saving and loading never looks like an edit.
    private static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        e.dateEncodingStrategy = .custom { date, encoder in
            var box = encoder.singleValueContainer()
            try box.encode(Int64((date.timeIntervalSince1970 * 1000).rounded()))
        }
        return e
    }()
    private static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .millisecondsSince1970
        return d
    }()
}
