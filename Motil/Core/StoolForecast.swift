import Foundation

/// Estimates what the next stool may look like from recent food, water and medicine.
///
/// This is a transparent rule-based estimate, not a medical prediction. Transit timing and the
/// link between transit and stool form come from published studies (see `Sources`). The size of
/// each food's pull is the app's own conservative setting, and the person's own logs outweigh it.
struct StoolForecast: Equatable {
    enum Confidence: String { case low = "Low", medium = "Medium", good = "Good"
        var title: String { tr(key: rawValue) }
    }
    enum Likelihood: String { case likely = "Likely", possible = "Possible"
        var title: String { tr(key: rawValue) }
    }

    struct ColorGuess: Equatable, Identifiable {
        var color: StoolColor
        var likelihood: Likelihood
        var reason: String
        var id: String { color.rawValue }
    }
    struct ResidueGuess: Equatable, Identifiable {
        var residue: Residue
        var likelihood: Likelihood
        var reason: String
        var id: String { residue.rawValue }
    }
    struct Driver: Equatable, Identifiable {
        var text: String
        /// Bristol steps. Negative is firmer, positive is looser.
        var effect: Double
        var id: String { text }
    }

    var expected: Double
    var low: Double
    var high: Double
    var colors: [ColorGuess]
    var residues: [ResidueGuess]
    var drivers: [Driver]
    var confidence: Confidence
    var transitHours: Double
    var transitIsPersonal: Bool

    var form: StoolForm { .nearest(to: expected) }

    var headline: String {
        switch expected {
        case ..<2.5: return tr("Likely firm")
        case ..<3.5: return tr("Slightly firm")
        case ..<4.6: return tr("Likely well formed")
        case ..<5.6: return tr("A little soft")
        default: return tr("Likely loose")
        }
    }
}

enum Forecaster {
    /// Typical whole-gut transit in healthy adults, from the PREDICT 1 blue-dye study.
    static let typicalTransit = 28.7

    static func forecast(_ data: AppData, now: Date = Date(), calendar: Calendar = .app) -> StoolForecast {
        let personal = personalTransit(data)
        let transit = personal ?? typicalTransit
        var drivers: [StoolForecast.Driver] = []

        // 1. Start from the person's own recent pattern.
        let recent = data.movements.filter { $0.date <= now }.suffix(10).map { Double($0.form.rawValue) }
        let prior = usualForm(data)
        let base: Double
        if let median = recent.median {
            let trust = min(1, Double(recent.count) / 5)
            base = median * trust + prior * (1 - trust)
        } else {
            base = prior
        }

        // 2. Food that should be arriving about now, and food that acts quickly.
        var pulls: [String: Double] = [:]
        for entry in data.foods {
            guard let food = data.food(entry.foodID) else { continue }
            let hours = now.timeIntervalSince(entry.date) / 3600
            guard hours >= 0, hours <= 120 else { continue }
            let arriving = food.pull * arrival(hours, transit)
            let quick = quickPull(food, hours: hours, data: data)
            let total = (arriving + quick) * min(3, entry.servings)
            if total != 0 {
                // Says why, when it's one of the things the person switched on.
                let reason = sensitivity(food, hours: hours, data: data) > 0 ? food.traits.first { data.watchedTraits.contains($0) } : nil
                pulls[reason.map { "\(food.name) · \($0.title.lowercased())" } ?? food.name, default: 0] += total
            }
        }
        var shift = 0.0
        for (name, value) in pulls {
            let capped = max(-1, min(1, value))
            shift += capped
            if abs(capped) >= 0.1 { drivers.append(.init(text: name, effect: capped)) }
        }
        shift = max(-1.5, min(1.5, shift))

        // 3. Fiber and water over the last three days, only when they were actually tracked.
        let days = (0..<3).map { Day.adding(-$0, to: now, calendar) }
        let foodDays = days.filter { d in data.foods.contains { calendar.isDate($0.date, inSameDayAs: d) } }
        let waterDays = days.filter { d in data.water.contains { calendar.isDate($0.date, inSameDayAs: d) } }
        let goal = data.profile.fiberGoal
        var goodFiber = false
        // Today is still in progress, so only finished days count as "low".
        let finishedFood = foodDays.filter { !calendar.isDate($0, inSameDayAs: now) }
        if let fiber = finishedFood.map({ data.fiber(on: $0, calendar) }).mean {
            if fiber < goal * 0.5 {
                shift -= 0.4
                drivers.append(.init(text: tr("Low fiber recently"), effect: -0.4))
            } else if fiber >= goal * 0.9 {
                goodFiber = true
            }
        }
        let finishedWater = waterDays.filter { !calendar.isDate($0, inSameDayAs: now) }
        if let water = finishedWater.map({ data.waterTotal(on: $0, calendar) }).mean, water < data.profile.waterGoal * 0.5 {
            shift -= 0.3
            drivers.append(.init(text: tr("Low water recently"), effect: -0.3))
        }

        // 4. Medicines that are known to change stool form.
        let medicines = data.medicineInfo(before: now, hours: 48)
        for m in medicines where m.pull != 0 {
            shift += m.pull
            drivers.append(.init(text: m.name, effect: m.pull))
        }

        var expected = base + shift
        if goodFiber {
            let toward = (4 - expected) * 0.25
            expected += toward
            if abs(toward) >= 0.1 { drivers.append(.init(text: tr("Good fiber intake"), effect: toward)) }
        }
        expected = min(7, max(1, expected))

        // 5. How sure can this be?
        let confidence: StoolForecast.Confidence
        if recent.count >= 10 && foodDays.count >= 3 { confidence = .good }
        else if recent.count >= 4 && foodDays.count >= 2 { confidence = .medium }
        else { confidence = .low }
        let spread = confidence == .good ? 0.8 : (confidence == .medium ? 1.2 : 1.6)

        return StoolForecast(
            expected: expected,
            low: max(1, expected - spread), high: min(7, expected + spread),
            colors: colors(data, now: now, transit: transit, expected: expected, medicines: medicines),
            residues: residues(data, now: now, transit: transit),
            drivers: drivers.sorted { (abs($0.effect), $1.text) > (abs($1.effect), $0.text) },
            confidence: confidence, transitHours: transit, transitIsPersonal: personal != nil)
    }

    /// How strongly something eaten `hours` ago is expected to be arriving now (0...1).
    /// Peaks at the transit time, with a wide spread because transit varies a lot.
    static func arrival(_ hours: Double, _ transit: Double) -> Double {
        guard hours > 0, transit > 0 else { return 0 }
        let z = log(hours / transit) / 0.6
        return exp(-0.5 * z * z)
    }

    /// Median time from eating a marker food to seeing it. Only unambiguous pairs are used.
    static func personalTransit(_ data: AppData) -> Double? {
        var samples: [Double] = []
        for stool in data.movements {
            for residue in stool.residues {
                let candidates = data.foods.filter {
                    let h = stool.date.timeIntervalSince($0.date) / 3600
                    return h >= 6 && h <= 120 && data.food($0.foodID)?.residue == residue
                }
                guard candidates.count == 1, let meal = candidates.first else { continue }
                // Count only the first sighting of that meal.
                let seenBefore = data.movements.contains {
                    $0.date > meal.date && $0.date < stool.date && $0.residues.contains(residue)
                }
                if !seenBefore { samples.append(stool.date.timeIntervalSince(meal.date) / 3600) }
            }
        }
        guard samples.count >= 2 else { return nil }
        return Array(samples.suffix(7)).median
    }

    /// Where to start while there are few logs.
    private static func usualForm(_ data: AppData) -> Double {
        if data.hasCondition("constipation", "ibs-c") { return 2.7 }
        if data.hasCondition("ibs-d", "gastroenteritis") { return 5.5 }
        return 4
    }

    /// Lactose, gluten and FODMAPs only count for people who switched on a condition that reacts to them.
    private static func sensitivity(_ food: Food, hours: Double, data: AppData) -> Double {
        var pull = 0.0
        if food.traits.contains(.lactose), hours <= 24, data.hasCondition("lactose") { pull += 0.9 }
        if food.traits.contains(.gluten), hours <= 72, data.hasCondition("celiac") { pull += 0.6 }
        if food.traits.contains(.fodmap), hours <= 36, data.hasCondition("ibs-d", "ibs-m") { pull += 0.4 }
        return pull
    }

    /// Things that act within hours rather than waiting a full transit.
    private static func quickPull(_ food: Food, hours: Double, data: AppData) -> Double {
        var pull = sensitivity(food, hours: hours, data: data)
        for trait in food.traits {
            switch trait {
            case .caffeine where hours <= 6: pull += 0.15
            case .alcohol where hours <= 24: pull += 0.3
            case .spicy where hours <= 24: pull += 0.25
            case .fatty where hours <= 24: pull += 0.1
            case .sweetener where hours <= 24: pull += 0.6
            default: break
            }
        }
        return pull
    }

    private static func ago(_ hours: Double) -> String {
        hours < 1.5 ? tr("about an hour ago") : (hours < 36 ? tr("\(Int(hours.rounded())) hours ago") : tr("\(Int((hours / 24).rounded())) days ago"))
    }

    private static func colors(_ data: AppData, now: Date, transit: Double, expected: Double,
                               medicines: [MedicationInfo]) -> [StoolForecast.ColorGuess] {
        var best: [StoolColor: (Double, String)] = [:]
        for entry in data.foods {
            guard let food = data.food(entry.foodID), let color = food.color else { continue }
            let hours = now.timeIntervalSince(entry.date) / 3600
            let score = arrival(hours, transit) * min(1.5, entry.servings)
            if score > 0.35, score > (best[color]?.0 ?? 0) { best[color] = (score, "\(food.name), \(ago(hours))") }
        }
        for m in medicines { if let color = m.color { best[color] = (1.2, tr("\(m.name) can do this")) } }
        var guesses = best.map { StoolForecast.ColorGuess(color: $0.key, likelihood: $0.value.0 > 1 ? .likely : .possible, reason: $0.value.1) }
            .sorted { ($0.likelihood == .likely ? 0 : 1, $0.id) < ($1.likelihood == .likely ? 0 : 1, $1.id) }
        if expected >= 5.6, best[.green] == nil {
            guesses.append(.init(color: .green, likelihood: .possible, reason: tr("Fast transit leaves bile less time to turn brown")))
        }
        if !guesses.contains(where: { $0.likelihood == .likely && $0.color == .black }) {
            guesses.insert(.init(color: .brown, likelihood: .likely, reason: tr("The usual color")), at: 0)
        }
        return guesses
    }

    private static func residues(_ data: AppData, now: Date, transit: Double) -> [StoolForecast.ResidueGuess] {
        var best: [Residue: (Double, String)] = [:]
        for entry in data.foods {
            guard let food = data.food(entry.foodID), let residue = food.residue else { continue }
            let hours = now.timeIntervalSince(entry.date) / 3600
            // Already seen since eating it? Then the bulk has probably passed.
            let seen = data.movements.contains { $0.date > entry.date && $0.date <= now && $0.residues.contains(residue) }
            let score = arrival(hours, transit) * (seen ? 0.5 : 1)
            if score > 0.25, score > (best[residue]?.0 ?? 0) { best[residue] = (score, "\(food.name), \(ago(hours))") }
        }
        let obvious: Set<Residue> = [.corn, .popcorn, .seeds, .nuts, .berrySeeds]
        return best.map { r, v in
            StoolForecast.ResidueGuess(residue: r, likelihood: v.0 > 0.6 && obvious.contains(r) ? .likely : .possible, reason: v.1)
        }
        .sorted { ($0.likelihood == .likely ? 0 : 1, $0.id) < ($1.likelihood == .likely ? 0 : 1, $1.id) }
    }
}
