import Foundation

enum BabyTasks {
    static var all: [CareTask] { shown.value }
    static var byID: [String: CareTask] { index.value }
    private static let index = PerLanguage { Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) }) }
    private static let shown = PerLanguage { english.map { CareTask(id: $0.id, title: tr(key: $0.title), detail: tr(key: $0.detail), symbol: $0.symbol) } }

    /// Steps that only fit from a certain age, in months.
    private static let fromMonth = ["baby-fruit": 6, "baby-milk": 12, "baby-potty": 18]

    static func basics(_ stage: BabyStage) -> [String] {
        switch stage {
        case .firstDays, .newborn: return ["baby-feeds", "baby-count", "baby-gentle"]
        case .youngInfant: return ["baby-count", "baby-gentle", "baby-air"]
        case .olderInfant: return ["baby-fruit", "baby-gentle", "baby-hands"]
        case .toddler: return ["baby-fruit", "baby-milk", "baby-potty", "baby-hands"]
        }
    }

    /// Today's steps: those for the child's conditions, or good habits for the age.
    static func plan(_ baby: Baby, _ conditions: [UserCondition], now: Date = Date()) -> [CareTask] {
        let days = baby.days(at: now), months = baby.months(at: now)
        let wanted = conditions.flatMap { BabyLibrary.info(for: $0, days: days).tasks }
        var seen = Set<String>()
        return (wanted.isEmpty ? basics(baby.stage(at: now)) : wanted)
            .filter { months >= fromMonth[$0] ?? 0 && seen.insert($0).inserted }
            .compactMap { byID[$0] }
    }

    private static let english: [CareTask] = [
        t("feeds", "Offer feeds often", "Small and frequent beats large and rare. Never water down formula.", "milk"),
        t("count", "Log every wet diaper", "It's the simplest sign that your baby gets enough.", "droplet"),
        t("gentle", "Clean with warm water", "Use a soft cloth, front to back, and pat dry. Skip scented wipes.", "sparkles"),
        t("barrier", "Barrier cream at each change", "A thick layer of zinc oxide or petroleum jelly. No need to scrub it all off.", "shield"),
        t("air", "Diaper-free time", "Ten minutes on a towel, a few times a day, with you beside them.", "sunrise"),
        t("legs", "Bicycle legs and belly rub", "Lay your baby down, move the legs gently and stroke the belly in circles.", "footprints"),
        t("bath", "Warm bath", "It relaxes the belly and the bottom. Never leave your child alone in water.", "bath"),
        t("fruit", "Fruit, vegetables and beans", "Pears, prunes, peas and beans keep stool soft. Skip rice cereal if stool is hard.", "leaf"),
        t("milk", "Keep milk to 480 to 720 ml", "More milk than that often means less food and harder stool.", "glass-water"),
        t("potty", "Potty after meals", "Five relaxed minutes, feet supported. No pressure.", "armchair"),
        t("upright", "Hold upright after feeds", "About 20 to 30 minutes on your shoulder. Then flat on the back to sleep.", "baby"),
        t("burp", "Pause to burp", "Stop halfway through a feed, and again at the end.", "wind"),
        t("medicine", "Give medicine as prescribed", "Use the syringe that came with it, not a kitchen spoon.", "pill"),
        t("ors", "Small sips, often", "Breast milk, formula or oral rehydration solution, a little every few minutes.", "flask-conical"),
        t("soothe", "Hold and soothe", "Rocking, white noise, a walk. If it gets too much, lay your baby down safely and take a break. Never shake a baby.", "heart"),
        t("hands", "Wash hands after changes", "Yours and your child's, with soap.", "sparkles"),
    ]
    private static func t(_ id: String, _ title: String, _ detail: String, _ symbol: String) -> CareTask {
        CareTask(id: "baby-" + id, title: title, detail: detail, symbol: symbol)
    }
}

enum BabyLibrary {
    private static let shown = PerLanguage { english.map(ConditionLibrary.translated) }
    private static let index = PerLanguage { Dictionary(uniqueKeysWithValues: shown.value.map { ($0.id, $0) }) }
    static var everything: [ConditionInfo] { shown.value }

    private static let lactose = ["baby-lactose-newborn", "baby-lactose-infant"]

    static func isNewborn(_ days: Int) -> Bool { days < 28 }

    /// What fits the child's age. Lactose intolerance is listed once, in the version for that age.
    static func all(days: Int) -> [ConditionInfo] {
        everything.filter { $0.id != lactose[isNewborn(days) ? 1 : 0] && $0.id != "baby-other" }
    }

    static func info(for condition: UserCondition, days: Int) -> ConditionInfo {
        // Grows with the child.
        let id = lactose.contains(condition.conditionID) ? lactose[isNewborn(days) ? 0 : 1] : condition.conditionID
        return index.value[id] ?? other
    }
    static var other: ConditionInfo { index.value["baby-other"]! }

    /// Never at this age without a doctor.
    static var never: [String] {
        [tr("Honey before 12 months. It can cause infant botulism."),
         tr("Loperamide (Imodium). It can harm a child's breathing and heart, and isn't for anyone under 2."),
         tr("Laxatives, suppositories, enemas or mineral oil, unless your child's doctor told you how."),
         tr("Aspirin or bismuth (Pepto-Bismol)."),
         tr("Numbing gels or creams with lidocaine or benzocaine."),
         tr("Steroid or antifungal cream on the diaper area without asking first."),
         tr("Hemorrhoid creams. Babies almost never have hemorrhoids, and the ingredients can be absorbed."),
         tr("Water, tea, juice or sugar water before 6 months, unless your child's doctor suggests a small amount for constipation.")]
    }

    private static let english: [ConditionInfo] = [
        // MARK: Anus and skin
        c("fissure", "Anal fissure", .anorectal, "A small tear, usually from hard stool. It is one of the most common causes of a bright streak of blood in the first two years.",
          .heals(3...21), "Most heal within days to a few weeks once stool stays soft.", ["legs", "bath", "barrier", "gentle", "fruit"],
          ["Any blood under 3 months", "More than a streak, or blood mixed into the stool", "Your child holds stool in or cries at every stool", "Not healed after 2 to 3 weeks"], ["babyblood", "babyconstipation"],
          ["Soft stool is the treatment. Treat constipation first.", "Put petroleum jelly around the anus before and after stools.", "Don't put anything into the anus, and don't use adult fissure creams."]),
        c("rash", "Diaper rash", .anorectal, "Red, sore skin where the diaper touches, from wetness, stool and rubbing.",
          .heals(2...7), "It usually gets better in 2 to 3 days with frequent changes and a thick barrier cream.", ["gentle", "barrier", "air", "bath"],
          ["Not better after 2 to 3 days", "Blisters, pus, open sores or bleeding", "Fever, or a rash outside the diaper area", "Any rash in the first 6 weeks"], ["diaperrash", "diaperyeast"],
          ["Change the diaper as soon as it's wet or dirty.", "Fragrance-free zinc oxide or petroleum jelly, as thick as icing."]),
        c("yeast", "Yeast diaper rash", .anorectal, "Bright red skin, often in the folds, with small red spots around the edge. It's common after antibiotics.",
          .heals(4...14), "With the right antifungal cream it usually clears within one to two weeks.", ["medicine", "gentle", "air", "barrier"],
          ["Before starting: a doctor or pharmacist should confirm it", "No better after 3 days of cream", "White patches in the mouth", "Fever or pus"], ["diaperyeast", "diaperrash"],
          ["Put the antifungal cream on first, then the barrier cream on top.", "Keep going for as long as you were told, also when it looks better."]),
        c("strep", "Strep infection around the anus", .anorectal, "A sharp-edged, bright red ring around the anus that hurts or itches. Ordinary rash cream doesn't help.",
          .heals(7...21), "It needs antibiotics by mouth, usually for 10 to 14 days. It comes back in about 1 in 5 to 1 in 3 children.", ["medicine", "gentle", "hands"],
          ["Before anything else: it takes a swab to confirm", "Fever or a spreading rash", "Back again after treatment"], ["perianalstrep"],
          ["Finish the whole course of antibiotics.", "Wash hands well and don't share towels."]),
        c("abscess", "Abscess near the anus", .anorectal, "A red, warm, painful lump beside the anus, most often in boys under 1 year.",
          .heals(7...42), "Have it seen the same day. Many babies heal with warm baths and careful cleaning, with or without antibiotics, and some need it drained.", ["bath", "gentle", "medicine", "air"],
          ["Fever, or a baby who seems ill: go now", "The lump grows or the redness spreads", "Under 3 months: always the same day", "It keeps coming back or draining"], ["babyabscess", "babyfistula"],
          ["In one study of 153 babies, about 9 in 10 healed without surgery.", "Don't squeeze it.", "If it opens on its own, clean it with warm water and call your child's doctor."]),
        c("fistula", "Anal fistula", .anorectal, "A small tunnel from inside the anus to the skin, usually after an abscess. It can leak a little for months.",
          .clinicianLed, "In healthy babies many fistulas close by themselves over months. Surgery is for those that don't, or that keep getting infected.", ["bath", "gentle", "air", "count"],
          ["A new painful lump or fever", "Still draining after your child's first birthday", "Starting after age 2, losing weight, or diarrhea with it"], ["babyfistula", "babyabscess"],
          ["Ask about waiting before agreeing to surgery, if your baby is well.", "Your surgeon's plan comes first."]),
        c("bump", "Soft skin bump by the anus", .anorectal, "A soft, pink fold in the midline, usually just in front of the anus and mostly in girls. Doctors call it infantile perianal pyramidal protrusion.",
          .heals(14...90), "It's harmless and usually shrinks by itself over weeks to months, faster once constipation is treated.", ["gentle", "legs", "fruit"],
          ["To confirm what it is the first time you see it", "Bleeding, growing or painful", "Dark red tissue that comes out of the anus"], ["ippp"],
          ["It isn't a hemorrhoid or a wart, and it needs no cream."]),
        c("prolapse", "Rectal prolapse", .anorectal, "Pink or red lining slides out of the anus during a stool. It's most common between 1 and 3 years, with constipation or long straining.",
          .heals(30...270), "About 9 in 10 children under 4 get better without surgery, by keeping stool soft for several months.", ["fruit", "potty", "medicine", "legs"],
          ["It doesn't slide back by itself: go to the emergency department", "It turns dark or bleeds", "Every first prolapse, to look for a cause", "Poor growth, a lot of coughing or greasy stool"], ["kidprolapse"],
          ["Ask your child's doctor to show you how to push it back gently.", "Keep potty time under 5 minutes, with feet supported."]),
        c("malformation", "Anorectal malformation, after repair", .anorectal, "The anus didn't form in the usual way, and surgeons made or moved the opening.",
          .clinicianLed, "Follow-up lasts for years. Many surgeons ask parents to widen the new opening with dilators at home for a while. Constipation is common later and needs steady treatment.", ["medicine", "barrier", "gentle", "count"],
          ["A swollen belly, vomiting or no stool: call your surgeon now", "Fever, or a wound that opens or leaks pus", "A narrowing opening, or stool as thin as a string"], ["anorectalmalformation"],
          ["Only use dilators the way your surgical team showed you.", "Treat constipation early. Don't wait for the next visit.", "Expect a sore bottom at first, because stool is frequent. Use a thick barrier cream from day one."]),
        c("pinworm", "Pinworms", .anorectal, "Tiny white worms that make the bottom itch at night. It's rare in babies and common once children play in groups.",
          .heals(14...28), "Medicine is given twice, two weeks apart, usually to the whole household.", ["medicine", "hands", "gentle", "bath"],
          ["Before treating a child under 2", "Itching that goes on after the second dose", "Skin that is open or infected from scratching"], ["pinworm"],
          ["Bathe in the morning, keep nails short and wash bedding.", "It says nothing about how clean your home is."]),
        // MARK: Bowel
        c("constipation", "Constipation", .bowel, "Hard, dry or painful stool. How often doesn't matter as much: soft stool once a week can be normal for a breastfed baby.",
          .heals(3...28), "Most babies get better within days to weeks. If home steps haven't helped by then, or it keeps coming back, your doctor may suggest a medicine.", ["legs", "bath", "fruit", "milk", "feeds"],
          ["Any constipation in the first month", "Vomiting, a swollen belly, or feeding badly: call now", "Blood on the stool", "No stool for 2 to 3 days under 8 weeks", "Not better after 2 weeks"],
          ["babyconstipation", "babyconstipationnhs", "babyconstipationmayo"],
          ["Under 6 months: check that formula is mixed exactly right. Breastfed babies can have extra feeds.", "Over 1 month: ask your doctor about 30 ml of pear or apple juice for each month of age, up to 120 ml a day.",
           "From 6 months: pears, prunes, peaches, peas and beans, and water in a cup. Choose oat or barley cereal over rice.", "From 1 year: no more than 480 to 720 ml of milk a day.", "Laxatives, suppositories and enemas only when your doctor says so."]),
        c("dyschezia", "Straining and crying before soft stool", .bowel, "Your baby goes red, strains and cries for 10 minutes or more, then passes soft stool. Doctors call it infant dyschezia. Babies are still learning to push and let go together.",
          .heals(14...60), "It isn't constipation and doesn't hurt the bowel. It goes away by itself, usually within weeks and always before about 9 months.", ["legs", "soothe"],
          ["The stool is hard", "Blood, vomiting, a swollen belly or fever", "Not gaining weight", "Still there after 9 months"], ["dyschezia"],
          ["Don't use a thermometer, cotton bud or suppository to help. It gets in the way of learning.", "No laxatives, because the stool is already soft."]),
        c("gastro", "Stomach bug", .bowel, "Sudden watery stool, often with vomiting or fever, usually from a virus.",
          .heals(3...10), "Vomiting usually stops in a day or two, and diarrhea within about a week. The danger is drying out, which happens faster in babies.", ["ors", "feeds", "count", "barrier", "hands"],
          ["Under 3 months: call straight away", "No wet diaper for 6 hours, no tears, a dry mouth or a sunken soft spot", "Blood in the stool, or green vomit: go now", "Can't keep fluids down, or very sleepy: go now", "Longer than a day without getting better"], ["babydehydration", "gastro"],
          ["Keep breastfeeding or giving normal formula.", "Oral rehydration solution comes ready to mix. Don't make your own, and skip juice, soda and sports drinks.", "After vomiting, wait 15 minutes, then try a teaspoon at a time.", "Never give loperamide or other medicine that stops diarrhea."]),
        c("toddler", "Toddler's diarrhea", .bowel, "Several loose stools a day, often with bits of food, in a child of 1 to 5 who is happy, eats well and grows.",
          .ongoing, "It's harmless and goes away by itself, usually by age 5 or 6.", ["fruit", "milk", "barrier"],
          ["Weight loss or slow growth", "Blood, fever or greasy stool", "Stool at night, or belly pain"], ["toddlerdiarrhea"],
          ["Less juice, squash and sweet drinks. That alone often fixes it.", "Don't choose low-fat food. Fat slows the gut down.", "A normal amount of fiber, neither very low nor very high."]),
        c("colic", "Colic", .bowel, "A healthy, well-fed baby who cries for hours, often in the evening, without a clear reason.",
          .heals(30...120), "It usually peaks at about 6 weeks and fades by 3 to 4 months.", ["soothe", "burp", "upright", "legs"],
          ["Fever, vomiting, blood in the stool or a swollen belly", "Crying that sounds different, or a baby you can't console at all", "Feeding badly or not gaining weight", "You feel you might lose control: put your baby down safely and call someone"], ["colic"],
          ["Nothing you did caused it.", "Hand your baby to someone else and rest when you can.", "Ask your child's doctor before using drops or changing formula."]),
        c("intussusception", "Intussusception, after treatment", .bowel, "One piece of bowel slid into the next, like a telescope, and was put right with an enema or surgery.",
          .clinicianLed, "Most children recover quickly. It comes back in roughly 1 in 10, often within the first 2 days.", ["feeds", "count"],
          ["Bouts of crying with the knees pulled up: go now", "Vomiting, a swollen belly, or red, jelly-like stool: go now", "Fever or a red wound after surgery"], ["intussusception"],
          ["You already know the signs. If they return, go straight to the emergency department."]),
        c("hirschsprung", "Hirschsprung disease", .bowel, "Nerve cells are missing in the last part of the bowel, so stool can't move on. It usually shows in the first weeks and is treated with surgery.",
          .clinicianLed, "Most children do well after surgery. Constipation or leaking can follow and needs a specialist team.", ["medicine", "barrier", "count"],
          ["Explosive, foul-smelling diarrhea, fever and a swollen belly: go now, also years after surgery", "Green vomit: go now", "No stool, or a belly that keeps swelling"], ["hirschsprung"],
          ["Bowel infection (enterocolitis) is the main danger. Make sure everyone who looks after your child knows the signs.", "Only do washouts the way your team showed you."]),
        c("biliary", "Biliary atresia", .bowel, "The bile ducts are blocked, so bile can't reach the gut. Stool turns pale, and the skin stays yellow after 2 weeks of age.",
          .clinicianLed, "It needs surgery as early as possible, and then lifelong care by a liver team.", ["medicine", "feeds", "count"],
          ["Pale stool or yellow skin in any baby over 2 weeks: have the blood tested now", "Fever after surgery: go now", "Vomiting blood or black stool: go now"], ["biliary", "stoolcard"],
          ["Look at the color of every stool in the first months.", "Give vitamins and special formula exactly as your team says."]),
        // MARK: Stomach and food
        c("reflux", "Reflux and spitting up", .upper, "Milk comes back up easily, because the valve above the stomach is still loose. A happy baby who grows well needs no treatment.",
          .heals(60...365), "It usually peaks at about 4 months and is gone by 12 to 18 months.", ["upright", "burp", "feeds"],
          ["Green or bloody vomit: go now", "Forceful vomiting after every feed", "Not gaining weight, refusing feeds or arching in pain", "Starts after 6 months, or goes on after 1 year"], ["babyreflux", "babyvomit"],
          ["Smaller feeds, more often.", "Always flat on the back to sleep. Don't raise the head of the cot.", "Ask before thickening feeds or using reflux medicine."]),
        c("milkallergy", "Cow's milk protein allergy", .upper, "The body reacts to the protein in milk. It can cause blood or mucus in stool, vomiting, eczema and a sore bottom, often in the first 2 months.",
          .clinicianLed, "Most children outgrow it by 3 to 5 years. Your doctor decides when to try milk again.", ["feeds", "barrier", "gentle", "count"],
          ["Swelling of the face, wheezing or going floppy after milk: call emergency services", "A lot of blood, or a pale and tired baby", "Not gaining weight"], ["lactosenewborn", "milkallergy", "babyblood"],
          ["It isn't lactose intolerance. Lactose-free milk doesn't help.", "Breastfeeding can go on. Your doctor may ask the parent to leave out dairy.", "Formula-fed babies need a special formula from the doctor. Goat's milk and most soy formulas aren't safe swaps to try alone.", "Don't test milk again at home without a plan from the doctor."]),
        Lactose.newborns,
        Lactose.infants,
        c("other", "Something else", .bowel, "Anything your child's doctor is treating that isn't listed.", .clinicianLed, "Follow the plan from your child's doctor.", ["count", "gentle"],
          ["Anything new, severe or worrying", "Fever, vomiting, blood or fewer wet diapers"], ["babywarning"], []),
    ]

    private static func c(_ id: String, _ name: String, _ group: ConditionInfo.Group, _ summary: String, _ course: ConditionInfo.Course, _ note: String,
                          _ tasks: [String], _ seeDoctor: [String], _ sources: [String], _ tips: [String]) -> ConditionInfo {
        ConditionInfo(id: "baby-" + id, name: name, group: group, summary: summary, course: course, courseNote: note,
                      tasks: tasks.map { "baby-" + $0 }, seeDoctor: seeDoctor, sources: sources, tips: tips)
    }
}
