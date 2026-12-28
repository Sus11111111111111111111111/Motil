#if DEBUG
import Foundation

/// Used only by debug builds launched with `-sample YES`, for screenshots and layout checks.
enum SampleData {
    static func make(now: Date = Date()) -> AppData {
        var d = AppData()
        d.profile.name = "Sam"
        d.profile.onboarded = true
        d.profile.age = 34
        d.profile.fiberGroup = .men
        d.profile.healthOn = true
        d.profile.healthAll = true
        let calendar = Calendar.app
        func at(_ daysAgo: Int, _ hour: Int, _ minute: Int = 0) -> Date {
            calendar.date(bySettingHour: hour, minute: minute, second: 0, of: Day.adding(-daysAgo, to: now)) ?? now
        }
        let forms: [Int] = [4, 4, 3, 5, 4, 3, 4, 6, 4, 3, 3, 4, 2, 4, 3, 5, 3, 2, 3, 4, 2, 1, 2, 3, 2, 2, 3, 1, 2, 2]
        for (day, raw) in forms.enumerated() where day != 8 && day != 19 {
            let form = StoolForm(rawValue: raw) ?? .smooth
            var log = StoolLog(date: at(day + 1, 7, 10 + (day * 7) % 45), duration: Double(180 + (day * 41) % 200 + day * 14), form: form)
            log.effort = min(10, max(0, 7 - raw + day / 6))
            log.pain = min(10, day / 5 + (form.isHard ? 2 : 0))
            log.color = day % 9 == 4 ? .green : (day % 4 == 1 ? .darkBrown : .brown)
            log.bleeding = day == 24 || day == 27 ? .onPaper : .none
            log.residues = day == 3 ? [.corn] : (day == 11 ? [.corn] : [])
            log.heart = HeartSummary(baseline: 64, peak: 74 + Double(log.effort) * 2, average: 71, sampleCount: 4)
            log.expectedForm = 3.8
            d.stools.append(log)
        }
        let menu = ["oats", "salad", "chicken", "wholebread", "lentils", "apple", "popcorn", "broccoli", "yogurt", "coffee"]
        for day in 0..<30 {
            for meal in 0..<4 {
                let when = at(day, 8 + meal * 4)
                if when <= now { d.foods.append(FoodLog(date: when, foodID: menu[(day * 3 + meal * 2) % menu.count])) }
            }
            for cup in 0..<6 where at(day, 8 + cup * 2) <= now { d.water.append(WaterLog(date: at(day, 8 + cup * 2), milliliters: 300)) }
        }
        d.foods.append(FoodLog(date: now.addingTimeInterval(-25 * 3600), foodID: "popcorn"))
        d.foods.append(FoodLog(date: now.addingTimeInterval(-5 * 86400), foodID: "corn"))
        // The last meal is far enough along to show nutrients on their way.
        d.foods.removeAll { $0.date > now.addingTimeInterval(-5 * 3600) }
        for food in ["avocado", "wholebread", "yogurt"] { d.foods.append(FoodLog(date: now.addingTimeInterval(-5 * 3600), foodID: food)) }
        d.conditions = [UserCondition(conditionID: "fissure-acute", startDate: at(20, 9))]
        let med = UserMedication(medicationID: "psyllium", name: "Psyllium", instructions: "1 packet in a full glass of water",
                                 times: [ClockTime(hour: 8, minute: 0), ClockTime(hour: 19, minute: 0)], startDate: at(20, 7))
        d.medications = [med]
        for day in 0..<20 { d.doses.append(DoseLog(date: at(day, 8, 5), medicationID: med.id, slot: "08:00")) }
        d.doses.removeAll { $0.date > now }
        for day in [0, 1, 2, 4, 5, 6] {
            for task in ["fiber", "water", "sitz"] { d.planTicks.append(PlanTick(day: Day.key(Day.adding(-day, to: now)), taskID: task)) }
        }
        if UserDefaults.standard.bool(forKey: "baby") { addBaby(to: &d, now: now) }
        return d
    }

    private static func addBaby(to d: inout AppData, now: Date) {
        d.baby = Baby(name: "Noor", birthDate: Day.adding(-130, to: now), milk: .both)
        d.babyMode = true
        d.babyCare = [UserCondition(conditionID: "baby-lactose-infant", startDate: Day.adding(-6, to: now)), UserCondition(conditionID: "baby-rash", startDate: Day.adding(-1, to: now))]
        let kinds: [BabyStool] = [.loose, .soft, .loose, .watery, .soft, .pellets], colors: [BabyColor] = [.mustard, .tan, .mustard, .green, .brown]
        for hours in stride(from: 1, to: 24 * 25, by: 4) {
            let date = now.addingTimeInterval(-Double(hours) * 3600)
            let isDirty = hours % 3 == 0
            d.diaperLogs.append(DiaperLog(date: date, stool: isDirty ? kinds[hours / 3 % kinds.count] : nil, color: colors[hours % colors.count], strained: hours % 9 == 0))
            d.feedLogs.append(FeedLog(date: date.addingTimeInterval(-1800), kind: hours % 8 == 1 ? .bottle : .breast, minutes: hours % 8 == 1 ? nil : 14, milliliters: hours % 8 == 1 ? 120 : nil,
                                       ended: hours % 8 == 1 ? date.addingTimeInterval(-1800 + Double(11 + hours % 7) * 60) : nil))

        }
    }

    static func healthDays(now: Date = Date()) -> [HealthDay] {
        (0..<30).reversed().map { day in
            let age = Double(day)
            var values: [HealthMetric: Double] = [.restingHeart: 61, .variability: 48, .caffeine: 140]
            values[.sleep] = 7.6 - age * 0.05 + (day % 3 == 0 ? -0.7 : 0.3)
            values[.steps] = 9200 - age * 120 + Double((day * 731) % 2400)
            values[.exercise] = Double(18 + (day * 7) % 24)
            return HealthDay(day: Day.key(Day.adding(-day, to: now)), values: values, symptoms: day % 9 == 4 ? ["Bloating"] : [])
        }
    }
}
#endif
