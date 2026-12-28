import Foundation

/// The parts food passes, in order.
enum GutPart: String, CaseIterable, Identifiable {
    case gullet, stomach, duodenum, jejunum, ileum, ascending, transverse, descending, sigmoid, rectum
    var id: String { rawValue }

    var title: String {
        switch self {
        case .gullet: return tr("Food pipe")
        case .stomach: return tr("Stomach")
        case .duodenum: return tr("Small intestine, first part")
        case .jejunum: return tr("Small intestine, middle")
        case .ileum: return tr("Small intestine, last part")
        case .ascending: return tr("Colon, going up")
        case .transverse: return tr("Colon, across")
        case .descending: return tr("Colon, going down")
        case .sigmoid: return tr("Last bend of the colon")
        case .rectum: return tr("Rectum")
        }
    }

    /// Short enough for a label on the picture.
    var label: String {
        switch self {
        case .gullet, .stomach, .rectum: return title
        case .duodenum, .jejunum, .ileum: return tr("Small intestine")
        case .ascending, .transverse, .descending, .sigmoid: return tr("Colon")
        }
    }

    /// Typical length in an adult, in centimeters. Food is mixed in the stomach rather than carried along, so that one doesn't count.
    var length: Double {
        switch self {
        case .gullet, .duodenum: return 25
        case .stomach: return 0
        case .jejunum: return 200
        case .ileum: return 300
        case .ascending: return 20
        case .transverse: return 50
        case .descending: return 25
        case .sigmoid: return 40
        case .rectum: return 15
        }
    }
    static let wholeLength = allCases.map(\.length).reduce(0, +)

    var isColon: Bool { [.ascending, .transverse, .descending, .sigmoid, .rectum].contains(self) }
    var order: Int { Self.allCases.firstIndex(of: self) ?? 0 }
}

/// What was eaten or drunk at one time.
struct Meal: Identifiable, Equatable {
    enum Kind: Equatable { case solid, fatty, drink, breastMilk, formula, babyFood }
    var id: UUID
    var date: Date
    var names: [String]
    var nutrients: [Nutrient]
    var kind: Kind

    var title: String { names.prefix(3).joined(separator: Language.isArabic ? "، " : ", ") }
}

/// Where a meal should be by now. Built from published passage times, not measured in the body.
struct Journey: Identifiable, Equatable {
    struct Stop: Equatable, Identifiable {
        var part: GutPart
        /// Hours after eating.
        var start: Double
        var end: Double
        var id: String { part.id }
    }
    struct Place: Equatable {
        var part: GutPart
        /// 0 where the part begins, 1 where it ends.
        var progress: Double
        /// Past the usual time, and no stool logged since.
        var isWaiting = false
        var isOut = false
    }

    var meal: Meal
    var stops: [Stop]
    /// When it left the body, if a stool was logged once it was near the end.
    var left: Date?
    var id: UUID { meal.id }
    var total: Double { stops.last?.end ?? 0 }

    func hours(at now: Date) -> Double { max(0, now.timeIntervalSince(meal.date) / 3600) }

    func place(at now: Date = Date()) -> Place {
        if let left, left <= now { return Place(part: .rectum, progress: 1, isOut: true) }
        let hours = hours(at: now)
        for stop in stops where hours < stop.end {
            return Place(part: stop.part, progress: (hours - stop.start) / max(stop.end - stop.start, 0.001))
        }
        return Place(part: .rectum, progress: 1, isWaiting: true)
    }

    // MARK: Following it live

    /// How far along, counted in parts: 2.5 is halfway through the third one.
    func way(at now: Date) -> Double {
        let place = place(at: now)
        guard !place.isWaiting, !place.isOut, let i = stops.firstIndex(where: { $0.part == place.part }) else { return Double(stops.count) }
        return Double(i) + place.progress
    }

    func place(way: Double) -> Place {
        guard !stops.isEmpty else { return Place(part: .gullet, progress: 0) }
        let i = min(max(0, Int(way)), stops.count - 1)
        return Place(part: stops[i].part, progress: min(1, max(0, way - Double(i))))
    }

    /// Centimeters behind it so far, in an adult of typical size.
    func distance(at now: Date) -> Double {
        let place = place(at: now)
        return stops.filter { $0.part.order < place.part.order }.map(\.part.length).reduce(0, +) + place.part.length * place.progress
    }

    /// Centimeters a minute. Zero while it's being mixed in the stomach or waiting to leave.
    func speed(at now: Date) -> Double {
        let place = place(at: now)
        guard !place.isWaiting, !place.isOut, let stop = stops.first(where: { $0.part == place.part }) else { return 0 }
        return place.part.length / max((stop.end - stop.start) * 60, 0.01)
    }

    func date(of stop: Stop) -> Date { meal.date.addingTimeInterval(stop.start * 3600) }

    /// The next part and when it's due there.
    func next(after now: Date = Date()) -> (part: GutPart, date: Date)? {
        let place = place(at: now)
        guard !place.isOut, !place.isWaiting, let i = stops.firstIndex(where: { $0.part == place.part }), i + 1 < stops.count else { return nil }
        return (stops[i + 1].part, date(of: stops[i + 1]))
    }
}

/// Plays hours of travel in a few seconds.
struct Replay: Equatable {
    var start: Date
    var from = 0.0
    /// Counted in parts, like `Journey.way`.
    var to: Double
    var seconds: Double

    /// Nil once it's over.
    func way(at now: Date) -> Double? {
        let t = now.timeIntervalSince(start) / max(seconds, 0.01)
        guard t < 1 else { return nil }
        let eased = max(0, t) * max(0, t) * (3 - 2 * max(0, t))
        return from + (to - from) * eased
    }
}

enum Digestion {
    /// Things eaten within this time of each other count as one meal.
    static let sameMeal: TimeInterval = 45 * 60

    // MARK: Passage times

    /// Hours in each part. Healthy adults: 2 to 5 in the stomach, 2 to 6 in the small intestine, 10 to 59 in the colon.
    /// `total` is the person's own passage time when the app knows it. How the colon's time is split is the app's own setting.
    static func stops(_ kind: Meal.Kind, total: Double) -> [Journey.Stop] {
        let total = max(4, total)
        var stomach: Double
        switch kind {
        case .solid: stomach = 3.5
        case .fatty: stomach = 4.5
        case .drink: stomach = 1
        case .breastMilk: stomach = 1.5 // about half is gone after 47 minutes
        case .formula: stomach = 2.25 // about half is gone after 65 minutes
        case .babyFood: stomach = 3
        }
        var small = 4.0
        let shrink = min(1, total * 0.55 / (stomach + small)) // A quick gut is quick everywhere.
        stomach *= shrink; small *= shrink
        let colon = total - stomach - small - 0.02
        let lengths: [(GutPart, Double)] = [
            (.gullet, 0.02), (.stomach, stomach), (.duodenum, small * 0.1), (.jejunum, small * 0.5), (.ileum, small * 0.4),
            (.ascending, colon * 0.3), (.transverse, colon * 0.3), (.descending, colon * 0.2), (.sigmoid, colon * 0.12), (.rectum, colon * 0.08),
        ]
        var at = 0.0
        return lengths.map { part, hours in defer { at += hours }; return Journey.Stop(part: part, start: at, end: at + hours) }
    }

    /// Hours from feed to diaper. From a small study that timed it at 17 and 113 days, so it's a rough guide.
    static func babyTransit(days: Int, milk: Milk) -> Double {
        func line(_ points: [(Double, Double)]) -> Double {
            let day = Double(days)
            guard let first = points.first, let last = points.last else { return 20 }
            if day <= first.0 { return first.1 }
            for (a, b) in zip(points, points.dropFirst()) where day <= b.0 { return a.1 + (b.1 - a.1) * (day - a.0) / (b.0 - a.0) }
            return last.1
        }
        let breast = line([(17, 6.8), (113, 21.8), (365, 24)]), formula = line([(17, 13.8), (113, 17.4), (365, 24)])
        switch milk {
        case .breast: return breast
        case .both: return (breast + formula) / 2
        default: return formula
        }
    }

    // MARK: Meals

    static func meals(_ data: AppData) -> [Meal] {
        var out: [Meal] = []
        for entry in data.foods.sorted(by: { $0.date < $1.date }) {
            guard let food = data.food(entry.foodID) else { continue }
            let nutrients = nutrients(in: food)
            if let last = out.last, entry.date.timeIntervalSince(last.date) <= sameMeal {
                if !last.names.contains(food.name) { out[out.count - 1].names.append(food.name) }
                out[out.count - 1].nutrients = Nutrient.allCases.filter { last.nutrients.contains($0) || nutrients.contains($0) }
                out[out.count - 1].kind = slower(last.kind, kind(of: food))
            } else {
                out.append(Meal(id: entry.id, date: entry.date, names: [food.name], nutrients: nutrients, kind: kind(of: food)))
            }
        }
        return out
    }

    static func feeds(_ data: AppData) -> [Meal] {
        data.feedLogs.filter { !$0.isRunning }.sorted { $0.date < $1.date }.map { feed in
            var kind = Meal.Kind.drink, nutrients: [Nutrient] = [.water], name = feed.kind.title
            switch feed.kind {
            case .breast: kind = .breastMilk; nutrients = [.milkSugar, .protein, .fat, .vitamins, .water]
            case .bottle:
                // A bottle can hold either milk, so it follows what the baby mainly gets.
                kind = data.baby?.milk == .breast ? .breastMilk : .formula; nutrients = [.milkSugar, .protein, .fat, .vitamins, .water]
            case .solids: kind = .babyFood; nutrients = [.carbs, .protein, .vitamins, .water, .fiber]; if !feed.what.isEmpty { name = feed.what }
            case .water: break
            }
            return Meal(id: feed.id, date: feed.date, names: [name], nutrients: nutrients, kind: kind)
        }
    }

    /// Everything still inside, newest first.
    static func journeys(_ data: AppData, baby: Bool, now: Date = Date()) -> [Journey] {
        let total: (Meal) -> Double, stools: [Date]
        if baby {
            let child = data.baby
            total = { meal in babyTransit(days: child?.days(at: meal.date) ?? 100, milk: child?.milk ?? .both) }
            stools = data.diaperLogs.filter(\.isDirty).map(\.date)
        } else {
            let usual = Forecaster.personalTransit(data) ?? Forecaster.typicalTransit
            total = { _ in usual }
            stools = data.movements.map(\.date)
        }
        return (baby ? feeds(data) : meals(data)).filter { $0.date <= now && now.timeIntervalSince($0.date) < 5 * 86400 }.map { meal in
            let stops = stops(meal.kind, total: total(meal))
            // Stool only takes along what had already reached the last bend.
            let ready = meal.date.addingTimeInterval((stops.first { $0.part == .sigmoid }?.start ?? 0) * 3600)
            return Journey(meal: meal, stops: stops, left: stools.filter { $0 >= ready && $0 <= now }.min())
        }
        .filter { $0.left == nil }
        .sorted { $0.meal.date > $1.meal.date }
    }

    static func kind(of food: Food) -> Meal.Kind {
        if food.group == .drinks || food.id == "milk" { return .drink }
        return food.traits.contains(.fatty) || food.id == "avocado" || food.group == .nutsSeeds && food.id != "popcorn" ? .fatty : .solid
    }

    private static func slower(_ a: Meal.Kind, _ b: Meal.Kind) -> Meal.Kind {
        for kind in [Meal.Kind.fatty, .solid] where a == kind || b == kind { return kind }
        return a
    }

    /// What a food mainly brings. Typical for its group, not a label.
    static func nutrients(in food: Food) -> [Nutrient] {
        var out: Set<Nutrient> = [.water]
        switch food.id {
        case "avocado": out.formUnion([.fat, .vitamins])
        case "popcorn": out.formUnion([.carbs])
        case "coffee", "tea": break
        case "energy", "cranberry", "licorice", "redcolor", "greencolor": out.formUnion([.carbs])
        case "sugarfree", "alcohol": break
        default:
            switch food.group {
            case .vegetables, .fruit: out.formUnion([.carbs, .vitamins])
            case .grains: out.formUnion([.carbs, .protein, .vitamins])
            case .legumes: out.formUnion([.carbs, .protein, .vitamins])
            case .nutsSeeds: out.formUnion([.protein, .fat, .vitamins])
            case .protein, .dairy: out.formUnion([.protein, .fat, .vitamins])
            case .treats: out.formUnion([.carbs, .protein, .fat])
            case .drinks: break
            case .custom: out.formUnion([.carbs, .protein, .vitamins])
            }
        }
        if food.fiber >= 1 { out.insert(.fiber) }
        if food.traits.contains(.fatty) { out.insert(.fat) }
        if food.traits.contains(.lactose) { out.insert(.milkSugar) }
        if food.traits.contains(.caffeine) || food.id == "tea" { out.insert(.caffeine) }
        return Nutrient.allCases.filter(out.contains)
    }

    // MARK: What is happening

    static func happening(_ place: Journey.Place, to kind: Meal.Kind) -> String {
        if place.isOut { return tr("It has left the body.") }
        if place.isWaiting { return tr("By the usual timing it's ready to come out. It leaves this list when you log the next stool.") }
        switch place.part {
        case .gullet: return tr("Waves of muscle are carrying it down to the stomach. That takes seconds.")
        case .stomach:
            switch kind {
            case .fatty: return tr("Acid and churning turn it into a thick liquid. Fat slows this down, so it stays longer.")
            case .drink: return tr("Drinks need little work, so they leave the stomach quickly.")
            case .breastMilk: return tr("The milk thickens and leaves bit by bit. Breast milk usually leaves faster than formula.")
            case .formula: return tr("The milk thickens and leaves bit by bit. Formula usually stays a little longer than breast milk.")
            default: return tr("Acid and churning turn it into a thick liquid, and protein starts to break down. It leaves a little at a time.")
            }
        case .duodenum: return tr("Bile from the liver and juice from the pancreas pour in. They split fat, protein and starch into pieces small enough to absorb.")
        case .jejunum: return tr("Millions of tiny folds called villi take in sugars, amino acids and fat. Most nutrients leave the gut here.")
        case .ileum: return tr("The last stretch picks up what's left, above all vitamin B12, and sends bile back to be used again.")
        case .ascending: return tr("What's left is still liquid. Water goes back into the blood, and bacteria start on the fiber.")
        case .transverse: return tr("Bacteria ferment fiber and make fatty acids that feed the lining of the colon. Stool begins to form.")
        case .descending: return tr("More water is taken back, and the stool gets firmer.")
        case .sigmoid: return tr("Finished stool is stored here until there's enough to pass.")
        case .rectum: return tr("It's at the exit. When this wall stretches, it gives the urge to go.")
        }
    }

    static let sources = ["regions", "digestion", "absorption", "fatroute", "colonfiber", "caffeineuptake", "transit", "smalllength", "colonlength"]
    static let babySources = ["babypassage", "milkemptying", "digestion", "absorption", "fatroute"]
}

/// What food brings, and where the body sends it.
enum Nutrient: String, CaseIterable, Identifiable {
    case carbs, milkSugar, protein, fat, vitamins, caffeine, water, fiber
    var id: String { rawValue }

    enum Route { case liver, lymph, blood }
    enum Phase: Equatable { case later, preparing, moving(Route), absorbed, staying }

    var title: String {
        switch self {
        case .carbs: return tr("Starch and sugar")
        case .milkSugar: return tr("Milk sugar (lactose)")
        case .protein: return tr("Protein")
        case .fat: return tr("Fat")
        case .vitamins: return tr("Vitamins and minerals")
        case .caffeine: return tr("Caffeine")
        case .water: return tr("Water")
        case .fiber: return tr("Fiber")
        }
    }

    func phase(in part: GutPart) -> Phase {
        switch self {
        case .carbs, .milkSugar, .fat:
            switch part {
            case .gullet, .stomach: return .later
            case .duodenum: return .preparing
            case .jejunum, .ileum: return .moving(self == .fat ? .lymph : .liver)
            default: return .absorbed
            }
        case .protein:
            switch part {
            case .gullet: return .later
            case .stomach, .duodenum: return .preparing
            case .jejunum, .ileum: return .moving(.liver)
            default: return .absorbed
            }
        case .vitamins:
            switch part {
            case .gullet, .stomach: return .later
            case .duodenum, .jejunum, .ileum: return .moving(.liver)
            default: return .absorbed
            }
        case .caffeine:
            switch part {
            case .gullet: return .later
            case .stomach, .duodenum: return .moving(.blood)
            default: return .absorbed
            }
        case .water:
            switch part {
            case .gullet, .stomach: return .later
            case .sigmoid, .rectum: return .absorbed
            default: return .moving(.blood)
            }
        case .fiber: return .staying
        }
    }

    /// Where it's heading right now, in a few words.
    func heading(in part: GutPart) -> String {
        switch phase(in: part) {
        case .later: return tr("Later")
        case .preparing: return tr("Being broken down")
        case .moving(.liver): return tr("To the liver")
        case .moving(.lymph): return tr("Through the lymph")
        case .moving(.blood): return self == .caffeine ? tr("To the brain") : tr("Into the blood")
        case .absorbed: return tr("Absorbed")
        case .staying: return part.isColon ? tr("Feeding the colon") : tr("Stays in the gut")
        }
    }

    func detail(in part: GutPart) -> String {
        let phase = phase(in: part)
        switch self {
        case .carbs:
            switch phase {
            case .later: return tr("It's absorbed in the small intestine, once it has been split into sugar.")
            case .preparing: return tr("Enzymes are splitting it into simple sugar.")
            case .absorbed: return tr("The liver kept some and sent the rest to the muscles and brain as fuel.")
            default: return tr("Sugar crosses into the blood and goes to the liver first, then to the muscles and brain.")
            }
        case .milkSugar:
            switch phase {
            case .later: return tr("It waits for lactase, an enzyme on the wall of the small intestine.")
            case .preparing: return tr("Lactase starts to split it into two simple sugars.")
            case .absorbed: return tr("Usually absorbed by now. With lactose intolerance, part of it reaches the colon and causes gas and loose stool.")
            default: return tr("Lactase splits it, and the sugars go to the liver. With lactose intolerance, part of it moves on to the colon instead.")
            }
        case .protein:
            switch phase {
            case .later: return tr("Stomach acid starts on it next.")
            case .preparing: return part == .stomach ? tr("Acid unfolds it so that enzymes can start cutting.") : tr("Enzymes are cutting it into amino acids.")
            case .absorbed: return tr("The body uses the amino acids to build and repair muscle, skin and other tissue.")
            default: return tr("Amino acids go to the liver, then on to muscle, skin and other tissue to build and repair.")
            }
        case .fat:
            switch phase {
            case .later: return tr("It waits for bile, which breaks it into tiny drops.")
            case .preparing: return tr("Bile is breaking it into tiny drops that enzymes can reach.")
            case .absorbed: return tr("It joined the blood and is burned as fuel or stored.")
            default: return tr("It takes its own road: through the lymph vessels, up past the heart, and into the blood near the left shoulder.")
            }
        case .vitamins:
            switch part {
            case .gullet, .stomach: return tr("Each one has its own spot in the small intestine where it's taken in.")
            case .duodenum: return tr("Iron is mostly taken in here. It's used to make red blood cells.")
            case .jejunum: return tr("Folate and most other vitamins are taken in here and pass through the liver.")
            case .ileum: return tr("Vitamin B12 is taken in here, and the liver keeps a store of it.")
            default: return tr("What the body needed has been taken in. The kidneys clear much of what's extra.")
            }
        case .caffeine:
            switch phase {
            case .later, .moving: return tr("It's quick: nearly all of it is in the blood within 45 minutes, and it reaches the brain.")
            default: return tr("Already in the blood. The liver breaks it down over the next hours.")
            }
        case .water:
            switch part {
            case .gullet, .stomach: return tr("It passes through quickly. Most is absorbed in the small intestine.")
            case .duodenum, .jejunum, .ileum: return tr("Around 90% of the water is absorbed along the small intestine.")
            case .sigmoid, .rectum: return tr("Back in the blood. The little that's left keeps the stool soft.")
            default: return tr("The colon is taking back what's left. That's what makes stool firm.")
            }
        case .fiber:
            switch part {
            case .ascending, .transverse: return tr("Bacteria turn part of it into fatty acids, the main fuel of the cells that line the colon.")
            case .descending, .sigmoid, .rectum: return tr("What's left holds water and gives the stool its bulk and shape.")
            default: return tr("The body can't digest it, so it travels on to the colon whole.")
            }
        }
    }
}
