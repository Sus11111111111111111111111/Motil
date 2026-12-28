import Foundation

struct HealthAlert: Equatable, Identifiable {
    enum Level: Int, Comparable {
        case advice, urgent, emergency
        static func < (a: Level, b: Level) -> Bool { a.rawValue < b.rawValue }
    }
    var id: String
    var level: Level
    var title: String
    var body: String
}

/// Red-flag rules, following NIDDK and Mayo Clinic "when to see a doctor" guidance.
/// They lean cautious: they tell people to get checked, never what they have.
enum AlertEngine {
    static func alerts(_ data: AppData, now: Date = Date(), calendar: Calendar = .app) -> [HealthAlert] {
        var out: [HealthAlert] = []
        for log in data.stools where now.timeIntervalSince(log.date) < 3 * 86400 && log.date <= now {
            out += alerts(for: log, data: data)
        }
        out += patterns(data, now: now, calendar: calendar)
        // Keep only the newest alert of each kind.
        var seen = Set<String>()
        return out.sorted { $0.level > $1.level }
            .filter { !data.dismissedAlerts.contains($0.id) }
            .filter { seen.insert($0.title).inserted }
    }

    static func alerts(for log: StoolLog, data: AppData) -> [HealthAlert] {
        var out: [HealthAlert] = []
        let key = log.id.uuidString
        let blackCauses = data.hadColorFood(.black, before: log.date)
            || data.medicineInfo(before: log.date).contains { $0.color == .black }
        let redCauses = data.hadColorFood(.red, before: log.date)
        let black = log.passed && log.color == .black
        let red = log.passed && log.color == .red
        let blood = log.bleeding != .none || (black && !blackCauses) || (red && !redCauses)
        let faint = log.warningSigns.contains(.dizzy)

        if faint && (blood || black || red) {
            out.append(.init(id: "faint-\(key)", level: .emergency, title: tr("Get emergency help now"),
                             body: tr("Possible bleeding together with feeling dizzy or faint can mean serious blood loss. Call your local emergency number.")))
        } else if black && !blackCauses {
            out.append(.init(id: "black-\(key)", level: .urgent, title: tr("Black stool needs a call today"),
                             body: tr("You haven't logged iron, bismuth or black licorice, which can also cause this. Black, sticky, tarry stool can mean bleeding in the stomach or upper gut. Contact a doctor right away. If you feel faint or vomit blood, call emergency services.")))
        } else if black {
            out.append(.init(id: "blackok-\(key)", level: .advice, title: tr("Black stool, likely explained"),
                             body: tr("Something you logged can turn stool black. If it is sticky and tar-like, smells unusually strong, or continues after you stop, contact a doctor.")))
        }

        if !faint {
            if log.bleeding == .inBowl || log.bleeding == .mixedIn {
                out.append(.init(id: "blood-\(key)", level: .urgent, title: tr("Get this bleeding checked"),
                                 body: tr("Blood in the bowl or mixed into stool needs prompt medical advice, even if you have hemorrhoids. If it is heavy or won't stop, get emergency help.")))
            } else if log.bleeding == .onPaper && data.profile.isMinor {
                out.append(.init(id: "paper-\(key)", level: .urgent, title: tr("Tell a doctor about the blood"),
                                 body: tr("Hard stool often causes a small tear, and that heals. Under 18, any blood should still be checked. Tell a parent or guardian and call your doctor.")))
            } else if log.bleeding == .onPaper {
                out.append(.init(id: "paper-\(key)", level: .advice, title: tr("Blood on the paper"),
                                 body: tr("Small streaks are often from hemorrhoids or a fissure, but only a clinician can confirm that. Book a visit if this is new, keeps happening, or your bowel habit has changed.")))
            } else if red && !redCauses {
                out.append(.init(id: "red-\(key)", level: .urgent, title: tr("Red stool without a red food"),
                                 body: tr("You haven't logged beets, tomato or red coloring in the last three days. Red can mean bleeding, so contact a doctor promptly.")))
            } else if red {
                out.append(.init(id: "redok-\(key)", level: .advice, title: tr("Red stool, possibly from food"),
                                 body: tr("A red food you logged may explain this. If it hasn't cleared in two to three days, or you aren't sure, get it checked.")))
            }
        }

        if log.passed && log.color == .pale {
            out.append(.init(id: "pale-\(key)", level: .urgent, title: tr("Pale stool is worth a call"),
                             body: tr("Clay-colored stool can mean bile isn't reaching the gut. Contact a doctor. Go urgently if your skin or eyes look yellow, your urine is dark, or you have belly pain or fever.")))
        }
        if log.warningSigns.contains(.cannotPassGas) && (log.warningSigns.contains(.vomiting) || log.warningSigns.contains(.severeBellyPain)) {
            out.append(.init(id: "block-\(key)", level: .emergency, title: tr("Get emergency help now"),
                             body: tr("Not passing gas together with vomiting or severe belly pain can be a blocked bowel. Go to an emergency department.")))
        } else if log.warningSigns.contains(.severeBellyPain) {
            out.append(.init(id: "belly-\(key)", level: .urgent, title: tr("Severe belly pain needs care"),
                             body: tr("Seek medical care now for severe pain in your belly or rectum.")))
        }
        if log.warningSigns.contains(.fever) && log.passed && log.form.isLoose {
            out.append(.init(id: "fever-\(key)", level: .urgent, title: tr("Fever with diarrhea"),
                             body: tr("Contact a doctor, especially at 102 °F (39 °C) or higher, or if there is blood or pus. Ask before taking loperamide when you have a fever.")))
        }
        if log.pain >= 8 && !log.warningSigns.contains(.severeBellyPain) {
            out.append(.init(id: "pain-\(key)", level: .urgent, title: tr("That much pain deserves care"),
                             body: tr("You rated the pain \(log.pain) out of 10. Severe rectal pain, or pain with fever or a swollen lump, should be seen quickly because it can be an abscess.")))
        }
        return out
    }

    private static func patterns(_ data: AppData, now: Date, calendar: Calendar) -> [HealthAlert] {
        var out: [HealthAlert] = []
        let past = data.movements.filter { $0.date <= now }

        // Loose stools lasting more than two days, still going on. Children dry out faster, so for them it is one day.
        let minor = data.profile.isMinor
        var run: [StoolLog] = []
        for log in past.reversed() { if log.form.isLoose { run.append(log) } else { break } }
        if let newest = run.first, let oldest = run.last, run.count >= (minor ? 2 : 4),
           newest.date.timeIntervalSince(oldest.date) > (minor ? 1 : 2) * 86400, now.timeIntervalSince(newest.date) < 86400 {
            out.append(.init(id: "diarrhea-\(oldest.id.uuidString)", level: .urgent, title: minor ? tr("Diarrhea for more than a day") : tr("Diarrhea for more than two days"),
                             body: minor ? tr("Children and teens can get dehydrated quickly, so call a doctor today. Take small sips of an oral rehydration solution. Get urgent care for very little urine, no tears when crying, unusual sleepiness, blood, or a high fever.")
                                 : tr("Contact a doctor if it isn't improving. Drink fluids with salts, such as an oral rehydration solution. Thirst, dark urine, dizziness and passing little urine are signs of dehydration.")))
        }

        // No movement for more than three days, only if the person has been using the app.
        if let last = past.last {
            let gap = now.timeIntervalSince(last.date) / 86400
            let active = data.stools.contains { now.timeIntervalSince($0.date) < 3 * 86400 }
                || data.foods.contains { now.timeIntervalSince($0.date) < 2 * 86400 }
                || data.checkIns.contains { $0.automatic != true && now.timeIntervalSince($0.date) < 2 * 86400 }
            if gap > 3 && active {
                out.append(.init(id: "gap-\(last.id.uuidString)", level: .advice, title: tr("\(Int(gap)) days without a movement"),
                                 body: tr("Try fiber-rich food, water and a walk. See a doctor promptly if you also have constant belly pain, vomiting, fever, bleeding, or can't pass gas.")
                                     + (minor ? tr(" Under 18, ask a doctor before using a laxative.") : "")))
            }
        }

        // Bleeding on several days.
        let bleeds = Set(past.filter { $0.bleeding != .none && now.timeIntervalSince($0.date) < 14 * 86400 }
            .map { Day.key($0.date, calendar) })
        if bleeds.count >= 3 {
            out.append(.init(id: "bleeds-\(bleeds.max() ?? "")", level: .urgent, title: tr("Bleeding on \(bleeds.count) days in two weeks"),
                             body: tr("Repeated bleeding should be examined, even when hemorrhoids are the likely cause. Book an appointment and bring your log.")))
        }
        return out
    }
}
