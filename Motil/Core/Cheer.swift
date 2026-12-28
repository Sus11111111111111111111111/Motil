import Foundation

/// A few honest words of encouragement, chosen from what really happened.
struct Cheer: Equatable {
    var title: String
    var body: String

    static func today(_ data: AppData, now: Date = Date(), calendar: Calendar = .app) -> Cheer {
        let streak = Streak.compute(data, now: now, calendar: calendar)
        let last = data.stools.filter { $0.date <= now }.max { $0.date < $1.date }

        if AlertEngine.alerts(data, now: now, calendar: calendar).contains(where: { $0.level >= .urgent }) {
            return Cheer(title: tr("Getting checked comes first"), body: tr("Something in your logs needs a clinician's eye. Asking early is the right thing to do."))
        }
        if let last, now.timeIntervalSince(last.date) < 86400, Comfort.isRough(last) {
            return Cheer(title: tr("One rough visit is just one visit"), body: tr("Some days are harder than others. Drink something, be gentle with yourself, and go again tomorrow."))
        }
        if Comfort.trend(data, now: now) == .easier {
            return Cheer(title: tr("Your days are getting easier"), body: tr("Your logs show less trouble than before. What you're doing seems to suit you, so keep it going."))
        }
        if streak.loggedToday && Streak.milestones.contains(streak.current) {
            return Cheer(title: tr("\(streak.current) days in a row"), body: tr("That's real commitment to your own health. Be proud of it."))
        }
        let active = activeDays(data, now: now, calendar: calendar).filter { $0 }.count
        if active >= 5 {
            return Cheer(title: tr("\(active) of the last 7 days logged"), body: tr("This is how habits form. You're showing up for yourself."))
        }
        if active == 0 {
            return Cheer(title: tr("Start with one small thing"), body: tr("Log a visit, a meal or a glass of water. One is enough for today."))
        }
        return lines[Day.between(Date(timeIntervalSince1970: 0), now, calendar) % lines.count]
    }

    static var lines: [Cheer] { [
        Cheer(title: tr("Slow is still forward"), body: tr("Your gut likes routine more than effort. Small steps, most days, do the work.")),
        Cheer(title: tr("You're not the only one"), body: tr("Gut and bottom problems are very common. Looking after yours is nothing to be shy about.")),
        Cheer(title: tr("You know your body best"), body: tr("Every log makes the picture clearer, for you and for your doctor.")),
        Cheer(title: tr("Missed a day? That's fine"), body: tr("Pick it up again with the next meal or the next visit.")),
    ] }

    /// Whether something was logged on each of the last seven days, oldest first.
    static func activeDays(_ data: AppData, now: Date = Date(), calendar: Calendar = .app) -> [Bool] {
        (0..<7).reversed().map { data.hasLogged(on: Day.adding(-$0, to: now, calendar), calendar) }
    }
}
