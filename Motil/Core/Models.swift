import Foundation

// MARK: - Stool

/// Bristol Stool Form Scale, from separate hard lumps (1) to entirely liquid (7).
enum StoolForm: Int, Codable, CaseIterable, Identifiable {
    case hardLumps = 1, lumpy, cracked, smooth, softBlobs, mushy, liquid

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .hardLumps: return tr("Hard lumps")
        case .lumpy: return tr("Lumpy log")
        case .cracked: return tr("Cracked log")
        case .smooth: return tr("Smooth and soft")
        case .softBlobs: return tr("Soft blobs")
        case .mushy: return tr("Mushy")
        case .liquid: return tr("Fully liquid")
        }
    }

    var detail: String {
        switch self {
        case .hardLumps: return tr("Separate pellets, like nuts. Hard to pass.")
        case .lumpy: return tr("Log-shaped but lumpy.")
        case .cracked: return tr("Log-shaped with cracks on the surface.")
        case .smooth: return tr("Like a snake, smooth and soft.")
        case .softBlobs: return tr("Soft pieces with clear edges.")
        case .mushy: return tr("Fluffy pieces with ragged edges.")
        case .liquid: return tr("Watery, no solid pieces.")
        }
    }

    var meaning: String {
        switch self {
        case .hardLumps, .lumpy: return tr("Slow transit. This leans towards constipation.")
        case .cracked, .smooth: return tr("Typical, comfortable range.")
        case .softBlobs: return tr("On the loose side.")
        case .mushy, .liquid: return tr("Fast transit. This leans towards diarrhea.")
        }
    }

    var isHard: Bool { rawValue <= 2 }
    var isTypical: Bool { self == .cracked || self == .smooth }
    var isLoose: Bool { rawValue >= 6 }

    static func nearest(to value: Double) -> StoolForm {
        StoolForm(rawValue: Int(min(7, max(1, value)).rounded())) ?? .smooth
    }
}

enum StoolColor: String, Codable, CaseIterable, Identifiable {
    case brown, darkBrown, green, yellow, orange, red, black, pale

    var id: String { rawValue }

    var title: String {
        switch self {
        case .brown: return tr("Brown")
        case .darkBrown: return tr("Dark brown")
        case .green: return tr("Green")
        case .yellow: return tr("Yellow")
        case .orange: return tr("Orange")
        case .red: return tr("Red")
        case .black: return tr("Black")
        case .pale: return tr("Pale or clay")
        }
    }

    var meaning: String {
        switch self {
        case .brown, .darkBrown:
            return tr("Typical. Bile pigments turn brown as they travel through the gut.")
        case .green:
            return tr("Usually harmless: leafy greens, green coloring, iron, or food moving through quickly.")
        case .yellow:
            return tr("Can follow yellow foods or fast transit. Greasy, foul-smelling yellow stool can mean fat isn't being absorbed.")
        case .orange:
            return tr("Often from carrots, sweet potato or orange coloring.")
        case .red:
            return tr("Can come from beets, tomato or red coloring, but also from bleeding. Don't assume it is food or hemorrhoids.")
        case .black:
            return tr("Iron, bismuth and black licorice can do this. Black, sticky, tarry stool can be bleeding higher in the gut.")
        case .pale:
            return tr("Can mean too little bile is reaching the stool. Worth medical advice, especially if it repeats.")
        }
    }
}

enum Bleeding: String, Codable, CaseIterable, Identifiable {
    case none, onPaper, inBowl, mixedIn

    var id: String { rawValue }
    var title: String {
        switch self {
        case .none: return tr("None")
        case .onPaper: return tr("On paper")
        case .inBowl: return tr("In the bowl")
        case .mixedIn: return tr("Mixed in stool")
        }
    }
}

/// Symptoms that change how urgent something is.
enum WarningSign: String, Codable, CaseIterable, Identifiable {
    case fever, dizzy, severeBellyPain, vomiting, cannotPassGas

    var id: String { rawValue }
    var title: String {
        switch self {
        case .fever: return tr("Fever")
        case .dizzy: return tr("Dizzy or faint")
        case .severeBellyPain: return tr("Severe belly pain")
        case .vomiting: return tr("Vomiting")
        case .cannotPassGas: return tr("Can't pass gas")
        }
    }
}

/// Food parts that commonly survive digestion and can be recognised.
enum Residue: String, Codable, CaseIterable, Identifiable {
    case corn, popcorn, nuts, seeds, leafyGreens, tomatoSkin, pepperSkin, beans, grains, berrySeeds, mushrooms, carrot, fruitSkin

    var id: String { rawValue }
    var title: String {
        switch self {
        case .corn: return tr("Corn")
        case .popcorn: return tr("Popcorn hulls")
        case .nuts: return tr("Nut pieces")
        case .seeds: return tr("Seeds")
        case .leafyGreens: return tr("Leafy greens")
        case .tomatoSkin: return tr("Tomato skin")
        case .pepperSkin: return tr("Pepper skin")
        case .beans: return tr("Bean skins")
        case .grains: return tr("Whole grains")
        case .berrySeeds: return tr("Berry seeds")
        case .mushrooms: return tr("Mushroom")
        case .carrot: return tr("Carrot")
        case .fruitSkin: return tr("Fruit skin")
        }
    }

    var why: String {
        switch self {
        case .corn: return tr("The kernel's shell is cellulose, which people have no enzyme to break down.")
        case .popcorn: return tr("The hull is tough plant fiber. It can feel scratchy on the way out.")
        case .nuts: return tr("Pieces that aren't chewed finely keep their fiber walls and pass through whole.")
        case .seeds: return tr("Seed coats are built to survive digestion.")
        case .leafyGreens: return tr("Stems and leaves are mostly cellulose.")
        case .tomatoSkin, .pepperSkin, .fruitSkin: return tr("Skins are thin sheets of plant fiber that peel off and stay intact.")
        case .beans: return tr("The inside digests well, the skin often doesn't.")
        case .grains: return tr("The bran layer is insoluble fiber.")
        case .berrySeeds: return tr("Tiny seeds pass through unchanged.")
        case .mushrooms: return tr("Mushroom cell walls contain chitin, which digests poorly.")
        case .carrot: return tr("Raw, coarsely chewed pieces can pass through intact.")
        }
    }
}

struct HeartSummary: Codable, Equatable {
    var baseline: Double
    var peak: Double
    var average: Double
    var sampleCount: Int

    var rise: Double { baseline > 0 ? max(0, (peak - baseline) / baseline) : 0 }
}

struct StoolLog: Codable, Identifiable, Equatable {
    var id = UUID()
    /// When the session ended.
    var date: Date
    /// Seconds on the toilet. Nil when added by hand without a timer.
    var duration: TimeInterval?
    /// False when the person sat down but nothing came.
    var passed = true
    var form: StoolForm = .smooth
    var color: StoolColor = .brown
    /// 0 (none) to 10.
    var pain = 0
    /// 0 (effortless) to 10, as reported by the person.
    var effort = 0
    var bleeding: Bleeding = .none
    var warningSigns: [WarningSign] = []
    var residues: [Residue] = []
    var mucus = false
    var incomplete = false
    var urgent = false
    var note = ""
    var heart: HeartSummary?
    /// What the forecast said just before this was logged.
    var expectedForm: Double?

    var start: Date { date.addingTimeInterval(-(duration ?? 0)) }
    var minutes: Double? { duration.map { $0 / 60 } }
}

// MARK: - Food

struct FoodLog: Codable, Identifiable, Equatable {
    var id = UUID()
    var date: Date
    var foodID: String
    var servings: Double = 1
}

struct WaterLog: Codable, Identifiable, Equatable {
    var id = UUID()
    var date: Date
    var milliliters: Double
}

// MARK: - Care

/// A condition the person says a doctor told them they have. The app never adds one by itself.
struct UserCondition: Codable, Identifiable, Equatable {
    var id = UUID()
    /// Key into `ConditionLibrary`, or "other".
    var conditionID: String
    var customName: String?
    /// When it was added. Older versions asked when it started.
    var startDate: Date
    /// Only from older versions.
    var clinicianDate: Date?
    var resolvedDate: Date?

    var isActive: Bool { resolvedDate == nil }
}

struct ClockTime: Codable, Equatable, Hashable, Comparable {
    var hour: Int
    var minute: Int
    static func < (a: ClockTime, b: ClockTime) -> Bool { (a.hour, a.minute) < (b.hour, b.minute) }
    var key: String { String(format: "%02d:%02d", hour, minute) }
}

struct UserMedication: Codable, Identifiable, Equatable {
    var id = UUID()
    /// Key into `MedicationLibrary`, or "other".
    var medicationID: String
    var name: String
    /// Free text copied from the person's own label or prescription.
    var instructions: String = ""
    var times: [ClockTime] = []
    var startDate: Date
    /// Length of the course, if the label or prescriber gave one.
    var courseDays: Int?
    var stoppedDate: Date?

    var isActive: Bool { stoppedDate == nil }
}

struct DoseLog: Codable, Identifiable, Equatable {
    var id = UUID()
    var date: Date
    var medicationID: UUID
    /// Which scheduled time this covers. Nil for as-needed doses.
    var slot: String?
}

/// Saved by versions up to build 8. Nothing uses it now. It stays readable so older data still loads.
struct PlanTick: Codable, Equatable, Hashable {
    /// "yyyy-MM-dd"
    var day: String
    var taskID: String
}

/// A quick "nothing today" check-in so quiet days keep the streak alive.
struct CheckIn: Codable, Identifiable, Equatable {
    var id = UUID()
    var date: Date
    /// Made by opening the app, which counts for the streak but says nothing about the day's movements.
    var automatic: Bool?
}

// MARK: - Profile

enum FiberGroup: String, Codable, CaseIterable, Identifiable {
    /// `unspecified` only means the question hasn't been answered yet.
    case women, men, unspecified
    static let choices: [FiberGroup] = [.women, .men]
    var id: String { rawValue }
    var title: String {
        switch self {
        case .women: return tr("Female")
        case .men: return tr("Male")
        case .unspecified: return tr("Not set")
        }
    }
}

struct Profile: Codable, Equatable {
    var name = ""
    var age = 30
    var fiberGroup: FiberGroup = .unspecified
    var onboarded = false
    /// Minutes until the first gentle nudge.
    var nudgeMinutes = 5
    /// Minutes until the firm alert.
    var limitMinutes = 10
    /// Ring an alarm at the limit. Optional so data saved before this setting existed still loads.
    var limitAlarm: Bool?
    var waterGoal: Double = 2000
    var remindersOn = true
    var reminderTime = ClockTime(hour: 20, minute: 30)
    var healthOn = false

    /// Read sleep, steps, food and symptom data too, not only heart rate. Optional for the same reason as `limitAlarm`.
    var healthAll: Bool?

    /// People under 18 get child guidance: their own fiber goal, and earlier advice to call a doctor.
    var isMinor: Bool { age < 18 }
    static let ages = 3...110

    /// Grams a day by age and sex, from the US Dietary Guidelines table of daily goals.
    var fiberGoal: Double {
        let goals: (female: Double, male: Double)
        switch age {
        case ..<4: goals = (14, 14)
        case ..<9: goals = (17, 20)
        case ..<14: goals = (22, 25)
        case ..<19: goals = (25, 31)
        case ..<31: goals = (28, 34)
        case ..<51: goals = (25, 31)
        default: goals = (22, 28)
        }
        switch fiberGroup {
        case .women: return goals.female
        case .men: return goals.male
        case .unspecified: return ((goals.female + goals.male) / 2).rounded()
        }
    }

    /// A starting point in milliliters. Children need less: about 4 cups for toddlers, 5 up to age 8, then 7 to 8.
    var suggestedWater: Double {
        switch age {
        case ..<4: return 1000
        case ..<9: return 1250
        case ..<18: return 1750
        default: return 2000
        }
    }
}

struct ActiveSession: Codable, Equatable {
    var start: Date
}

/// Everything the app stores. Saved as one encrypted-at-rest JSON file on the device.
struct AppData: Codable, Equatable {
    var version = 1
    var profile = Profile()
    var stools: [StoolLog] = []
    var foods: [FoodLog] = []
    var water: [WaterLog] = []
    var customFoods: [Food] = []
    var conditions: [UserCondition] = []
    var medications: [UserMedication] = []
    var doses: [DoseLog] = []
    var planTicks: [PlanTick] = []
    var checkIns: [CheckIn] = []
    var activeSession: ActiveSession?
    var dismissedAlerts: [String] = []
    // Baby mode. Optional so data saved before it existed still loads.
    var baby: Baby?
    var diapers: [DiaperLog]?
    var feeds: [FeedLog]?
    var babyConditions: [UserCondition]?
    /// Which of the two this device shows.
    var babyMode: Bool?
    /// Every version of the terms this person accepted.
    var consents: [Consent]?
}

extension AppData {
    func food(_ id: String) -> Food? {
        FoodLibrary.byID[id] ?? customFoods.first { $0.id == id }
    }

    /// The first time the app is opened on a day keeps the streak going. True if that changed anything.
    mutating func countOpening(now: Date = Date(), calendar: Calendar = .app) -> Bool {
        guard profile.onboarded || baby != nil, !checkIns.contains(where: { calendar.isDate($0.date, inSameDayAs: now) }) else { return false }
        checkIns.append(CheckIn(date: now, automatic: true))
        return true
    }

    /// Whether the person entered something themselves on a day.
    func hasLogged(on day: Date, _ calendar: Calendar = .app) -> Bool {
        let own = checkIns.filter { $0.automatic != true }.map(\.date)
        return (stools.map(\.date) + foods.map(\.date) + doses.map(\.date) + own + diaperLogs.map(\.date) + feedLogs.map(\.date))
            .contains { calendar.isDate($0, inSameDayAs: day) }
    }

    var activeConditions: [UserCondition] { Self.listed(conditions) }
    var activeBabyConditions: [UserCondition] { Self.listed(babyCare) }

    /// The same condition switched on from two devices counts once.
    private static func listed(_ all: [UserCondition]) -> [UserCondition] {
        var seen = Set<String>()
        return all.filter { $0.isActive && seen.insert($0.conditionID + ($0.customName ?? "")).inserted }
    }

    func hasCondition(_ ids: String...) -> Bool { activeConditions.contains { ids.contains($0.conditionID) } }

    mutating func setCondition(_ id: String, _ isOn: Bool, at date: Date = Date()) {
        conditions.removeAll { $0.conditionID == id }
        if isOn { conditions.append(UserCondition(conditionID: id, startDate: date)) }
    }

    mutating func setBabyCondition(_ id: String, _ isOn: Bool, at date: Date = Date()) {
        let same = BabyLibrary.versions(of: id)
        babyCare.removeAll { same.contains($0.conditionID) }
        if isOn { babyCare.append(UserCondition(conditionID: id, startDate: date)) }
    }

    /// What to look out for on the food pages, from the conditions the person switched on.
    var watchedTraits: Set<FoodTrait> {
        var out = Set<FoodTrait>()
        if hasCondition("lactose") { out.insert(.lactose) }
        if hasCondition("celiac") { out.insert(.gluten) }
        if hasCondition("ibs-c", "ibs-d", "ibs-m") { out.insert(.fodmap) }
        return out
    }

    var activeMedications: [UserMedication] { medications.filter(\.isActive) }
}
