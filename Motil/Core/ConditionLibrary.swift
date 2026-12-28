import Foundation

struct CareTask: Identifiable, Equatable {
    var id: String
    var title: String
    var detail: String
    var symbol: String
}

struct ConditionInfo: Identifiable, Hashable {
    enum Group: String, CaseIterable, Identifiable {
        case anorectal = "Anus and rectum"
        case bowel = "Bowel"
        case upper = "Stomach and food intolerance"
        var id: String { rawValue }
        var title: String { tr(key: rawValue) }
    }

    enum Course: Hashable {
        /// Expected to settle. Range in days from the start date.
        case heals(ClosedRange<Int>)
        /// Long-term. The app tracks calm stretches instead of an end date.
        case ongoing
        /// No general estimate is appropriate.
        case clinicianLed
    }

    var id: String
    var name: String
    var group: Group
    var summary: String
    var course: Course
    var courseNote: String
    var startLabel: String = "When did it start?"
    /// True when hard stool and straining can reopen or irritate it.
    var strainSensitive = false
    var tasks: [String]
    var seeDoctor: [String]
    var sources: [String]
    /// What helps, when a condition needs more than daily steps.
    var tips: [String] = []
}

enum CareTasks {
    private static let index = PerLanguage { Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) }) }
    static var byID: [String: CareTask] { index.value }
    private static let shown = PerLanguage { english.map { item in
        var item = item
        item.title = tr(key: item.title)
        item.detail = tr(key: item.detail)
        return item
    } }
    static var all: [CareTask] { shown.value }
    private static let english: [CareTask] = [
        t("sitz", "Warm sitz bath", "10 to 20 minutes in plain warm water, ideally after a bowel movement. Pat dry.", "droplet"),
        t("fiber", "Reach your fiber goal", "Add fiber gradually over a few weeks to avoid gas and bloating.", "leaf"),
        t("water", "Drink through the day", "Fiber works best with enough fluid.", "glass-water"),
        t("short", "Keep toilet time short", "Aim for about 5 minutes. If nothing comes, get up and try later.", "timer"),
        t("nophone", "Leave the phone outside", "Start the timer, then put it down.", "phone-off"),
        t("move", "Walk for 20 minutes", "Regular movement helps stool move along.", "footprints"),
        t("footstool", "Raise your feet", "A small footstool helped people strain less in one study.", "armchair"),
        t("gentle", "Clean gently", "Rinse with water and pat dry. Skip soap, scented wipes and scrubbing.", "sparkles"),
        t("ors", "Replace fluids and salts", "Sip an oral rehydration solution, broth or diluted juice.", "flask-conical"),
        t("rest", "Rest", "Give your gut and body a quiet day.", "bed-double"),
        t("aftermeal", "Try after breakfast", "Your colon is most active after a meal. Sit without straining.", "sunrise"),
        t("triggers", "Log what you eat", "Patterns between food and symptoms show up in Trends.", "utensils"),
        t("calm", "Ten minutes to unwind", "Breathing or relaxation can ease gut symptoms linked to stress.", "wind"),
        t("glutenfree", "Stay strictly gluten-free", "Check labels, sauces and shared cooking surfaces.", "badge-check"),
        t("medicine", "Take medicine as prescribed", "Staying on treatment helps keep symptoms quiet, even on good days.", "pill"),
        t("latemeal", "Finish dinner 3 hours before bed", "Lying down on a full stomach makes reflux more likely.", "moon"),
        t("nonsaid", "Ask before using ibuprofen or aspirin", "NSAIDs can cause ulcers and slow healing.", "shield-alert"),
        t("lactosefree", "Choose lactose-free options", "Many people tolerate small amounts, hard cheese or lactase tablets.", "coffee"),
        t("pinhygiene", "Break the pinworm cycle", "Shower in the morning, change underwear daily, wash hands well and keep nails short.", "sparkles"),
        t("pelvic", "Pelvic floor exercises", "Do them the way your clinician or physical therapist showed you.", "activity"),
    ]
    private static func t(_ id: String, _ title: String, _ detail: String, _ symbol: String) -> CareTask {
        CareTask(id: id, title: title, detail: detail, symbol: symbol)
    }
}

enum ConditionLibrary {
    private static let index = PerLanguage { Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) }) }
    static var byID: [String: ConditionInfo] { index.value }
    static func info(for condition: UserCondition, minor: Bool = false) -> ConditionInfo {
        let id = condition.conditionID
        return (minor ? forMinors.value[id] : nil) ?? byID[id] ?? other
    }

    /// The list for a person's age. Some conditions behave differently before 18.
    static func all(minor: Bool) -> [ConditionInfo] { minor ? all.map { forMinors.value[$0.id] ?? $0 } : all }

    private static let forMinors = PerLanguage { ["lactose": translated(Lactose.minors)] }

    private static let shown = PerLanguage { english.map { item in
        var item = item
        item = translated(item)
        return item
    } }
    static var all: [ConditionInfo] { shown.value }
    private static let english: [ConditionInfo] = core + AnorectalConditions.all

    /// Shown first during setup. The full list is one tap away.
    static let common: Set<String> = ["hemorrhoids", "fissure-acute", "fissure-chronic", "abscess", "fistula", "fistulotomy", "itch"]

    private static let core: [ConditionInfo] = [
        ConditionInfo(
            id: "hemorrhoids", name: "Hemorrhoids", group: .anorectal,
            summary: "Swollen veins in or around the anus. Straining, long toilet sitting and constipation make them worse.",
            course: .heals(3...14),
            courseNote: "Most flare-ups ease within days to a week of home care. A hard, clotted lump can take longer than a week.",
            strainSensitive: true,
            tasks: ["sitz", "fiber", "water", "short", "nophone"],
            seeDoctor: ["No better after 1 week of home treatment", "Any new, heavy or repeated bleeding", "Severe pain, or a hard and very tender lump", "A change in your usual bowel habit"],
            sources: ["hem", "hemtime", "phone"]),
        ConditionInfo(
            id: "fissure-acute", name: "Anal fissure, new", group: .anorectal,
            summary: "A small tear in the lining of the anus, often from hard stool. It can cause sharp pain during and after a movement.",
            course: .heals(14...56),
            courseNote: "Many heal within a few weeks when stool stays soft. About half of new fissures heal with fiber and warm baths alone. Past 8 weeks it is considered chronic and usually needs prescription treatment.",
            strainSensitive: true,
            tasks: ["sitz", "fiber", "water", "short", "footstool"],
            seeDoctor: ["Not improving after a few weeks", "Pain too strong to have a movement", "Fever, pus or a swelling", "Bleeding that is heavy or keeps returning"],
            sources: ["fissure", "fissurecc", "fissureguide"]),
        ConditionInfo(
            id: "fissure-chronic", name: "Anal fissure, over 8 weeks", group: .anorectal,
            summary: "A fissure that hasn't healed on its own. Prescription ointments relax the muscle so blood can reach the tear.",
            course: .heals(42...84),
            courseNote: "Treatment typically takes another 6 to 12 weeks. Ointments heal roughly half of chronic fissures. If they don't work, procedures have high success rates.",
            startLabel: "When did this treatment start?", strainSensitive: true,
            tasks: ["medicine", "sitz", "fiber", "water", "short"],
            seeDoctor: ["No progress by the end of your ointment course", "Severe headaches or dizziness with nitroglycerin", "Fever, pus or a swelling"],
            sources: ["fissurecc", "fissureguide", "rectiv"]),
        ConditionInfo(
            id: "banding", name: "After hemorrhoid banding", group: .anorectal,
            summary: "A small band cuts off the hemorrhoid's blood supply so it shrinks and falls away.",
            course: .heals(7...21),
            courseNote: "The hemorrhoid usually falls off in about a week. Avoid heavy lifting for 2 to 3 weeks. More than one session may be needed.",
            startLabel: "When was the procedure?", strainSensitive: true,
            tasks: ["fiber", "water", "sitz", "short"],
            seeDoctor: ["Fever, worsening pain or trouble urinating: get urgent care", "Heavy bleeding", "Pain that isn't controlled"],
            sources: ["band"]),
        ConditionInfo(
            id: "hemorrhoidectomy", name: "After hemorrhoid surgery", group: .anorectal,
            summary: "Recovery after surgical removal of hemorrhoids.",
            course: .heals(14...56),
            courseNote: "Recovery ranges from 2 to 8 weeks, and 2 to 4 weeks is average. Follow your surgeon's instructions over anything here.",
            startLabel: "When was the surgery?", strainSensitive: true,
            tasks: ["medicine", "sitz", "fiber", "water", "short"],
            seeDoctor: ["Heavy bleeding or clots", "Fever or worsening pain", "Unable to urinate or have a movement"],
            sources: ["hemop"]),
        ConditionInfo(
            id: "abscess", name: "Anal abscess, after drainage", group: .anorectal,
            summary: "An infected pocket near the anus. It usually has to be drained by a clinician.",
            course: .heals(21...56),
            courseNote: "Healing takes about 3 to 8 weeks after drainage. If it hasn't been drained yet, see a doctor today: it won't clear with home care.",
            startLabel: "When was it drained?", strainSensitive: true,
            tasks: ["medicine", "sitz", "fiber", "water", "gentle"],
            seeDoctor: ["Fever, spreading redness or growing pain: get urgent care", "Not drained yet", "Drainage that continues or returns, which can mean a fistula"],
            sources: ["abscess"]),
        ConditionInfo(
            id: "fistula", name: "Anal fistula, not repaired yet", group: .anorectal,
            summary: "A small tunnel between the anal canal and the skin, often after an abscess.",
            course: .clinicianLed,
            courseNote: "Surgery is generally needed to cure a fistula. After a fistulotomy, healing takes several weeks to several months depending on its size. Add the date your surgeon gave you.",
            strainSensitive: true,
            tasks: ["medicine", "sitz", "fiber", "gentle"],
            seeDoctor: ["Fever, new swelling or worsening pain", "Loss of bowel control", "New drainage after it seemed healed"],
            sources: ["fistula"]),
        ConditionInfo(
            id: "itch", name: "Anal itching", group: .anorectal,
            summary: "Often from moisture, over-cleaning, scented products, certain foods or a skin condition.",
            course: .heals(7...30),
            courseNote: "Simple measures usually bring some relief within a week and clear it within about a month.",
            tasks: ["gentle", "fiber", "triggers", "short"],
            seeDoctor: ["No relief after 3 to 4 weeks", "Bleeding, discharge or a lump", "Itching that is worse at night or shared at home, which can be pinworms"],
            sources: ["itch"]),
        ConditionInfo(
            id: "incontinence", name: "Bowel leakage", group: .anorectal,
            summary: "Trouble holding stool. It is common, treatable and nothing to be embarrassed about.",
            course: .ongoing,
            courseNote: "Many people improve with diet changes, medicine, pelvic floor training or procedures. Your clinician can find the cause.",
            tasks: ["pelvic", "fiber", "triggers", "gentle"],
            seeDoctor: ["It is new, sudden, or comes with numbness or leg weakness: get urgent care", "It limits your daily life"],
            sources: ["incontinence"]),
        ConditionInfo(
            id: "constipation", name: "Constipation", group: .bowel,
            summary: "Hard, infrequent or difficult stools.",
            course: .heals(3...28),
            courseNote: "More fiber can help within a few days but can take up to 4 weeks. If it has lasted months, a doctor can look for a cause.",
            strainSensitive: true,
            tasks: ["fiber", "water", "move", "aftermeal", "footstool"],
            seeDoctor: ["Bleeding, weight loss without trying, or constant belly pain", "Vomiting, fever or not passing gas: get urgent care", "No improvement with home treatment"],
            sources: ["constipation", "constipationnhs", "fiber"]),
        ConditionInfo(
            id: "gastroenteritis", name: "Stomach bug", group: .bowel,
            summary: "A gut infection, usually viral, with watery diarrhea, cramps, nausea or vomiting.",
            course: .heals(1...7),
            courseNote: "Most viral cases last less than a week. Norovirus typically takes 1 to 3 days.",
            tasks: ["ors", "rest", "gentle"],
            seeDoctor: ["Diarrhea for more than 2 days", "Fever of 102 °F (39 °C) or higher", "Blood, pus or black stool", "Signs of dehydration: thirst, dark urine, dizziness"],
            sources: ["gastro", "diarrhea"]),
        ConditionInfo(
            id: "ibs-c", name: "IBS with constipation", group: .bowel,
            summary: "Belly pain linked to bowel movements, with mostly hard stools.",
            course: .ongoing, courseNote: "IBS tends to come and go over years. The aim is longer calm stretches, not an end date. IBS that starts after an infection resolves in about half of people over several years.",
            tasks: ["fiber", "water", "move", "triggers", "calm"],
            seeDoctor: ["Bleeding, weight loss, or symptoms that wake you at night", "Symptoms that start after age 50", "Treatment that isn't helping"],
            sources: ["ibs", "ibsdiet"]),
        ConditionInfo(
            id: "ibs-d", name: "IBS with diarrhea", group: .bowel,
            summary: "Belly pain linked to bowel movements, with mostly loose stools.",
            course: .ongoing, courseNote: "IBS tends to come and go over years. The aim is longer calm stretches, not an end date. IBS that starts after an infection resolves in about half of people over several years.",
            tasks: ["triggers", "calm", "water", "move"],
            seeDoctor: ["Bleeding, weight loss, or symptoms that wake you at night", "Symptoms that start after age 50", "Treatment that isn't helping"],
            sources: ["ibs", "ibsdiet"]),
        ConditionInfo(
            id: "ibs-m", name: "IBS, mixed", group: .bowel,
            summary: "Belly pain with both hard and loose stools.",
            course: .ongoing, courseNote: "IBS tends to come and go over years. The aim is longer calm stretches, not an end date.",
            tasks: ["triggers", "calm", "fiber", "move"],
            seeDoctor: ["Bleeding, weight loss, or symptoms that wake you at night", "Symptoms that start after age 50"],
            sources: ["ibs", "ibsdiet"]),
        ConditionInfo(
            id: "uc", name: "Ulcerative colitis", group: .bowel,
            summary: "Long-term inflammation in the lining of the large intestine.",
            course: .ongoing, courseNote: "It cycles between flares and remission. Medicine aims to reach remission and hold it, so keep taking it even when you feel well unless your team says otherwise.",
            tasks: ["medicine", "triggers", "calm", "water"],
            seeDoctor: ["A flare: more frequent, bloody or urgent stools", "Fever, severe belly pain or a fast heartbeat: get urgent care", "Before stopping or changing medicine"],
            sources: ["uc"]),
        ConditionInfo(
            id: "crohns", name: "Crohn's disease", group: .bowel,
            summary: "Long-term inflammation that can affect any part of the gut.",
            course: .ongoing, courseNote: "There is no cure yet, but treatment can bring long remissions. Keep taking medicine when you feel well unless your team says otherwise.",
            tasks: ["medicine", "triggers", "calm", "water"],
            seeDoctor: ["A flare, or new drainage or pain near the anus", "Vomiting with belly swelling, or fever: get urgent care", "Before stopping or changing medicine"],
            sources: ["crohns"]),
        ConditionInfo(
            id: "diverticulitis", name: "Diverticulitis, mild", group: .bowel,
            summary: "An inflamed pouch in the colon wall. It needs a clinician's diagnosis.",
            course: .heals(7...14),
            courseNote: "Mild cases often start improving in 2 to 3 days and typically recover in about a week. A follow-up colonoscopy is often advised 6 to 8 weeks later.",
            tasks: ["medicine", "rest", "water"],
            seeDoctor: ["No better after 2 to 3 days of treatment", "Worsening pain, fever or vomiting: get urgent care", "Any bleeding"],
            sources: ["diverticulitis", "diverticular"]),
        ConditionInfo(
            id: "diverticulosis", name: "Diverticulosis", group: .bowel,
            summary: "Small pouches in the colon wall that usually cause no symptoms.",
            course: .ongoing, courseNote: "The pouches stay, but most people never have trouble. You don't need to avoid nuts, seeds or popcorn.",
            tasks: ["fiber", "water", "move"],
            seeDoctor: ["Constant lower belly pain or fever", "Bleeding from the rectum: get urgent care if heavy"],
            sources: ["diverticular"]),
        ConditionInfo(
            id: "cancer", name: "Bowel cancer, in treatment", group: .bowel,
            summary: "Motil can keep a clear record for your care team. It doesn't replace their plan.",
            course: .clinicianLed, courseNote: "Every plan is different, so the app gives no estimate. Bring your exported log to appointments.",
            tasks: ["medicine", "triggers", "rest"],
            seeDoctor: ["Fever during chemotherapy: call your team right away", "Bleeding, vomiting or no gas or stool", "Any symptom your team told you to report"],
            sources: ["diarrhea", "constipation"]),
        ConditionInfo(
            id: "celiac", name: "Celiac disease", group: .upper,
            summary: "Gluten triggers an immune reaction that damages the small intestine.",
            course: .ongoing, courseNote: "Symptoms often ease within weeks on a gluten-free diet. The lining heals more slowly, often over months to years, and in some adults not fully. The diet is lifelong.",
            tasks: ["glutenfree", "triggers", "medicine"],
            seeDoctor: ["Symptoms continue despite a strict diet", "Weight loss or anemia"],
            sources: ["celiac", "celiacheal"]),
        Lactose.adults,
        ConditionInfo(
            id: "gerd", name: "Acid reflux (GERD)", group: .upper,
            summary: "Stomach contents flow back into the food pipe.",
            course: .ongoing, courseNote: "Reflux is usually managed with habits and medicine rather than cured.",
            tasks: ["latemeal", "triggers", "medicine"],
            seeDoctor: ["Trouble swallowing, vomiting blood or black stool: get urgent care", "Chest pain: call emergency services", "Symptoms that persist with medicine"],
            sources: ["gerd"]),
        ConditionInfo(
            id: "ulcer", name: "Stomach or duodenal ulcer", group: .upper,
            summary: "A sore in the lining, usually from H. pylori infection or NSAID painkillers.",
            course: .heals(28...56),
            courseNote: "Many heal within 4 to 6 weeks of treatment, and courses run up to 8 weeks. Finish the whole course, even if you feel better.",
            startLabel: "When did treatment start?",
            tasks: ["medicine", "nonsaid", "triggers"],
            seeDoctor: ["Black or bloody stool, vomiting blood, or sudden severe pain: call emergency services", "Symptoms after finishing treatment"],
            sources: ["ulcer"]),
    ]

    static func translated(_ info: ConditionInfo) -> ConditionInfo {
        var item = info
        item.name = tr(key: item.name)
        item.summary = tr(key: item.summary)
        item.courseNote = tr(key: item.courseNote)
        item.startLabel = tr(key: item.startLabel)
        item.seeDoctor = item.seeDoctor.map { tr(key: $0) }
        item.tips = item.tips.map { tr(key: $0) }
        return item
    }

    private static let shownOther = PerLanguage { translated(englishOther) }
    static var other: ConditionInfo { shownOther.value }
    private static let englishOther = ConditionInfo(
        id: "other", name: "Something else", group: .bowel,
        summary: "A condition that isn't on the list. You can still track symptoms, medicine and calm days.",
        course: .clinicianLed, courseNote: "The app has no recovery range for this. If your clinician gave you a date, add it and the app will track towards it.",
        tasks: ["medicine", "triggers", "water"],
        seeDoctor: ["Bleeding, fever, severe pain or weight loss", "Symptoms that are new or getting worse"],
        sources: ["diarrhea", "constipation"])
}
