import Foundation

/// The part of the day a step belongs to, so a plan reads like a routine and not a pile of advice.
enum PlanMoment: Int, CaseIterable, Identifiable {
    case morning, toilet, day, evening
    var id: Int { rawValue }
    var title: String {
        switch self {
        case .morning: return "Morning"
        case .toilet: return "Bathroom visits"
        case .day: return "Through the day"
        case .evening: return "Evening"
        }
    }

    static func of(_ taskID: String) -> PlanMoment {
        switch taskID {
        case "aftermeal", "medicine", "pinhygiene": return .morning
        case "sitz", "short", "nophone", "footstool", "gentle": return .toilet
        case "calm", "latemeal": return .evening
        default: return .day
        }
    }
}

/// A daily routine built from the person's conditions. It supports what a clinician recommends and never replaces it.
struct CarePlan: Equatable {
    struct Goal: Identifiable, Equatable {
        var id: String
        var name: String
        /// What usually happens, in one line.
        var outlook: String
        var focus: RecoveryStage?
        /// Shown when there are no step-by-step stages.
        var note: String
        var needsClinician: Bool
    }

    var goals: [Goal]
    var steps: [CareTask]
    var forMinor: Bool

    func steps(at moment: PlanMoment) -> [CareTask] { steps.filter { PlanMoment.of($0.id) == moment } }

    /// Everyday habits for someone without a condition.
    static let basics = ["aftermeal", "short", "fiber", "water", "move"]

    static func make(profile: Profile, conditions: [UserCondition]) -> CarePlan {
        let infos = conditions.map { ConditionLibrary.info(for: $0) }
        // Steps that help several conditions come first.
        var counts: [String: Int] = [:]
        var order: [String] = []
        for id in infos.isEmpty ? basics : infos.flatMap(\.tasks) {
            if counts[id] == nil { order.append(id) }
            counts[id, default: 0] += 1
        }
        let ranked = order.enumerated().sorted { a, b in
            let x = counts[a.element] ?? 0, y = counts[b.element] ?? 0
            return x == y ? a.offset < b.offset : x > y
        }
        let goals = zip(conditions, infos).map { condition, info in
            let custom = condition.customName ?? ""
            return Goal(id: condition.id.uuidString, name: custom.isEmpty ? info.name : custom, outlook: outlook(info.course),
                        focus: RecoveryStages.stages(for: info.id).first, note: info.courseNote, needsClinician: info.course == .clinicianLed)
        }
        return CarePlan(goals: goals, steps: ranked.compactMap { CareTasks.byID[$0.element] }, forMinor: profile.isMinor)
    }

    static func outlook(_ course: ConditionInfo.Course) -> String {
        switch course {
        case .heals(let range): return "Usually settles in \(span(range))"
        case .ongoing: return "Long-term. The aim is more calm days"
        case .clinicianLed: return "Your clinician sets the pace"
        }
    }

    static func span(_ days: ClosedRange<Int>) -> String {
        func unit(_ size: Int, _ name: String) -> String {
            let low = max(1, Int((Double(days.lowerBound) / Double(size)).rounded()))
            let high = max(low, Int((Double(days.upperBound) / Double(size)).rounded()))
            return low == high ? "about \(low) \(name)\(low == 1 ? "" : "s")" : "\(low) to \(high) \(name)s"
        }
        if days.upperBound <= 14 { return unit(1, "day") }
        return days.upperBound < 112 ? unit(7, "week") : unit(30, "month")
    }
}

/// A few honest words of encouragement, chosen from what really happened.
struct Cheer: Equatable {
    var title: String
    var body: String

    static func today(_ data: AppData, now: Date = Date(), calendar: Calendar = .current) -> Cheer {
        let streak = Streak.compute(data, now: now, calendar: calendar)
        let last = data.stools.filter { $0.date <= now }.max { $0.date < $1.date }
        let trend = data.activeConditions.map(\.startDate).min().map { RecoveryEngine.trend(data, since: $0, now: now) }

        if AlertEngine.alerts(data, now: now, calendar: calendar).contains(where: { $0.level >= .urgent }) {
            return Cheer(title: "Getting checked is part of healing", body: "Something in your logs needs a clinician's eye first. Your plan will still be here afterwards.")
        }
        if let last, now.timeIntervalSince(last.date) < 86400, RecoveryEngine.isRough(last) {
            return Cheer(title: "One rough visit isn't a step back to zero", body: "Healing goes up and down. Drink something, be gentle with yourself, and go again tomorrow.")
        }
        if trend == .improving {
            return Cheer(title: "Your days are getting easier", body: "Your logs show less trouble than before. What you're doing seems to suit you, so keep it going.")
        }
        if streak.loggedToday && Streak.milestones.contains(streak.current) {
            return Cheer(title: "\(streak.current) days in a row", body: "That's real commitment to your own health. Be proud of it.")
        }
        let active = activeDays(data, now: now, calendar: calendar).filter { $0 }.count
        if active >= 5 {
            return Cheer(title: "\(active) of the last 7 days on plan", body: "This is how habits form. You're showing up for yourself.")
        }
        if active == 0 {
            return Cheer(title: "Start with one small thing", body: "Pick the easiest step below. One is enough for today.")
        }
        return lines[Day.between(Date(timeIntervalSince1970: 0), now, calendar) % lines.count]
    }

    static let lines: [Cheer] = [
        Cheer(title: "Slow is still forward", body: "Your gut likes routine more than effort. Small steps, most days, do the work."),
        Cheer(title: "You're not the only one", body: "Gut and bottom problems are very common. Looking after yours is nothing to be shy about."),
        Cheer(title: "You know your body best", body: "Every log makes the picture clearer, for you and for your doctor."),
        Cheer(title: "Missed a step? That's fine", body: "Plans bend. Pick it up again with the next meal or the next visit."),
    ]

    /// Whether at least one plan step was ticked on each of the last seven days, oldest first.
    static func activeDays(_ data: AppData, now: Date = Date(), calendar: Calendar = .current) -> [Bool] {
        let ticked = Set(data.planTicks.map(\.day))
        return (0..<7).reversed().map { ticked.contains(Day.key(Day.adding(-$0, to: now, calendar), calendar)) }
    }
}
