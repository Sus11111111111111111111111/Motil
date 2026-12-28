import Foundation

struct DayValue: Identifiable, Equatable {
    var date: Date
    var value: Double
    var id: Date { date }
}

struct FoodPattern: Identifiable, Equatable {
    var name: String
    var difference: Double
    var meals: Int
    var id: String { name }
}

enum Insights {
    static func inRange(_ data: AppData, days: Int, now: Date = Date(), calendar: Calendar = .app) -> [StoolLog] {
        let start = calendar.startOfDay(for: Day.adding(-(days - 1), to: now, calendar))
        return data.stools.filter { $0.date >= start && $0.date <= now }.sorted { $0.date < $1.date }
    }

    static func daily(_ days: Int, now: Date = Date(), calendar: Calendar = .app, _ value: (Date) -> Double) -> [DayValue] {
        (0..<days).reversed().map {
            let d = calendar.startOfDay(for: Day.adding(-$0, to: now, calendar))
            return DayValue(date: d, value: value(d))
        }
    }

    /// Foods after which stool form tended to differ from the person's usual. A pattern, not proof.
    static func patterns(_ data: AppData, minimumMeals: Int = 4, threshold: Double = 0.7) -> [FoodPattern] {
        let moves = data.movements
        guard moves.count >= 10, let usual = moves.map({ Double($0.form.rawValue) }).mean else { return [] }
        var results: [FoodPattern] = []
        for (id, entries) in Dictionary(grouping: data.foods, by: \.foodID) {
            guard let food = data.food(id) else { continue }
            var values: [Double] = []
            for entry in entries {
                // The first movement 8 to 48 hours after eating.
                if let next = moves.first(where: { let h = $0.date.timeIntervalSince(entry.date) / 3600; return h >= 8 && h <= 48 }) {
                    values.append(Double(next.form.rawValue))
                }
            }
            // Foods eaten nearly every day can't be told apart from "usual".
            guard values.count >= minimumMeals, values.count * 3 <= moves.count * 2, let mean = values.mean,
                  abs(mean - usual) >= threshold else { continue }
            results.append(FoodPattern(name: food.name, difference: mean - usual, meals: values.count))
        }
        return results.sorted { (abs($0.difference), $1.name) > (abs($1.difference), $0.name) }
    }

    /// How often the logged form was within one step of the forecast.
    static func forecastAccuracy(_ data: AppData) -> (hits: Int, total: Int) {
        let scored = data.movements.filter { $0.expectedForm != nil }
        let hits = scored.filter { abs(Double($0.form.rawValue) - ($0.expectedForm ?? 0)) <= 1 }.count
        return (hits, scored.count)
    }
}

enum Export {
    static var fileURL: URL { FileManager.default.temporaryDirectory.appendingPathComponent("Motil logs.csv") }
    static var copyURL: URL { FileManager.default.temporaryDirectory.appendingPathComponent("Motil copy.json") }

    /// The files are only there while they can be shared, not for longer.
    static func clean() {
        for url in [fileURL, copyURL] { try? FileManager.default.removeItem(at: url) }
    }

    /// Everything Motil keeps about someone, in a form that other software can read.
    static func copy(_ data: AppData) throws -> Data {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        e.dateEncodingStrategy = .iso8601
        return try e.encode(data)
    }

    /// The baby's diapers and feeds, in one list by time.
    static func babyCSV(_ data: AppData) -> String {
        let iso = ISO8601DateFormatter()
        var rows: [(Date, [String])] = data.diaperLogs.map { log in
            (log.date, ["diaper", log.wet ? tr("yes") : tr("no"), log.stool?.title ?? "", log.isDirty ? log.color.title : "", log.isDirty ? log.blood.title : "",
                        log.signs.map(\.title).joined(separator: "; "), "", "", log.note])
        }
        rows += data.feedLogs.map { feed in
            (feed.date, ["feed", "", "", "", "", "", feed.kind.title, feed.milliliters.map { "\(Int($0)) ml" } ?? feed.minutes.map { "\($0) min" } ?? "", feed.what, feed.ended.map { $0.ISO8601Format() } ?? ""])
        }
        let lines = rows.sorted { $0.0 < $1.0 }.map { ([iso.string(from: $0.0)] + $0.1).map(escape).joined(separator: ",") }
        return (Language.isArabic ? "\u{FEFF}" : "") + (["date,kind,wet,stool,color,blood,signs,feed,amount,note,bottle empty"] + lines).joined(separator: "\n") + "\n"
    }

    static func csv(_ data: AppData) -> String {
        let iso = ISO8601DateFormatter()
        var rows = ["date,minutes,passed,bristol_type,form,color,pain_0_10,effort_0_10,strain_estimate_0_100,bleeding,mucus,urgent,incomplete,undigested,warning_signs,hr_baseline,hr_peak,note"]
        for s in data.stools.sorted(by: { $0.date < $1.date }) {
            let cells: [String] = [
                iso.string(from: s.date),
                s.minutes.map { String(format: "%.1f", $0) } ?? "",
                s.passed ? tr("yes") : tr("no"),
                s.passed ? "\(s.form.rawValue)" : "",
                s.passed ? s.form.title : "",
                s.passed ? s.color.title : "",
                "\(s.pain)", "\(s.effort)", "\(StrainEstimator.estimate(s).score)",
                s.bleeding.title, s.mucus ? tr("yes") : tr("no"), s.urgent ? tr("yes") : tr("no"), s.incomplete ? tr("yes") : tr("no"),
                s.residues.map(\.title).joined(separator: "; "),
                s.warningSigns.map(\.title).joined(separator: "; "),
                s.heart.map { "\(Int($0.baseline.rounded()))" } ?? "",
                s.heart.map { "\(Int($0.peak.rounded()))" } ?? "",
                s.note,
            ]
            rows.append(cells.map(escape).joined(separator: ","))
        }
        // Without this mark, spreadsheets show Arabic as nonsense.
        return (Language.isArabic ? "\u{FEFF}" : "") + rows.joined(separator: "\n") + "\n"
    }

    static func escape(_ cell: String) -> String {
        // A leading = + - @ would run as a formula in a spreadsheet.
        var text = cell
        if let first = text.first, "=+-@".contains(first) { text = "'" + text }
        guard text.contains(where: { ",\"\n\r".contains($0) }) else { return text }
        return "\"" + text.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}
