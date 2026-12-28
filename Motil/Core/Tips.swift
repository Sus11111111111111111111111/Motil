import Foundation

struct Tip: Identifiable, Equatable {
    enum Context { case general, longSits, hard, loose, lowFiber, anorectal, residue, streak }
    var id: String
    var title: String
    var body: String
    var context: Context
    var source: String?
}

enum Tips {
    private static let shown = PerLanguage { english.map { item in
        var item = item
        item.title = tr(key: item.title)
        item.body = tr(key: item.body)
        return item
    } }
    static var all: [Tip] { shown.value }
    private static let english: [Tip] = [
        Tip(id: "phone", title: "Scroll somewhere else", body: "In a 2025 study of 125 adults, phone users on the toilet had 46% higher odds of hemorrhoids. It shows a link, not proof, but shorter sits are an easy win.", context: .longSits, source: "phone"),
        Tip(id: "five", title: "Five minutes is plenty", body: "Colorectal surgeons suggest staying around 5 minutes and no more than 10. Nothing happening? Stand up and come back later.", context: .longSits, source: "sit"),
        Tip(id: "feet", title: "Lift your feet", body: "In a small study, a footstool made straining less common and emptying feel more complete.", context: .hard, source: "footstool"),
        Tip(id: "kiwi", title: "Two kiwis or a few prunes", body: "In trials, kiwifruit and prunes improved stool consistency more than psyllium. Prunes can cause more gas.", context: .hard, source: "kiwi"),
        Tip(id: "slowfiber", title: "Go slow with fiber", body: "Add a few grams every few days. A sudden jump causes gas and bloating.", context: .lowFiber, source: "fiber"),
        Tip(id: "fibergoal", title: "Know your number", body: "Adults need roughly 22 to 34 grams of fiber a day, and children 14 to 31, depending on age and sex. A cup of lentils has about 15.", context: .lowFiber, source: "fiber"),
        Tip(id: "fiberwater", title: "Fiber needs water", body: "Fiber softens stool by holding water. Without enough fluid it can do the opposite.", context: .lowFiber, source: "constipation"),
        Tip(id: "breakfast", title: "Use the morning wave", body: "Eating wakes up the colon. Fifteen to 45 minutes after breakfast is a good time to try.", context: .hard, source: "constipation"),
        Tip(id: "urge", title: "Don't put off the urge", body: "Waiting lets the colon pull more water out, which makes stool harder.", context: .hard, source: "constipation"),
        Tip(id: "ors", title: "Salt matters too", body: "With diarrhea you lose salts as well as water. Oral rehydration solution or broth replaces both.", context: .loose, source: "gastro"),
        Tip(id: "twodays", title: "The two-day rule", body: "Call a doctor if diarrhea lasts more than two days, or sooner with blood, high fever or dizziness. For anyone under 18, call after one day.", context: .loose, source: "diarrhea"),
        Tip(id: "sorbitol", title: "Check your gum", body: "Sorbitol, xylitol and other sugar alcohols pull water into the gut and can loosen stool.", context: .loose, source: "diarrhea"),
        Tip(id: "sitz", title: "Warm water works", body: "A 10 to 20 minute sitz bath relaxes the anal muscle and eases pain. No salts or soap needed.", context: .anorectal, source: "fissure"),
        Tip(id: "pat", title: "Pat, don't wipe", body: "Rinse with water and pat dry. Rubbing and scented wipes keep sore skin sore.", context: .anorectal, source: "itch"),
        Tip(id: "soft", title: "Soft stool heals", body: "For fissures and hemorrhoids, keeping stool at type 3 to 4 is the most useful thing you can do each day.", context: .anorectal, source: "fissureguide"),
        Tip(id: "corn", title: "Corn is a free gut test", body: "Log corn, then mark when you see it. After two sightings, Motil learns your own transit time.", context: .residue, source: "transit"),
        Tip(id: "chew", title: "Seeing your food again?", body: "Skins, seeds and hulls are plant fiber that nobody fully digests. Chewing longer helps. If it comes with weight loss or diarrhea, see a doctor.", context: .residue, source: "undigested"),
        Tip(id: "popcorn", title: "Popcorn isn't the villain", body: "Studies found no higher risk of diverticulitis from nuts, seeds or popcorn.", context: .residue, source: "diverticular"),
        Tip(id: "normal", title: "Normal is a wide range", body: "Three a day to three a week covers about 98% of healthy adults. What matters most is a change from your usual.", context: .general, source: "frequency"),
        Tip(id: "transit", title: "It's yesterday's lunch", body: "Food typically takes a bit over a day to travel through you, but healthy people range widely.", context: .general, source: "transit"),
        Tip(id: "color", title: "Brown and green are fine", body: "All shades of brown, and even green, count as typical. Red, black and pale deserve attention.", context: .general, source: "color"),
        Tip(id: "walk", title: "Move to get moving", body: "Regular physical activity can relieve constipation symptoms.", context: .general, source: "constipation"),
        Tip(id: "streak", title: "Quiet days count", body: "No movement today? Check in anyway. Gaps are useful data and keep your streak alive.", context: .streak, source: nil),
    ]

    /// A tip that fits what has been happening. Changes daily, not on every refresh.
    static func today(_ data: AppData, now: Date = Date(), calendar: Calendar = .app) -> Tip {
        var contexts: [Tip.Context] = []
        let recent = data.stools.filter { $0.date <= now }.sorted { $0.date > $1.date }.prefix(3)
        if recent.contains(where: { ($0.minutes ?? 0) > Double(data.profile.limitMinutes) }) { contexts.append(.longSits) }
        if recent.contains(where: { $0.passed && $0.form.isHard }) { contexts.append(.hard) }
        if recent.contains(where: { $0.passed && $0.form.isLoose }) { contexts.append(.loose) }
        if recent.contains(where: { !$0.residues.isEmpty }) { contexts.append(.residue) }
        if recent.contains(where: { $0.pain >= 3 }) || data.activeConditions.contains(where: { ConditionLibrary.byID[$0.conditionID]?.group == .anorectal }) { contexts.append(.anorectal) }
        let yesterday = Day.adding(-1, to: now, calendar)
        let ate = data.fiber(on: yesterday, calendar)
        if ate > 0 && ate < data.profile.fiberGoal * 0.6 { contexts.append(.lowFiber) }
        let pool = contexts.isEmpty ? all : all.filter { contexts.contains($0.context) }
        let index = Day.between(Date(timeIntervalSince1970: 0), now, calendar)
        return pool[index % pool.count]
    }
}
