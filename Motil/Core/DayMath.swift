import Foundation

enum Day {
    static func key(_ date: Date, _ calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// Whole calendar days from `a` to `b`.
    static func between(_ a: Date, _ b: Date, _ calendar: Calendar = .current) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: a), to: calendar.startOfDay(for: b)).day ?? 0
    }

    static func adding(_ days: Int, to date: Date, _ calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: .day, value: days, to: date) ?? date
    }
}

extension Array where Element == Double {
    var mean: Double? { isEmpty ? nil : reduce(0, +) / Double(count) }
    var median: Double? {
        guard !isEmpty else { return nil }
        let s = sorted(), m = count / 2
        return count % 2 == 1 ? s[m] : (s[m - 1] + s[m]) / 2
    }
}

extension AppData {
    func fiber(on day: Date, _ calendar: Calendar = .current) -> Double {
        foods.filter { calendar.isDate($0.date, inSameDayAs: day) }
            .reduce(0) { $0 + (food($1.foodID)?.fiber ?? 0) * $1.servings }
    }

    func waterTotal(on day: Date, _ calendar: Calendar = .current) -> Double {
        water.filter { calendar.isDate($0.date, inSameDayAs: day) }.reduce(0) { $0 + $1.milliliters }
    }

    /// Bowel movements only (sessions where nothing came are left out), oldest first.
    var movements: [StoolLog] { stools.filter(\.passed).sorted { $0.date < $1.date } }

    func hadColorFood(_ color: StoolColor, before date: Date, hours: Double = 72) -> Bool {
        foods.contains { entry in
            let age = date.timeIntervalSince(entry.date) / 3600
            return age >= 0 && age <= hours && food(entry.foodID)?.color == color
        }
    }

    /// Medicines from the library taken (or active on a schedule) shortly before a date.
    func medicineInfo(before date: Date, hours: Double = 72) -> [MedicationInfo] {
        let dosed = Set(doses.filter {
            let age = date.timeIntervalSince($0.date) / 3600
            return age >= 0 && age <= hours
        }.map(\.medicationID))
        return medications.filter { dosed.contains($0.id) }.compactMap { MedicationLibrary.byID[$0.medicationID] }
    }
}
