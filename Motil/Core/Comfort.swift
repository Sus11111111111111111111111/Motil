import Foundation

/// How the last days felt, straight from the logs. It compares, and never says why.
enum Comfort {
    enum Trend: String { case easier = "Easier than the week before", same = "Much like the week before", harder = "Harder than the week before", unknown = "Not enough logs yet"
        var title: String { tr(key: rawValue) }
    }

    static func isRough(_ log: StoolLog) -> Bool {
        log.pain >= 5 || log.bleeding != .none || (log.passed && log.form.isLoose) || (log.passed && log.form == .hardLumps)
    }

    /// Compares discomfort in the last 7 days with the 7 days before.
    static func trend(_ data: AppData, now: Date = Date()) -> Trend {
        func burden(_ log: StoolLog) -> Double {
            Double(log.pain) + (log.bleeding == .none ? 0 : 2) + Double(log.effort) * 0.3
        }
        let logs = data.stools.filter { $0.date <= now }
        let recent = logs.filter { now.timeIntervalSince($0.date) < 7 * 86400 }.map(burden)
        let before = logs.filter { let a = now.timeIntervalSince($0.date); return a >= 7 * 86400 && a < 14 * 86400 }.map(burden)
        guard recent.count >= 3, before.count >= 3, let r = recent.mean, let b = before.mean else { return .unknown }
        if r <= b - 0.8 { return .easier }
        if r >= b + 0.8 { return .harder }
        return .same
    }
}
