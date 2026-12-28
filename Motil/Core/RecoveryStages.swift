import Foundation

struct RecoveryStage: Identifiable, Equatable {
    var title: String
    var detail: String
    /// Days after the start date. Nil when the steps have no reliable timing.
    var fromDay: Int?
    var id: String { title }
}

/// What recovery tends to look like, step by step, for each anal and rectal condition.
enum RecoveryStages {
    static func stages(for conditionID: String) -> [RecoveryStage] { byID[conditionID] ?? [] }

    /// The stage someone is probably in. Setbacks hold it back the same way they move the window.
    static func currentIndex(_ condition: UserCondition, setbacks: Int, now: Date = Date(), calendar: Calendar = .app) -> Int? {
        let list = stages(for: condition.conditionID)
        guard list.first?.fromDay != nil else { return nil }
        let day = max(0, Day.between(condition.startDate, now, calendar) - min(RecoveryEngine.maximumShift, setbacks))
        return list.lastIndex { ($0.fromDay ?? .max) <= day }
    }

    private static func t(_ day: Int, _ title: String, _ detail: String) -> RecoveryStage { .init(title: title, detail: detail, fromDay: day) }
    private static func s(_ title: String, _ detail: String) -> RecoveryStage { .init(title: title, detail: detail, fromDay: nil) }

    private static let shown = PerLanguage {
        english.mapValues { $0.map { RecoveryStage(title: tr(key: $0.title), detail: tr(key: $0.detail), fromDay: $0.fromDay) } }
    }
    static var byID: [String: [RecoveryStage]] { shown.value }
    private static let english: [String: [RecoveryStage]] = [
        "hemorrhoids": [
            t(0, "Calm the flare", "Swelling and soreness are at their worst. Warm baths, soft stool and short visits help most."),
            t(3, "Easing", "Pain and itching should be fading. Keep the fiber going."),
            t(7, "Check in", "Most flares are better by now. If yours isn't, see a doctor."),
            t(14, "Prevent the next one", "Short sits and soft stool are what keep hemorrhoids quiet."),
        ],
        "thrombosed": [
            t(0, "Peak pain", "The first 2 days hurt most. Removal helps most within 72 hours, so ask early."),
            t(4, "Pain settles", "The sharp pain fades, but the lump is still there. That's expected."),
            t(7, "Lump shrinks", "Your body absorbs the clot over several weeks."),
            t(28, "What's left", "A small soft skin tag may stay. A hard lump should be checked."),
        ],
        "hem-prolapse": [
            s("Soften and shorten", "Fiber, water and visits under 5 minutes ease bulging and bleeding."),
            s("Get it graded", "A clinician looks at how far they come out and whether they go back."),
            s("Treat if needed", "Banding or another office procedure, or surgery for larger ones."),
            s("Protect the result", "The same daily habits lower the chance of new ones."),
        ],
        "banding": [
            t(0, "First days", "Pressure, a dull ache or an urge to go is common. Don't push."),
            t(7, "Band falls off", "The hemorrhoid usually drops off around now. Light bleeding can happen."),
            t(14, "Site heals", "Keep stool soft and avoid heavy lifting until about 3 weeks."),
            t(21, "Review", "You may need another session, often 6 to 8 weeks later."),
        ],
        "hemorrhoidectomy": [
            t(0, "Toughest week", "First movements can hurt. Take pain relief and stool softeners as prescribed."),
            t(7, "Turning the corner", "Pain eases bit by bit. Some bleeding or fluid is still common."),
            t(14, "Back to routine", "Many people return to normal days between 2 and 4 weeks."),
            t(28, "Full healing", "Hard exercise often waits until 6 to 8 weeks. Ask your surgeon."),
        ],
        "fissure-acute": [
            t(0, "Protect the tear", "Every hard stool can reopen it. Keep stool soft and soak after each movement."),
            t(14, "Healing edges", "Pain after movements gets shorter. Keep going, even if it feels healed."),
            t(28, "Closing", "Many have healed by now. If yours still hurts, see a doctor about ointments."),
            t(56, "Now chronic", "Past 8 weeks it usually needs prescription treatment."),
        ],
        "fissure-chronic": [
            t(0, "Relax the muscle", "Ointment brings blood back to the tear. Use it on schedule."),
            t(14, "Less spasm", "Pain after movements should be easing. The tear is still open."),
            t(42, "Check healing", "Many courses end at 6 to 8 weeks. Have it looked at."),
            t(84, "Next options", "Not healed? Surgery has much higher success rates than ointment."),
        ],
        "sphincterotomy": [
            t(0, "First days", "The old spasm pain often eases quickly. Spots of blood are normal."),
            t(7, "Back to work", "Most people return within 1 to 2 weeks."),
            t(14, "Fissure closes", "Most close between 2 and 4 weeks. Keep stool soft."),
            t(42, "Fully healed", "If you still leak gas or stool, tell your surgeon."),
        ],
        "abscess-new": [
            s("Be seen today", "Antibiotics alone usually aren't enough."),
            s("Drainage", "A small cut lets the pus out, and the pressure pain drops quickly."),
            s("Switch your plan", "Add \u{201C}Anal abscess, after drainage\u{201D} here and mark this one resolved."),
        ],
        "abscess": [
            t(0, "Draining", "Fluid and a little blood are normal. Soak and change dressings as told."),
            t(14, "Fistula check", "Your clinician often looks for a tunnel 2 to 3 weeks after drainage."),
            t(21, "Closing up", "The wound fills in from the bottom. Drainage should be fading."),
            t(56, "Should be healed", "Still draining? That can mean a fistula, so book a visit."),
        ],
        "fistula": [
            s("Map it", "An exam or MRI shows the path and how much muscle it crosses."),
            s("Settle infection", "Any abscess is drained first. A seton may stay in for weeks."),
            s("Repair", "Fistulotomy for simple ones. LIFT, a flap or other methods protect muscle in complex ones."),
            s("Heal and follow up", "Add \u{201C}After fistula surgery\u{201D} here once you've had it."),
        ],
        "seton": [
            s("Settling in", "Mild discomfort and daily drainage are expected. Soak and wear a pad."),
            s("Draining phase", "Often 6 weeks or longer. Drainage means it is doing its job."),
            s("Next step", "Your surgeon removes it, replaces it or plans the repair."),
        ],
        "fistulotomy": [
            t(0, "Sore and draining", "Some blood and fluid are normal. Soaks keep it clean."),
            t(7, "Moving again", "Most people return to work in 1 to 2 weeks."),
            t(21, "Filling in", "The wound heals from the inside out, so slow is fine."),
            t(42, "Final healing", "Simple ones may be closed. Larger ones can take several months."),
        ],
        "itch": [
            t(0, "Break the cycle", "Stop soap, wipes and scratching. Rinse and pat dry."),
            t(7, "Some relief", "Most people feel better within a week."),
            t(21, "Not better?", "If it hasn't improved after 3 to 4 weeks, see a doctor."),
            t(30, "Keep it gone", "Stay with gentle cleaning. It can return."),
        ],
        "incontinence": [
            s("Find the cause", "Loose stool, muscle or nerve problems each need something different."),
            s("Firm up stool", "Fiber or medicine often helps first."),
            s("Train the muscles", "Pelvic floor exercises and biofeedback build control over weeks to months."),
            s("More options", "Nerve stimulation and procedures exist if this isn't enough."),
        ],
        "skin-tags": [
            s("Have it checked once", "Other growths can look like tags."),
            s("Leave it or remove it", "Most need nothing. Removal is a small office procedure."),
            s("After removal", "Usual activities in about a week. Keep it clean and stool soft."),
        ],
        "warts": [
            t(0, "Start treatment", "Mild redness is common with creams. Stop and call if the skin breaks."),
            t(28, "Early change", "Some warts shrink or fall away."),
            t(56, "Often clear", "Many people using cream are clear by 8 to 10 weeks."),
            t(112, "Review", "Creams stop at 16 weeks. If warts remain, ask about freezing or removal."),
        ],
        "sti": [
            s("Test", "Swabs and blood tests show exactly what to treat."),
            s("Treat", "Take every dose. Avoid sex until your clinician says it is safe."),
            s("Tell partners", "Otherwise it can come straight back."),
            s("Retest", "Your clinic will tell you when."),
        ],
        "proctitis": [
            s("Find the cause", "Infection, radiation, colitis and others are treated differently."),
            s("Calm the lining", "Antibiotics, antivirals or anti-inflammatory medicine, often used in the rectum."),
            s("Watch the trend", "Less urgency, mucus and blood means it is working."),
            s("Stay well", "Colitis-related proctitis needs ongoing treatment to stay quiet."),
        ],
        "prolapse": [
            s("Limit straining", "Soft stool and short visits slow it down."),
            s("Plan surgery", "Repair can go through the belly or the anus. Ask which suits you."),
            s("Recover", "Add \u{201C}After rectal prolapse surgery\u{201D} here once it's done."),
        ],
        "prolapse-op": [
            t(0, "First weeks", "Rest, short walks and no straining at all."),
            t(28, "Usual activities", "Most people are back between 4 and 6 weeks."),
            t(42, "Building up", "Heavy lifting still waits. Follow your surgeon's limit."),
            t(90, "Recovered", "Bowel habits can keep improving for months."),
        ],
        "pilonidal": [
            s("Keep it clean and dry", "Ask whether removing hair nearby would help."),
            s("Treat infection", "A painful swelling has to be drained."),
            s("Fix the cause", "Surgery is an option if it keeps coming back."),
        ],
        "pilonidal-op": [
            s("Early days", "Avoid long sitting. Keep the dressing dry and clean."),
            s("Wound care", "Open wounds need regular dressing changes. Stitched ones need checks for infection."),
            s("Closed", "Your team confirms when it has healed."),
            s("Prevent return", "Keep the crease clean and hair-free, as advised."),
        ],
        "stenosis": [
            s("Soften", "Fiber and stool softeners make each movement easier."),
            s("Stretch gently", "Dilation is gradual. Use only the size and schedule you were given."),
            s("Reassess", "If it stays tight, anoplasty can widen it."),
        ],
        "anoplasty": [
            t(0, "Protect the repair", "Soft stool, soaks and pain relief as prescribed."),
            t(14, "Settling", "Soreness fades. Do dilations if you were told to."),
            t(28, "Healing well", "Most people heal between 4 and 8 weeks."),
            t(56, "Review", "Ask how long to continue dilation."),
        ],
        "rectal-ulcer": [
            s("Stop straining", "Leave after 5 minutes, even if you feel you aren't done."),
            s("Retrain", "Biofeedback teaches the muscles to relax."),
            s("Medicine", "Rectal treatments help some people."),
            s("Recheck", "A repeat look confirms healing."),
        ],
        "fugax": [
            s("During an attack", "Warm water, passing gas or gentle pressure can help. It will pass."),
            s("Between attacks", "Note stress, sleep and meals to find triggers."),
            s("If frequent", "Ask a clinician about treatment options."),
        ],
        "levator": [
            s("Rule out other causes", "An exam looks for tenderness in the muscle."),
            s("Ease the muscle", "Warm soaks and less sitting."),
            s("Biofeedback", "The treatment with the best evidence."),
        ],
        "dyssynergia": [
            s("Confirm it", "A pressure or balloon test shows the muscle pattern."),
            s("Biofeedback course", "Trials used about 5 weekly sessions."),
            s("Practice daily", "Raise your feet, breathe out and let the belly soften."),
            s("Review at 6 months", "Most who respond keep the benefit."),
        ],
        "rectocele": [
            s("Ease emptying", "Soft stool, raised feet, no pushing."),
            s("Support", "Pelvic floor training or a pessary."),
            s("Repair if needed", "Recovery takes about 3 to 6 weeks."),
        ],
        "impaction": [
            s("Clear it", "A clinician uses enemas, medicine or removes it by hand."),
            s("Empty fully", "You may need laxatives for a while afterwards."),
            s("Prevent it", "Daily fiber, fluids, movement and a regular toilet time."),
        ],
        "pinworms": [
            t(0, "First dose", "Treat the household together. Wash bedding hot today."),
            t(14, "Second dose", "This kills worms that hatched since the first one. Don't skip it."),
            t(28, "Finished", "You can ease off the extra hygiene. If itching returns, treat again."),
        ],
        "skin": [
            s("Get a diagnosis", "A look, and sometimes a swab, tells yeast from eczema or psoriasis."),
            s("Use the right cream", "Follow the length you were given, then stop."),
            s("Protect the skin", "Rinse, pat dry, cotton underwear, no scented products."),
        ],
        "hidradenitis": [
            s("Calm the flare", "Warm compresses and loose clothing. Don't squeeze."),
            s("Control it", "Prescription treatment lowers how often flares return."),
            s("Long term", "Ask about surgery for tunnels, and support to stop smoking."),
        ],
        "perianal-crohns": [
            s("Drain any infection", "This comes before stronger medicine."),
            s("Control inflammation", "Biologic medicine is often used."),
            s("Heal the tract", "A seton or repair may follow once things are quiet."),
            s("Maintain", "Staying on treatment lowers the chance of return."),
        ],
        "hsil": [
            s("Look closely", "A magnified exam finds the exact areas."),
            s("Treat or watch", "Areas can be treated in the office."),
            s("Repeat checks", "It can return, so follow-up is part of the treatment."),
        ],
        "anal-cancer": [
            s("During treatment", "Log pain, bleeding and stool so your team can adjust care."),
            s("Skin and bowel care", "Ask for help early with soreness or diarrhea."),
            s("After treatment", "Healing continues for months. Keep every follow-up."),
        ],
    ]
}
