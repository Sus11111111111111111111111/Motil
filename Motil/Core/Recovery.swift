import Foundation

struct RecoveryStatus: Equatable {
    enum Trend: String { case improving = "Improving", steady = "Steady", worse = "Getting worse", unknown = "Not enough logs yet"
        var title: String { tr(key: rawValue) }
    }
    enum Kind: Equatable {
        /// Counting towards a window of dates.
        case window(earliest: Date, latest: Date, progress: Double, daysLeft: ClosedRange<Int>)
        /// Past the usual window.
        case overdue(latest: Date)
        /// Long-term: how many days since the last rough day.
        case calm(days: Int, best: Int)
        /// No estimate is appropriate.
        case none
    }
    var kind: Kind
    var trend: Trend
    /// Days since the start with hard stool, bleeding or heavy straining.
    var setbacks: Int
    var fromClinician: Bool
    var message: String
}

enum RecoveryEngine {
    /// Each setback day moves the window by one day, up to this many. It is the app's rule of thumb, shown as such.
    static let maximumShift = 14

    static func status(_ condition: UserCondition, data: AppData, now: Date = Date(), calendar: Calendar = .app) -> RecoveryStatus {
        let info = ConditionLibrary.info(for: condition, minor: data.profile.isMinor)
        let trend = self.trend(data, since: condition.startDate, now: now)
        let elapsed = max(0, Day.between(condition.startDate, now, calendar))
        let setbacks = info.strainSensitive ? setbackDays(data, since: condition.startDate, now: now, calendar: calendar) : 0

        if let date = condition.clinicianDate {
            let total = max(1, Day.between(condition.startDate, date, calendar))
            let left = Day.between(now, date, calendar)
            let kind: RecoveryStatus.Kind = left < 0 ? .overdue(latest: date)
                : .window(earliest: date, latest: date, progress: min(1, Double(elapsed) / Double(total)), daysLeft: left...left)
            return RecoveryStatus(kind: kind, trend: trend, setbacks: setbacks, fromClinician: true,
                                  message: message(info, kind: kind, trend: trend, setbacks: setbacks))
        }

        let kind: RecoveryStatus.Kind
        switch info.course {
        case .heals(let range):
            let shift = min(maximumShift, setbacks)
            let low = range.lowerBound + shift, high = range.upperBound + shift
            let earliest = Day.adding(low, to: calendar.startOfDay(for: condition.startDate), calendar)
            let latest = Day.adding(high, to: calendar.startOfDay(for: condition.startDate), calendar)
            if elapsed > high {
                kind = .overdue(latest: latest)
            } else {
                kind = .window(earliest: earliest, latest: latest, progress: min(1, Double(elapsed) / Double(high)),
                               daysLeft: max(0, low - elapsed)...max(0, high - elapsed))
            }
        case .ongoing:
            kind = calm(data, since: condition.startDate, now: now, calendar: calendar)
        case .clinicianLed:
            kind = .none
        }
        return RecoveryStatus(kind: kind, trend: trend, setbacks: setbacks, fromClinician: false,
                              message: message(info, kind: kind, trend: trend, setbacks: setbacks))
    }

    /// Name of the stage the person is probably in, for conditions with timed stages.
    static func stageTitle(_ condition: UserCondition, status: RecoveryStatus, now: Date = Date()) -> String? {
        RecoveryStages.currentIndex(condition, setbacks: status.setbacks, now: now)
            .map { RecoveryStages.stages(for: condition.conditionID)[$0].title }
    }

    static func isRough(_ log: StoolLog) -> Bool {
        log.pain >= 5 || log.bleeding != .none || (log.passed && log.form.isLoose) || (log.passed && log.form == .hardLumps)
    }

    private static func setbackDays(_ data: AppData, since start: Date, now: Date, calendar: Calendar) -> Int {
        // The first two days are the injury itself, not a setback.
        let from = Day.adding(2, to: calendar.startOfDay(for: start), calendar)
        return Set(data.stools.filter { log in
            log.date >= from && log.date <= now
                && ((log.passed && log.form.isHard) || log.effort >= 7 || log.bleeding == .inBowl || log.bleeding == .mixedIn)
        }.map { Day.key($0.date, calendar) }).count
    }

    private static func calm(_ data: AppData, since start: Date, now: Date, calendar: Calendar) -> RecoveryStatus.Kind {
        let logged = data.stools.filter { $0.date <= now }.sorted { $0.date < $1.date }
        guard let first = logged.first else { return .calm(days: 0, best: 0) }
        // Count only from when the person began logging, never from before the app knew them.
        var last = max(first.date, min(start, now))
        var best = 0
        for log in logged where log.date >= last && isRough(log) {
            best = max(best, Day.between(last, log.date, calendar))
            last = log.date
        }
        let days = max(0, Day.between(last, now, calendar))
        return .calm(days: days, best: max(best, days))
    }

    /// Compares discomfort in the last 7 days with the 7 days before.
    static func trend(_ data: AppData, since start: Date, now: Date) -> RecoveryStatus.Trend {
        func burden(_ log: StoolLog) -> Double {
            Double(log.pain) + (log.bleeding == .none ? 0 : 2) + Double(log.effort) * 0.3
        }
        let logs = data.stools.filter { $0.date >= start.addingTimeInterval(-86400) && $0.date <= now }
        let recent = logs.filter { now.timeIntervalSince($0.date) < 7 * 86400 }.map(burden)
        let before = logs.filter { let a = now.timeIntervalSince($0.date); return a >= 7 * 86400 && a < 14 * 86400 }.map(burden)
        guard recent.count >= 3, before.count >= 3, let r = recent.mean, let b = before.mean else { return .unknown }
        if r <= b - 0.8 { return .improving }
        if r >= b + 0.8 { return .worse }
        return .steady
    }

    private static func message(_ info: ConditionInfo, kind: RecoveryStatus.Kind, trend: RecoveryStatus.Trend, setbacks: Int) -> String {
        if trend == .worse {
            return tr("The last week was harder than the one before. That can happen, but if it continues, call your clinician.")
        }
        switch kind {
        case .overdue:
            return tr("This is taking longer than usual. That isn't your fault, and it is a good reason to have it looked at again.")
        case .window(_, _, let progress, _):
            if trend == .improving { return tr("You're feeling better than last week. Keep your plan going, even on good days.") }
            if setbacks > 0 && info.strainSensitive {
                return setbacks == 1 ? tr("Hard stools or straining on 1 day may slow healing. Fiber, water and short visits help most.")
                    : tr("Hard stools or straining on \(setbacks) days may slow healing. Fiber, water and short visits help most.")
            }
            return progress < 0.34 ? tr("Early days. Soft stool and small daily habits do the work now.")
                : tr("You're well into it. Healing tissue is still fragile, so keep going.")
        case .calm(let days, let best):
            if days == 0 { return tr("Rough days happen. Today's log still helps you and your clinician see the pattern.") }
            if days >= best && days >= 3 { return tr("This is your longest calm stretch so far.") }
            return days == 1 ? tr("1 calm day and counting.") : tr("\(days) calm days and counting.")
        case .none:
            return tr("Follow your care team's plan. Your logs here can help them see how it's going.")
        }
    }
}

struct Adherence: Equatable {
    var taken: Int
    var due: Int
    var fraction: Double { due == 0 ? 0 : Double(min(taken, due)) / Double(due) }
}

extension AppData {
    func isTaken(_ med: UserMedication, slot: ClockTime, on day: Date, _ calendar: Calendar = .app) -> Bool {
        doses.contains { $0.medicationID == med.id && $0.slot == slot.key && calendar.isDate($0.date, inSameDayAs: day) }
    }

    /// Scheduled doses taken over the last seven days, counting only times that have passed.
    func adherence(_ med: UserMedication, now: Date = Date(), calendar: Calendar = .app) -> Adherence {
        var taken = 0, due = 0
        for offset in 0..<7 {
            let day = Day.adding(-offset, to: now, calendar)
            for slot in med.times {
                guard let when = calendar.date(bySettingHour: slot.hour, minute: slot.minute, second: 0, of: day),
                      when >= med.startDate else { continue }
                let done = isTaken(med, slot: slot, on: day, calendar)
                if done { taken += 1 }
                if done || when <= now { due += 1 }
            }
        }
        return Adherence(taken: taken, due: due)
    }

    /// Tells people when an over-the-counter limit or their own course length has been reached.
    func courseNotice(_ med: UserMedication, now: Date = Date(), calendar: Calendar = .app) -> String? {
        let day = Day.between(med.startDate, now, calendar) + 1
        if let course = med.courseDays {
            if day > course { return tr("Your \(course)-day course has ended. Check with your prescriber before carrying on.") }
            return tr("Day \(day) of \(course)")
        }
        if let limit = MedicationLibrary.byID[med.medicationID]?.selfCareLimit, day > limit {
            return tr("Over \(limit) days. Without a prescription, labels say to check with a doctor now.")
        }
        return nil
    }
}
