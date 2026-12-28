import Foundation

// Everything Motil knows about children who haven't turned three. The rules for adults don't fit them, so nothing here is shared with those.

enum Milk: String, Codable, CaseIterable, Identifiable {
    case breast, formula, both, other
    var id: String { rawValue }
    var title: String {
        switch self {
        case .breast: return tr("Breast milk")
        case .formula: return tr("Formula")
        case .both: return tr("Both")
        case .other: return tr("Cow's milk or other")
        }
    }
}

struct Baby: Codable, Equatable, Identifiable {
    /// There is one baby at a time.
    var id: String { "baby" }
    var name = ""
    var birthDate: Date
    var milk: Milk = .breast

    func days(at date: Date = Date(), _ calendar: Calendar = .app) -> Int { max(0, Day.between(birthDate, date, calendar)) }
    func months(at date: Date = Date(), _ calendar: Calendar = .app) -> Int {
        max(0, calendar.dateComponents([.month], from: calendar.startOfDay(for: birthDate), to: date).month ?? 0)
    }
    func stage(at date: Date = Date(), _ calendar: Calendar = .app) -> BabyStage { BabyStage.of(days: days(at: date, calendar), months: months(at: date, calendar)) }

    /// Motil's baby mode is for ages 2 and under.
    static func earliestBirth(_ now: Date = Date(), _ calendar: Calendar = .app) -> Date {
        Day.adding(1, to: calendar.date(byAdding: .year, value: -3, to: calendar.startOfDay(for: now)) ?? now, calendar)
    }
    func hasOutgrown(at date: Date = Date(), _ calendar: Calendar = .app) -> Bool { months(at: date, calendar) >= 36 }

    func age(at date: Date = Date(), _ calendar: Calendar = .app) -> String {
        let days = days(at: date, calendar), months = months(at: date, calendar)
        if days == 0 { return tr("Born today") }
        if days == 1 { return tr("1 day old") }
        if days < 14 { return tr("\(days) days old") }
        if months < 2 { return tr("\(days / 7) weeks old") }
        return months < 24 ? tr("\(months) months old") : tr("2 years old")
    }
}

enum BabyStage: Int, CaseIterable, Identifiable {
    case firstDays, newborn, youngInfant, olderInfant, toddler
    var id: Int { rawValue }

    static func of(days: Int, months: Int) -> BabyStage {
        if days < 5 { return .firstDays }
        if days < 28 { return .newborn }
        return months < 6 ? .youngInfant : (months < 12 ? .olderInfant : .toddler)
    }

    var title: String {
        switch self {
        case .firstDays: return tr("First days")
        case .newborn: return tr("Newborn, to 4 weeks")
        case .youngInfant: return tr("1 to 5 months")
        case .olderInfant: return tr("6 to 11 months")
        case .toddler: return tr("1 to 2 years")
        }
    }

    var stool: [String] {
        switch self {
        case .firstDays:
            return [tr("The first stools are meconium: thick, sticky and black or dark green."), tr("Over a few days they turn green, then yellow."),
                    tr("The first one should come within 48 hours of birth.")]
        case .newborn:
            return [tr("Breastfed: yellow, runny, often with bits like small seeds."), tr("Formula-fed: tan or yellow and firmer, but no firmer than soft clay."),
                    tr("Stool after almost every feed is normal.")]
        case .youngInfant:
            return [tr("From 3 to 6 weeks, some breastfed babies go only once a week. That's fine when the stool is soft and your baby feeds and grows well."),
                    tr("Formula-fed babies usually go at least once a day."), tr("Green now and then is usually harmless.")]
        case .olderInfant:
            return [tr("Solid food makes stool thicker, darker and smellier."), tr("Pieces of peas, corn or carrot often come out whole."), tr("New foods can change the color for a day.")]
        case .toddler:
            return [tr("Soft and easy to pass matters more than how often."), tr("Holding it in is common after one painful stool, or when toilet training starts."), tr("Undigested pieces are normal in a child who grows well.")]
        }
    }

    var wet: String {
        switch self {
        case .firstDays: return tr("Expect about as many wet diapers as your baby is days old.")
        case .newborn, .youngInfant: return tr("From day 5, expect 6 or more wet diapers a day.")
        case .olderInfant, .toddler: return tr("Expect about 6 wet diapers a day. Diapers often get heavier and fewer with age, so look for a change from your child's usual.")
        }
    }

    var feeding: [String] {
        switch self {
        case .firstDays, .newborn:
            return [tr("Feed whenever your baby shows hunger, often 8 to 12 times a day."), tr("Only breast milk or formula. No water, juice, tea or honey."), tr("Mix formula exactly as the label says. Never water it down.")]
        case .youngInfant:
            return [tr("Breast milk or formula is all your baby needs until about 6 months."), tr("No water, juice, tea or honey."), tr("Don't start solid food before 4 months.")]
        case .olderInfant:
            return [tr("Start solid food at about 6 months, next to breast milk or formula."), tr("Offer 120 to 240 ml of water a day in a cup."), tr("No honey, juice or cow's milk as a drink before 12 months.")]
        case .toddler:
            return [tr("Whole milk is fine from 12 months: 480 to 720 ml a day at most. More can crowd out food and iron, and can constipate."), tr("Offer water through the day."), tr("Keep juice under 120 ml a day, or skip it."), tr("Offer fruit, vegetables, beans and whole grains daily.")]
        }
    }

    var care: [String] {
        switch self {
        case .firstDays, .newborn, .youngInfant:
            return [tr("Wipe from front to back with warm water and a soft cloth."), tr("Change wet or dirty diapers soon."), tr("Always lay your baby on their back to sleep, also with reflux.")]
        case .olderInfant:
            return [tr("Wash your hands and your baby's hands after each change."), tr("Sit your baby upright for meals and stay close."), tr("Cut round food into small pieces.")]
        case .toddler:
            return [tr("Watch for readiness before toilet training. Many children start between 18 months and 3 years."), tr("Use a potty or a footstool, so the feet rest on something."), tr("Never punish accidents. Praise trying.")]
        }
    }

    static let sources = ["babypoop", "babydrinks", "babysolids", "babywarning"]
}

// MARK: - Logs

enum BabyStool: String, Codable, CaseIterable, Identifiable {
    case meconium, watery, loose, soft, formed, pellets
    var id: String { rawValue }

    var title: String {
        switch self {
        case .meconium: return tr("Sticky, like tar")
        case .watery: return tr("Watery")
        case .loose: return tr("Runny or seedy")
        case .soft: return tr("Soft, like paste")
        case .formed: return tr("Formed")
        case .pellets: return tr("Hard pellets")
        }
    }

    func meaning(days: Int) -> String {
        switch self {
        case .meconium: return days < 7 ? tr("Meconium. Normal in the first days.") : tr("Meconium belongs to the first days. If stool this sticky comes later, show it to a doctor.")
        case .watery: return tr("One watery diaper can be normal, above all with breast milk. Three or more in a day, or a sudden change, is diarrhea.")
        case .loose: return tr("Normal for breastfed babies.")
        case .soft: return tr("Normal at any age.")
        case .formed: return days < 183 ? tr("Firmer than usual for this age. Watch for straining or hard stool.") : tr("Normal once your child eats solid food.")
        case .pellets: return tr("Hard, dry pellets mean constipation, however often they come.")
        }
    }
}

enum BabyColor: String, Codable, CaseIterable, Identifiable {
    case mustard, tan, brown, green, black, red, pale, white
    var id: String { rawValue }

    var title: String {
        switch self {
        case .mustard: return tr("Mustard yellow")
        case .tan: return tr("Tan")
        case .brown: return tr("Brown")
        case .green: return tr("Green")
        case .black: return tr("Black")
        case .red: return tr("Red")
        case .pale: return tr("Pale yellow or clay")
        case .white: return tr("White or gray")
        }
    }

    func meaning(days: Int) -> String {
        switch self {
        case .mustard, .tan, .brown: return tr("A normal color.")
        case .green: return tr("Usually harmless.")
        case .black: return days < 5 ? tr("Normal in the first days, while meconium passes.") : tr("After the first days, black can be iron drops or blood. Call your child's doctor.")
        case .red: return tr("Can be blood, or red food in older babies. Call your child's doctor unless you're sure it was food.")
        case .pale, .white: return tr("Bile may not be reaching the gut. Call your child's doctor today and keep the diaper or a photo.")
        }
    }

    var isPale: Bool { self == .pale || self == .white }
}

enum BabyBlood: String, Codable, CaseIterable, Identifiable {
    case none, streak, mixed
    var id: String { rawValue }
    var title: String {
        switch self {
        case .none: return tr("None")
        case .streak: return tr("A streak outside")
        case .mixed: return tr("Mixed in, or more")
        }
    }
}

enum BabySign: String, Codable, CaseIterable, Identifiable {
    case fever, greenVomit, bloodyVomit, forcefulVomit, sleepy, feedingPoorly, swollenBelly, cryingBouts, yellowSkin, dry
    var id: String { rawValue }
    var title: String {
        switch self {
        case .fever: return tr("Fever, 38 °C or more")
        case .greenVomit: return tr("Green vomit")
        case .bloodyVomit: return tr("Blood in vomit")
        case .forcefulVomit: return tr("Forceful vomiting")
        case .sleepy: return tr("Very sleepy or floppy")
        case .feedingPoorly: return tr("Feeding badly")
        case .swollenBelly: return tr("Hard, swollen belly")
        case .cryingBouts: return tr("Bouts of crying, knees pulled up")
        case .yellowSkin: return tr("Yellow skin or eyes")
        case .dry: return tr("Dry mouth, no tears or sunken soft spot")
        }
    }
}

struct DiaperLog: Codable, Identifiable, Equatable {
    var id = UUID()
    var date: Date
    var wet = true
    /// Nil when there was no stool.
    var stool: BabyStool?
    var color: BabyColor = .mustard
    var blood: BabyBlood = .none
    var mucus = false
    var strained = false
    var rash = false
    var signs: [BabySign] = []
    var note = ""

    var isDirty: Bool { stool != nil }
}

struct FeedLog: Codable, Identifiable, Equatable {
    enum Kind: String, Codable, CaseIterable, Identifiable {
        case breast, bottle, solids, water
        var id: String { rawValue }
        var title: String {
            switch self {
            case .breast: return tr("Breast")
            case .bottle: return tr("Bottle")
            case .solids: return tr("Solid food")
            case .water: return tr("Water")
            }
        }
    }
    var id = UUID()
    var date: Date
    var kind: Kind
    var minutes: Int?
    var milliliters: Double?
    var what = ""
    /// When the bottle was empty, or the baby had enough.
    var ended: Date?
    /// True while a bottle is being given. Optional, so older logs still load.
    var running: Bool?

    var isRunning: Bool { running == true }
    /// How long the bottle took.
    var bottleTime: TimeInterval? { kind == .bottle && !isRunning ? ended.map { max(0, $0.timeIntervalSince(date)) } : nil }
}

extension AppData {
    // Saved as optionals, so data from before baby mode still loads.
    var diaperLogs: [DiaperLog] { get { diapers ?? [] } set { diapers = newValue } }
    var feedLogs: [FeedLog] { get { feeds ?? [] } set { feeds = newValue } }
    var babyCare: [UserCondition] { get { babyConditions ?? [] } set { babyConditions = newValue } }
    /// The baby as a list of none or one, the shape syncing works with.
    var babyList: [Baby] { get { baby.map { [$0] } ?? [] } set { baby = newValue.first } }

    var runningBottle: FeedLog? { feedLogs.last { $0.isRunning } }

    /// The usual length of the last bottles, in minutes.
    var usualBottleMinutes: Double? { feedLogs.sorted { $0.date < $1.date }.compactMap(\.bottleTime).suffix(10).map { $0 / 60 }.median }

    var isBabyMode: Bool { baby != nil && (babyMode ?? !profile.onboarded) }
}

// MARK: - The day so far

struct BabyDay: Equatable {
    var wet = 0
    var dirty = 0
    var feeds = 0
    var milliliters = 0.0

    static func on(_ date: Date, _ data: AppData, _ calendar: Calendar = .app) -> BabyDay {
        var day = BabyDay()
        for log in data.diaperLogs where calendar.isDate(log.date, inSameDayAs: date) {
            day.wet += log.wet ? 1 : 0
            day.dirty += log.isDirty ? 1 : 0
        }
        for feed in data.feedLogs where calendar.isDate(feed.date, inSameDayAs: date) && feed.kind != .water {
            day.feeds += 1
            if !feed.isRunning { day.milliliters += feed.milliliters ?? 0 }
        }
        return day
    }

    /// The least to expect in a full day: one for each day of life at first, then six.
    static func expectedWet(days: Int) -> Int { days < 5 ? days + 1 : 6 }
}

// MARK: - Warning signs

/// Follows pediatric "when to call" advice, and leans further towards calling than the rules for adults do.
enum BabyAlerts {
    static func alerts(_ data: AppData, now: Date = Date(), calendar: Calendar = .app) -> [HealthAlert] {
        guard let baby = data.baby else { return [] }
        var out: [HealthAlert] = []
        for log in data.diaperLogs where log.date <= now && now.timeIntervalSince(log.date) < 2 * 86400 { out += alerts(for: log, baby: baby, calendar: calendar) }
        out += patterns(data, baby, now: now, calendar: calendar)
        var seen = Set<String>()
        return out.sorted { $0.level > $1.level }
            .filter { !data.dismissedAlerts.contains($0.id) }
            .filter { seen.insert($0.title).inserted }
    }

    static func alerts(for log: DiaperLog, baby: Baby, calendar: Calendar = .app) -> [HealthAlert] {
        var out: [HealthAlert] = []
        let key = log.id.uuidString
        let days = baby.days(at: log.date, calendar), months = baby.months(at: log.date, calendar)
        let signs = Set(log.signs)
        let bled = log.isDirty && (log.blood != .none || log.color == .red)
        func add(_ id: String, _ level: HealthAlert.Level, _ title: String, _ body: String) {
            out.append(HealthAlert(id: "baby-\(id)-\(key)", level: level, title: title, body: body))
        }

        if signs.contains(.sleepy) {
            add("sleepy", .emergency, tr("Get emergency help now"), tr("A baby who is floppy, or very hard to wake for a feed, needs to be seen at once. Call your local emergency number."))
        }
        if signs.contains(.greenVomit) || signs.contains(.bloodyVomit) {
            add("vomit", .emergency, tr("Go to the emergency department"), tr("Green or bloody vomit in a baby can mean the gut is blocked or bleeding. Go now, and take a photo of the vomit if you can."))
        }
        if signs.contains(.cryingBouts) && (bled || !signs.isDisjoint(with: [.forcefulVomit, .swollenBelly])) {
            add("bouts", .emergency, tr("This needs emergency care"), tr("Sudden bouts of crying with the knees pulled up, together with blood, vomiting or a swollen belly, can mean one part of the bowel has slid into another. It's treatable, but it can't wait."))
        } else if signs.contains(.cryingBouts) {
            add("bouts", .urgent, tr("Watch these crying bouts closely"), tr("If the bouts keep coming back, or you see vomiting, blood or a swollen belly, go to the emergency department. Otherwise call your child's doctor today."))
        }
        if signs.contains(.swollenBelly) && !signs.contains(.cryingBouts) {
            let withMore = signs.contains(.forcefulVomit) || bled || signs.contains(.fever)
            add("belly", withMore ? .emergency : .urgent, tr("A hard, swollen belly needs a doctor"),
                withMore ? tr("Together with vomiting, blood or fever, this needs emergency care now.") : tr("Call your child's doctor now. If your baby also vomits, stops passing stool or gas, or seems ill, go to the emergency department."))
        }
        if signs.contains(.fever) {
            if months < 3 {
                add("fever", .emergency, tr("Fever under 3 months: get help now"), tr("At this age, 38 °C (100.4 °F) or more can be serious even when your baby seems well. Call your child's doctor right away or go to the emergency department. Don't give fever medicine first."))
            } else {
                add("fever", .urgent, tr("Call about the fever"), tr("Call your child's doctor, above all if the fever lasts more than a day, comes with diarrhea or vomiting, or your child drinks little."))
            }
        }
        if signs.contains(.dry) {
            add("dry", .urgent, tr("Your baby may be getting dehydrated"), tr("Call your child's doctor now and keep offering milk or oral rehydration solution in small sips. If your baby is hard to wake or won't drink, go to the emergency department."))
        }
        if signs.contains(.forcefulVomit) && !signs.contains(.greenVomit) {
            add("forceful", .urgent, tr("Forceful vomiting needs a call today"), tr("Vomit that shoots out after feeds, in a baby who is hungry again right away, should be checked the same day. It's most common at 2 to 8 weeks."))
        }
        if signs.contains(.feedingPoorly) {
            add("feeding", .urgent, tr("Feeding badly? Call today"), tr("Babies can get weak and dry quickly. Call your child's doctor today if your baby misses feeds or takes much less than usual."))
        }

        if log.isDirty && log.color.isPale {
            add("pale", .urgent, tr("Pale stool: call the doctor today"), tr("White, gray or clay-colored stool can mean bile isn't reaching the gut. In young babies this needs blood tests quickly, because early treatment works best. Keep the diaper or a photo to show."))
        }
        if signs.contains(.yellowSkin) {
            if days >= 14 || (log.isDirty && log.color.isPale) {
                add("yellow", .urgent, tr("Still yellow after 2 weeks"), tr("Ask your child's doctor for a bilirubin blood test now, also if your baby seems well. Pale stool or dark urine makes this more urgent."))
            } else {
                add("yellow", .urgent, tr("Have the yellow color checked"), tr("Newborn jaundice is common, but it should be checked. Call today, and go in at once if the yellow is spreading to the legs, or your baby is sleepy or feeding badly."))
            }
        }
        if bled {
            if log.blood == .streak && log.color != .red && months >= 3 {
                add("streak", .urgent, tr("Tell the doctor about the blood"), tr("A bright streak on hard stool is most often a small tear that heals. A doctor should still confirm it. Call sooner if it comes back or your child seems unwell."))
            } else {
                add("blood", .urgent, tr("Blood in the diaper: call now"), tr("Call your child's doctor right away. Common causes are a small tear or milk allergy, but some need quick treatment. Go to the emergency department if there is a lot, or your baby is pale, vomiting or in pain. Pink or orange powder in a wet diaper in the first week is usually concentrated urine."))
            }
        }
        if log.isDirty && log.color == .black && days >= 5 {
            add("black", .urgent, tr("Black stool after the first days"), tr("If your child doesn't take iron, black stool can mean bleeding. Call your child's doctor today."))
        }
        if log.stool == .pellets {
            if months < 1 {
                add("hard", .urgent, tr("Hard stool in a newborn"), tr("Real constipation is unusual in the first month. Call your child's doctor before trying anything at home."))
            } else {
                add("hard", .advice, tr("Your baby may be constipated"), tr("Try bicycle legs and a warm bath. See the constipation guide in Care for what fits this age. Don't use a laxative, suppository or enema unless your doctor says so."))
            }
        }
        return out
    }

    private static func patterns(_ data: AppData, _ baby: Baby, now: Date, calendar: Calendar) -> [HealthAlert] {
        var out: [HealthAlert] = []
        let today = Day.key(now, calendar)
        let logs = data.diaperLogs.filter { $0.date <= now }.sorted { $0.date < $1.date }
        let days = baby.days(at: now, calendar), months = baby.months(at: now, calendar)
        let born = now.timeIntervalSince(calendar.startOfDay(for: baby.birthDate)) / 3600

        // Only while diapers are being logged. A gap of more than a day more likely means logging stopped.
        if let last = logs.last(where: \.wet)?.date {
            let hours = now.timeIntervalSince(last) / 3600
            if hours >= (months < 6 ? 6 : 8) && hours < 24 && days >= 1 {
                out.append(HealthAlert(id: "baby-nowet-\(Int(last.timeIntervalSince1970))", level: .advice, title: tr("No wet diaper for \(Int(hours)) hours"),
                                       body: tr("If that's right, and not just not logged, offer a feed now and call your child's doctor. Few wet diapers can mean too little fluid.")))
            }
        }
        let watery = logs.filter { now.timeIntervalSince($0.date) < 86400 && $0.stool == .watery }.count
        if watery >= 3 {
            let young = months < 3
            out.append(HealthAlert(id: "baby-watery-\(today)", level: young ? .urgent : .advice, title: tr("\(watery) watery diapers in 24 hours"),
                                   body: young ? tr("Under 3 months, call your child's doctor today. Keep feeding as usual, and more often.")
                                       : tr("Keep breastfeeding or giving formula, and offer oral rehydration solution in small sips. Call your child's doctor if it lasts more than a day, or with fever, blood, vomiting or fewer wet diapers.")))
        }
        let stools = logs.filter(\.isDirty)
        if stools.isEmpty && !logs.isEmpty && born >= 48 && days < 7 {
            out.append(HealthAlert(id: "baby-firststool", level: .urgent, title: tr("No first stool yet?"),
                                   body: tr("A newborn should pass the first stool within 48 hours. If it hasn't come, call your baby's doctor or midwife now. If it came and just isn't logged, add it.")))
        } else if let last = stools.last, let latest = logs.last, now.timeIntervalSince(latest.date) < 2 * 86400 {
            let gap = Day.between(last.date, now, calendar)
            let breastfed = baby.milk == .breast && days >= 42 && months < 6
            if days < 56 && gap >= 3 && !breastfed {
                out.append(HealthAlert(id: "baby-gap-\(Int(last.date.timeIntervalSince1970))", level: .urgent, title: tr("\(gap) days without a stool"),
                                       body: tr("Under 8 weeks, talk to your midwife, nurse or doctor when there has been no stool for 2 to 3 days.")))
            } else if gap >= (breastfed ? 8 : 4) {
                out.append(HealthAlert(id: "baby-gap-\(Int(last.date.timeIntervalSince1970))", level: .advice, title: tr("\(gap) days without a stool"),
                                       body: breastfed ? tr("Some breastfed babies go a week between soft stools. Call your child's doctor if the belly is hard, the next stool is hard, or your baby feeds badly.")
                                           : tr("Look at the constipation guide in Care. Call your child's doctor if your child is in pain, vomits, or the belly is swollen.")))
            }
        }
        return out
    }
}
