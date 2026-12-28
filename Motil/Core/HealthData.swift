import Foundation

/// One day of Apple Health totals. Kept in memory only, never written to Motil's own file.
struct HealthDay: Equatable, Identifiable {
    var day: String
    var values: [HealthMetric: Double] = [:]
    var symptoms: [String] = []
    var id: String { day }
}

enum HealthMetric: String, CaseIterable, Identifiable {
    case sleep, steps, exercise, energy, water, fiber, caffeine, restingHeart, variability, breathing, temperature, weight

    var id: String { rawValue }
    var title: String {
        switch self {
        case .sleep: return tr("Sleep")
        case .steps: return tr("Steps")
        case .exercise: return tr("Exercise")
        case .energy: return tr("Active energy")
        case .water: return tr("Water")
        case .fiber: return tr("Fiber")
        case .caffeine: return tr("Caffeine")
        case .restingHeart: return tr("Resting heart rate")
        case .variability: return tr("Heart rate variability")
        case .breathing: return tr("Breathing rate")
        case .temperature: return tr("Body temperature")
        case .weight: return tr("Weight")
        }
    }
    var unit: String {
        switch self {
        case .sleep: return "h"
        case .steps: return tr("steps")
        case .exercise: return tr("min")
        case .energy: return tr("kcal")
        case .water: return tr("L")
        case .fiber: return "g"
        case .caffeine: return "mg"
        case .restingHeart: return tr("bpm")
        case .variability: return "ms"
        case .breathing: return tr("/min")
        case .temperature: return tr("°C")
        case .weight: return "kg"
        }
    }
}

/// Something that tended to go together. A pattern, not proof.
struct HealthLink: Equatable, Identifiable {
    var metric: HealthMetric
    /// Share of stools in the typical range, 0 to 1.
    var withMore: Double
    var withLess: Double
    var id: String { metric.rawValue }
}

enum HealthInsights {
    /// Splits days at the person's own midpoint and compares the stools that followed.
    static func links(_ days: [HealthDay], movements: [StoolLog], minimum: Int = 5, calendar: Calendar = .app) -> [HealthLink] {
        let byDay = Dictionary(days.map { ($0.day, $0) }, uniquingKeysWith: { $1 })
        return [HealthMetric.sleep, .steps, .exercise, .water, .fiber, .caffeine].compactMap { metric in
            let pairs: [(value: Double, typical: Bool)] = movements.compactMap { log in
                // Sleep counts for the morning it ended. Everything else acts the day after.
                let day = metric == .sleep ? log.date : Day.adding(-1, to: log.date, calendar)
                guard let value = byDay[Day.key(day, calendar)]?.values[metric] else { return nil }
                return (value, log.form.isTypical)
            }
            guard let middle = pairs.map(\.value).median else { return nil }
            let more = pairs.filter { $0.value > middle }, less = pairs.filter { $0.value <= middle }
            guard more.count >= minimum, less.count >= minimum else { return nil }
            func share(_ list: [(value: Double, typical: Bool)]) -> Double { Double(list.filter(\.typical).count) / Double(list.count) }
            let link = HealthLink(metric: metric, withMore: share(more), withLess: share(less))
            return abs(link.withMore - link.withLess) >= 0.15 ? link : nil
        }
    }

    static func average(_ metric: HealthMetric, _ days: [HealthDay]) -> Double? { days.compactMap { $0.values[metric] }.mean }

    /// The most frequent symptoms first.
    static func symptoms(_ days: [HealthDay]) -> [(name: String, days: Int)] {
        Dictionary(grouping: days.flatMap { Array(Set($0.symptoms)) }) { $0 }
            .map { ($0.key, $0.value.count) }
            .sorted { ($0.1, $1.0) > ($1.1, $0.0) }
    }
}

enum SleepMath {
    /// Seconds covered by the stretches, counting overlaps once.
    static func merged(_ stretches: [(start: Date, end: Date)]) -> TimeInterval {
        var total: TimeInterval = 0
        var reach = Date.distantPast
        for stretch in stretches.sorted(by: { $0.start < $1.start }) where stretch.end > reach {
            total += stretch.end.timeIntervalSince(max(reach, stretch.start))
            reach = stretch.end
        }
        return total
    }
}
