import Foundation

struct MedicationInfo: Identifiable, Equatable {
    var id: String
    var name: String
    var purpose: String
    var howTo: [String]
    var caution: [String]
    /// Usual pull on stool form in Bristol steps, used by the forecast.
    var pull: Double = 0
    var color: StoolColor?
    /// Self-care limit printed on over-the-counter labels, in days.
    var selfCareLimit: Int?
    var sources: [String] = []
}

/// General label information. The app never suggests a dose: people enter their own from the label or prescription.
enum MedicationLibrary {
    private static let index = PerLanguage { Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) }) }
    static var byID: [String: MedicationInfo] { index.value }

    /// Applied to the skin rather than swallowed. Listed separately so they are easy to find.
    static let topical: Set<String> = ["hydrocortisone", "witchhazel", "lidocaine", "nitroglycerin", "ccb", "imiquimod",
                                       "povidone", "barrier", "phenylephrine", "antifungal", "antibioticointment"]

    private static let shown = PerLanguage { english.map { item in
        var item = item
        item.name = tr(key: item.name)
        item.purpose = tr(key: item.purpose)
        item.howTo = item.howTo.map { tr(key: $0) }
        item.caution = item.caution.map { tr(key: $0) }
        return item
    } }
    static var all: [MedicationInfo] { shown.value }
    private static let english: [MedicationInfo] = [
        MedicationInfo(
            id: "hydrocortisone", name: "Hydrocortisone hemorrhoid cream",
            purpose: "Calms swelling and itching around the anus.",
            howTo: ["Clean gently with warm water and pat dry first.", "Apply a thin layer to the outside only, unless your product comes with an applicator and says otherwise.", "Wash your hands before and after."],
            caution: ["Stop and ask a doctor if it hasn't helped within 7 days.", "Longer use can thin the skin.", "Get advice if you are bleeding."],
            selfCareLimit: 7, sources: ["hcr", "hem"]),
        MedicationInfo(
            id: "witchhazel", name: "Witch hazel pads",
            purpose: "Soothes itching and burning.",
            howTo: ["Pat, don't rub.", "Use after a movement, then let the skin dry."],
            caution: ["Ask a doctor if there is no improvement after 7 days."],
            selfCareLimit: 7, sources: ["hem"]),
        MedicationInfo(
            id: "lidocaine", name: "Lidocaine cream",
            purpose: "Numbs pain for a short time.",
            howTo: ["Use the smallest amount that helps, on the outside.", "Some people apply it shortly before a movement. Ask your pharmacist if that suits you."],
            caution: ["Don't exceed the label amount: too much can reach the bloodstream.", "Stop if you get a rash or more irritation."],
            selfCareLimit: 7, sources: ["hem"]),
        MedicationInfo(
            id: "nitroglycerin", name: "Nitroglycerin ointment",
            purpose: "Relaxes the anal muscle so a chronic fissure can heal.",
            howTo: ["Measure the dose exactly as prescribed.", "Wear a finger cot or glove and wash your hands afterwards.", "Stand up slowly after applying."],
            caution: ["Never combine with sildenafil, tadalafil or vardenafil. Blood pressure can drop dangerously.", "Headache is common, especially early on. Tell your prescriber if it is hard to manage.", "Get help if you faint."],
            sources: ["rectiv", "fissureguide"]),
        MedicationInfo(
            id: "ccb", name: "Diltiazem or nifedipine ointment",
            purpose: "Relaxes the anal muscle so a fissure can heal. Causes fewer headaches than nitroglycerin.",
            howTo: ["Apply as prescribed, even once the pain fades.", "Courses often last 6 to 8 weeks.", "Wash your hands afterwards."],
            caution: ["Stop and call your prescriber if you get a rash or itching.", "Tell them about blood pressure medicines you take."],
            sources: ["fissureguide"]),
        MedicationInfo(
            id: "psyllium", name: "Psyllium or fiber supplement",
            purpose: "Holds water in stool so it is bulky, soft and easier to pass.",
            howTo: ["Mix with a full glass of water and drink it right away. Never swallow it dry.", "Start low and build up over a couple of weeks.", "Leave a gap from other medicines. Your pharmacist can tell you how long."],
            caution: ["Don't use it if you have trouble swallowing or a narrowed bowel.", "Expect some gas at first."],
            sources: ["fiber", "constipation"]),
        MedicationInfo(
            id: "peg", name: "Polyethylene glycol (PEG 3350)",
            purpose: "Draws water into stool to soften it.",
            howTo: ["Dissolve it fully in a drink before taking it.", "It can take 1 to 3 days to work."],
            caution: ["Don't use it for more than 7 days unless a doctor tells you to.", "Ask first if you have kidney disease."],
            pull: 0.8, selfCareLimit: 7, sources: ["peg", "constipation"]),
        MedicationInfo(
            id: "docusate", name: "Docusate stool softener",
            purpose: "Helps fluids mix into stool.",
            howTo: ["Take with a full glass of water."],
            caution: ["Don't take it with mineral oil.", "Ask a doctor before using it for more than 7 days."],
            pull: 0.2, selfCareLimit: 7, sources: ["constipation", "hem"]),
        MedicationInfo(
            id: "stimulant", name: "Senna or bisacodyl",
            purpose: "Makes the bowel muscles squeeze.",
            howTo: ["Tablets take about 6 to 12 hours, so many people take them at bedtime."],
            caution: ["Can cause cramps.", "Not for more than 7 days without medical advice.", "Don't take it with severe belly pain or vomiting."],
            pull: 1.2, selfCareLimit: 7, sources: ["laxatives", "constipation"]),
        MedicationInfo(
            id: "loperamide", name: "Loperamide",
            purpose: "Slows the gut to reduce diarrhea.",
            howTo: ["Follow the label and never go over the daily maximum.", "Keep replacing fluids: it doesn't treat dehydration."],
            caution: ["Don't use it if stool is bloody or black.", "Ask a doctor first if you have a fever.", "Stop and call a doctor if diarrhea lasts more than 2 days.", "High doses can cause dangerous heart rhythm problems."],
            pull: -1.2, selfCareLimit: 2, sources: ["loperamide"]),
        MedicationInfo(
            id: "bismuth", name: "Bismuth subsalicylate",
            purpose: "Eases diarrhea, nausea and upset stomach.",
            howTo: ["Shake liquid well. Chew tablets fully."],
            caution: ["It can harmlessly turn your stool and tongue black for a few days.", "Don't take it if you are allergic to aspirin or other salicylates.", "Not for children or teens with flu or chickenpox.", "Ask first if you take blood thinners."],
            pull: -0.4, color: .black, selfCareLimit: 2, sources: ["bismuth"]),
        MedicationInfo(
            id: "ors", name: "Oral rehydration solution",
            purpose: "Replaces water and salts lost through diarrhea.",
            howTo: ["Mix with exactly the amount of clean water on the packet.", "Take small, frequent sips if you feel sick."],
            caution: ["Get care if you can't keep fluids down, pass little urine, or feel faint."],
            sources: ["gastro"]),
        MedicationInfo(
            id: "iron", name: "Iron supplement",
            purpose: "Treats or prevents low iron.",
            howTo: ["Often absorbed best on an empty stomach. Take it with food if it upsets you.", "Keep it apart from tea, coffee, dairy and antacids."],
            caution: ["It commonly makes stool dark green or black and can constipate.", "Tarry, sticky black stool still needs a call to your doctor."],
            pull: -0.4, color: .black, sources: ["color"]),
        MedicationInfo(
            id: "ppi", name: "Acid reducer (omeprazole and similar)",
            purpose: "Lowers stomach acid so ulcers and reflux can settle.",
            howTo: ["Usually taken before a meal, often breakfast.", "Swallow capsules whole."],
            caution: ["Without a prescription, don't take a course longer than 14 days unless a doctor tells you to.", "Report black stool or trouble swallowing."],
            selfCareLimit: 14, sources: ["ulcer", "gerd"]),
        MedicationInfo(
            id: "antibiotic", name: "Antibiotic",
            purpose: "Treats a bacterial infection.",
            howTo: ["Take it at even intervals and finish the course your prescriber gave you."],
            caution: ["Loose stool is common. Call your prescriber for watery, bloody or severe diarrhea, even weeks later.", "Get emergency help for swelling, hives or trouble breathing.", "Ask whether alcohol, dairy or antacids matter for yours."],
            pull: 0.6, sources: ["ulcer"]),
        MedicationInfo(
            id: "mesalamine", name: "Mesalamine",
            purpose: "Controls inflammation in ulcerative colitis.",
            howTo: ["Swallow tablets whole.", "Enemas and suppositories work best at bedtime, after using the toilet."],
            caution: ["Keep taking it in remission unless your team says otherwise.", "Call your team if cramps, fever or bloody diarrhea get worse after starting."],
            sources: ["uc"]),
        MedicationInfo(
            id: "steroid", name: "Prednisone or budesonide",
            purpose: "Brings an IBD flare under control quickly.",
            howTo: ["Take it in the morning with food, unless told otherwise.", "Follow the step-down schedule exactly."],
            caution: ["Never stop suddenly. Your body needs time to adjust.", "Report fever, mood changes or high blood sugar."],
            sources: ["uc", "crohns"]),
        MedicationInfo(
            id: "biologic", name: "Biologic or immune medicine",
            purpose: "Targets the immune signals behind IBD.",
            howTo: ["Keep injections or infusions on schedule.", "Store pens the way the leaflet says."],
            caution: ["Call your team about any fever or infection.", "Ask before getting live vaccines."],
            sources: ["uc", "crohns"]),
        MedicationInfo(
            id: "antispasmodic", name: "Antispasmodic or peppermint oil",
            purpose: "Eases cramping in IBS.",
            howTo: ["Swallow coated peppermint capsules whole, before meals."],
            caution: ["Some prescription types cause dry mouth, drowsiness or constipation.", "Peppermint oil can worsen reflux."],
            pull: -0.2, sources: ["ibs"]),
        MedicationInfo(
            id: "pinwormmed", name: "Pinworm medicine",
            purpose: "Kills adult pinworms. Examples are pyrantel, albendazole and mebendazole.",
            howTo: ["Take the first dose, then the second one two weeks later.", "Treat everyone in the household at the same time."],
            caution: ["It doesn't kill eggs, so the second dose matters.", "Ask a clinician first if you are pregnant or the patient is under 2."],
            sources: ["pinworm"]),
        MedicationInfo(
            id: "imiquimod", name: "Imiquimod cream",
            purpose: "Helps the immune system clear external warts.",
            howTo: ["Apply at bedtime on the days your label says, then wash it off in the morning.", "Use it only on the outside."],
            caution: ["Don't use it inside the anus unless a specialist tells you to.", "Don't use it for more than 16 weeks.", "Redness is common. Stop and call if the skin blisters or breaks.", "Ask first if you are pregnant."],
            sources: ["warts"]),
        MedicationInfo(
            id: "povidone", name: "Povidone-iodine (Betadine)",
            purpose: "An antiseptic that lowers germs on skin and minor wounds.",
            howTo: ["Use it on the outside only, the way your label or clinician says.", "Ask your surgeon before using it on a surgical wound or adding it to a sitz bath. Plain warm water is the usual advice.", "It can leave brown stains on skin and paper, which can look like blood or stool."],
            caution: ["Don't use it if you are allergic to iodine.", "Don't use it for more than 1 week, on deep wounds or over large areas unless a doctor tells you to.", "Stop and get advice if redness, pain or irritation grows.", "Ask first if you are pregnant, breastfeeding or have a thyroid problem.", "It doesn't treat an abscess, which has to be drained."],
            selfCareLimit: 7, sources: ["povidone"]),
        MedicationInfo(
            id: "barrier", name: "Zinc oxide or petroleum jelly",
            purpose: "Protects sore skin from moisture and stool.",
            howTo: ["Clean gently and pat dry first.", "Apply a thin layer to the outside after movements."],
            caution: ["Check labels before layering it with another cream. It can keep the other one from reaching the skin.", "Get checked if itching or soreness doesn't settle."],
            sources: ["barrier", "itch"]),
        MedicationInfo(
            id: "phenylephrine", name: "Phenylephrine hemorrhoid ointment",
            purpose: "Shrinks swollen hemorrhoid tissue for a while.",
            howTo: ["Clean gently and pat dry first.", "Apply as the label says."],
            caution: ["Ask a doctor first if you have heart disease, high blood pressure, thyroid disease, diabetes or trouble urinating from an enlarged prostate.", "Ask first if you take medicine for blood pressure or depression.", "Stop and ask a doctor if you bleed, get worse or aren't better within 7 days."],
            selfCareLimit: 7, sources: ["phenylephrine"]),
        MedicationInfo(
            id: "antifungal", name: "Antifungal cream (clotrimazole and similar)",
            purpose: "Treats yeast and other fungal skin infections.",
            howTo: ["Use a thin layer on clean, dry skin, on the outside only.", "Finish the length on your label, even if it looks better sooner."],
            caution: ["It only helps if the cause is a fungus. Get a diagnosis if you aren't sure.", "See a doctor if it isn't improving after 7 days.", "Stop if it burns or a rash appears."],
            sources: ["clotrimazole"]),
        MedicationInfo(
            id: "antibioticointment", name: "Antibiotic ointment",
            purpose: "Treats or prevents infection in small skin wounds.",
            howTo: ["Use a thin layer on the outside only, as your label or prescription says."],
            caution: ["Without a prescription, don't use it for more than 1 week.", "Neomycin, found in many of these, is a common cause of skin allergy. Stop if itching or a rash gets worse.", "It doesn't treat an abscess or a fistula."],
            selfCareLimit: 7, sources: ["tripleantibiotic"]),
        MedicationInfo(
            id: "flavonoid", name: "Diosmin or flavonoid tablets (Daflon and similar)",
            purpose: "Supports the veins. Studies found less hemorrhoid bleeding.",
            howTo: ["Take it as the label says."],
            caution: ["New or continuing bleeding still needs a check.", "Ask first if you are pregnant or breastfeeding."],
            sources: ["phlebotonics"]),
        MedicationInfo(
            id: "acetaminophen", name: "Acetaminophen (paracetamol)",
            purpose: "Eases pain.",
            howTo: ["Follow your label and never go over its daily limit."],
            caution: ["Too much can damage your liver.", "Many cold and prescription pain medicines contain it too, so check every label.", "Ask first if you have liver disease or drink alcohol often."],
            sources: ["hemdischarge"]),
        MedicationInfo(
            id: "nsaid", name: "Ibuprofen or naproxen",
            purpose: "Eases pain and swelling.",
            howTo: ["Take it with food, as the label says.", "After a procedure, ask your surgeon first."],
            caution: ["It can cause stomach bleeding and kidney problems.", "Ask first if you have had an ulcer, have Crohn's, colitis or kidney disease, are pregnant, or take a blood thinner.", "Black or tarry stool: stop and get care right away."],
            sources: ["hemdischarge"]),
        MedicationInfo(
            id: "opioid", name: "Opioid painkiller",
            purpose: "Treats strong pain, for example after surgery.",
            howTo: ["Use the lowest amount for the shortest time, as prescribed.", "Ask about a laxative to take alongside it."],
            caution: ["Constipation is very common, and straining can hurt a healing wound.", "Don't mix with alcohol or sedatives."],
            pull: -1.0, sources: ["hemop"]),
    ]

    /// Medicines commonly used for a condition, shown as shortcuts when adding one.
    static func common(for conditionID: String) -> [String] {
        switch conditionID {
        case "thrombosed": return ["lidocaine", "docusate", "psyllium", "acetaminophen", "nsaid"]
        case "hem-prolapse", "prolapse", "rectal-ulcer", "rectocele", "dyssynergia", "stenosis": return ["psyllium", "docusate", "peg"]
        case "sphincterotomy", "fistulotomy", "seton", "prolapse-op", "anoplasty", "pilonidal-op": return ["psyllium", "docusate", "acetaminophen", "opioid", "antibiotic", "povidone"]
        case "abscess-new", "pilonidal", "sti", "hidradenitis": return ["antibiotic"]
        case "warts": return ["imiquimod"]
        case "pinworms": return ["pinwormmed"]
        case "impaction": return ["peg", "stimulant", "psyllium"]
        case "proctitis": return ["mesalamine", "antibiotic"]
        case "perianal-crohns": return ["biologic", "antibiotic"]
        case "hemorrhoids": return ["hydrocortisone", "witchhazel", "phenylephrine", "lidocaine", "barrier", "flavonoid", "psyllium", "docusate"]
        case "fissure-acute": return ["psyllium", "lidocaine", "docusate", "peg"]
        case "fissure-chronic": return ["ccb", "nitroglycerin", "psyllium", "lidocaine"]
        case "banding", "hemorrhoidectomy": return ["psyllium", "docusate", "acetaminophen", "opioid", "lidocaine", "povidone"]
        case "abscess", "fistula": return ["antibiotic", "psyllium", "acetaminophen", "opioid", "povidone"]
        case "itch": return ["barrier", "hydrocortisone", "witchhazel"]
        case "skin": return ["antifungal", "barrier", "hydrocortisone", "antibioticointment"]
        case "constipation", "ibs-c": return ["psyllium", "peg", "docusate", "stimulant"]
        case "gastroenteritis": return ["ors", "loperamide", "bismuth"]
        case "ibs-d", "ibs-m": return ["loperamide", "antispasmodic", "psyllium"]
        case "uc": return ["mesalamine", "steroid", "biologic"]
        case "crohns": return ["steroid", "biologic", "iron"]
        case "diverticulitis": return ["antibiotic"]
        case "diverticulosis": return ["psyllium"]
        case "ulcer": return ["ppi", "antibiotic", "bismuth"]
        case "gerd": return ["ppi"]
        case "incontinence": return ["loperamide", "psyllium"]
        case "celiac": return ["iron"]
        default: return []
        }
    }
}
