import Foundation

struct Streak: Equatable {
    var current: Int
    var longest: Int
    var loggedToday: Bool
    static let milestones = [3, 7, 14, 30, 60, 100, 180, 365]
    var next: Int? { Self.milestones.first { $0 > current } }
    var reached: [Int] { Self.milestones.filter { $0 <= longest } }

    static func compute(_ data: AppData, now: Date = Date(), calendar: Calendar = .app) -> Streak {
        var days = Set<Date>()
        let dates = data.stools.map(\.date) + data.foods.map(\.date) + data.checkIns.map(\.date) + data.doses.map(\.date) + data.diaperLogs.map(\.date) + data.feedLogs.map(\.date)
        for d in dates where d <= now { days.insert(calendar.startOfDay(for: d)) }
        let today = calendar.startOfDay(for: now)
        let logged = days.contains(today)

        func run(endingAt end: Date) -> Int {
            var n = 0, d = end
            while days.contains(d) { n += 1; d = calendar.startOfDay(for: Day.adding(-1, to: d, calendar)) }
            return n
        }
        // A streak isn't broken until today is over.
        let current = run(endingAt: logged ? today : calendar.startOfDay(for: Day.adding(-1, to: today, calendar)))
        var longest = 0
        for d in days where !days.contains(calendar.startOfDay(for: Day.adding(1, to: d, calendar))) {
            longest = max(longest, run(endingAt: d))
        }
        return Streak(current: current, longest: longest, loggedToday: logged)
    }
}
