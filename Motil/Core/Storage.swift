import Foundation

/// Reads and writes the app's single data file.
struct Storage {
    var url: URL

    static var standard: Storage {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return Storage(url: base.appendingPathComponent("Motil", isDirectory: true).appendingPathComponent("data.json"))
    }

    enum LoadResult {
        case empty
        case loaded(AppData)
        /// The file couldn't be read. It was moved aside, not deleted.
        case recovered(backup: URL)
        /// The file exists but iOS won't release it yet, for example before first unlock.
        case unavailable
    }

    func load() -> LoadResult {
        guard FileManager.default.fileExists(atPath: url.path) else { return .empty }
        guard let raw = try? Data(contentsOf: url) else { return .unavailable }
        if let data = try? Self.decoder.decode(AppData.self, from: raw) { return .loaded(data) }
        let backup = url.deletingLastPathComponent().appendingPathComponent("data-unreadable-\(Int(Date().timeIntervalSince1970)).json")
        guard (try? FileManager.default.moveItem(at: url, to: backup)) != nil else { return .unavailable }
        return .recovered(backup: backup)
    }

    func save(_ data: AppData) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let raw = try Self.encoder.encode(data)
        #if os(iOS)
        // Unreadable while the device is locked.
        try raw.write(to: url, options: [.atomic, .completeFileProtection])
        #else
        try raw.write(to: url, options: .atomic)
        #endif
    }

    /// Files that couldn't be read were kept. Once someone erases their data, those have to go too.
    func removeBackups() {
        let folder = url.deletingLastPathComponent()
        for name in (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [] where name.hasPrefix("data-unreadable-") {
            try? FileManager.default.removeItem(at: folder.appendingPathComponent(name))
        }
    }

    private static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .millisecondsSince1970
        return e
    }()
    private static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .millisecondsSince1970
        return d
    }()
}
