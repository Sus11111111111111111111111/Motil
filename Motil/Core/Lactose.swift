import Foundation

/// Lactose intolerance means something different at each age, so there are four versions.
enum Lactose {
    static let newborns = ConditionInfo(
        id: "baby-lactose-newborn", name: "Lactose intolerance, newborn", group: .upper,
        summary: "True lactose intolerance is very rare in the first weeks. Breast milk is naturally full of lactose, and almost every full-term newborn digests it well.",
        course: .clinicianLed,
        courseNote: "Babies born before about 34 weeks may make too little lactase at first, and that improves as they mature. Being born without lactase is very rare. It causes severe watery diarrhea from the first feeds and needs a special formula from a specialist.",
        tasks: ["baby-feeds", "baby-count", "baby-gentle", "baby-barrier"],
        seeDoctor: ["Watery diarrhea from the first days of life: call the same day", "Vomiting, yellow skin, feeding badly or unusual sleepiness: get urgent care", "Fewer than 6 wet diapers a day after day 5", "Not back to birth weight by 2 weeks"],
        sources: ["lactosenewborn", "lactosegenes", "galactosemia", "lactosechildren"],
        tips: ["Keep breastfeeding, or keep the formula you use, unless your baby's doctor tells you to change.",
               "Don't switch to lactose-free, plant or homemade milk on your own.",
               "Lots of gas and frothy green stool in a baby who gains weight well can be lactose overload. Ask a midwife or breastfeeding adviser to look at how feeds are going.",
               "Blood or mucus in the stool points more towards milk protein allergy, which is a different problem.",
               "Galactosemia isn't lactose intolerance. Babies who have it become very ill on breast milk and ordinary formula. Many countries test for it after birth, so ask if your baby was tested."])

    static let infants = ConditionInfo(
        id: "baby-lactose-infant", name: "Lactose intolerance, 1 month to 2 years", group: .upper,
        summary: "At this age it is usually temporary. A stomach bug can use up lactase for a while, so milk brings watery, sour-smelling stool, gas and a sore bottom.",
        course: .heals(14...56),
        courseNote: "It usually settles within about 8 weeks, as the lining of the gut heals. The lasting, inherited kind usually doesn't show until after the toddler years.",
        startLabel: "When did the diarrhea start?",
        tasks: ["baby-feeds", "baby-count", "baby-barrier", "baby-gentle"],
        seeDoctor: ["Fewer wet diapers, a dry mouth or no tears", "Blood or mucus in the stool, eczema or repeated vomiting", "Losing weight or not gaining", "Still there after 8 weeks, or back as soon as milk returns"],
        sources: ["lactosesecondary", "lactosechildren", "lactosenewborn"],
        tips: ["Keep breastfeeding. The parent who breastfeeds doesn't need to give up lactose.",
               "With formula, ask your child's doctor before changing. A lactose-free formula may help for up to 8 weeks, then the usual one is tried again.",
               "From 6 months, yogurt and hard cheese are often easier than milk.",
               "Don't use rice, almond or homemade drinks in place of breast milk or formula.",
               "Lactose-free milk doesn't help with a milk allergy, because it still has milk protein."])

    static let minors = ConditionInfo(
        id: "lactose", name: "Lactose intolerance", group: .upper,
        summary: "As some children grow, their body makes less lactase. Milk then brings gas, cramps or loose stool within a few hours.",
        course: .ongoing,
        courseNote: "It often shows up in the school or teen years and runs in families. It isn't dangerous, but growing bones still need calcium and vitamin D.",
        tasks: ["lactosefree", "triggers"],
        seeDoctor: ["Growing slowly or losing weight", "Blood in the stool, fever, or pain that wakes you at night", "Symptoms that go on without lactose", "Hives, swelling or trouble breathing after milk: that's an allergy, so get emergency help"],
        sources: ["lactosechildren", "lactosediet", "calcium"],
        tips: ["Don't cut out all dairy without a doctor or dietitian. Find the amount that feels fine, and have it with food.",
               "Calcium needed each day: 1,000 mg at ages 4 to 8, and 1,300 mg at ages 9 to 18.",
               "Lactose-free milk, yogurt, hard cheese, fortified soy drinks, tofu, canned fish with bones and broccoli all give calcium.",
               "Lactase drops or tablets can help before milk. Ask a doctor or pharmacist how much fits your age.",
               "Tell the school or the friend you're eating with. It's common, and nothing to be embarrassed about."])

    static let adults = ConditionInfo(
        id: "lactose", name: "Lactose intolerance", group: .upper,
        summary: "Lactose isn't fully digested, which can cause gas, cramps and loose stool within a few hours of dairy.",
        course: .ongoing, courseNote: "It is usually long-term but easy to manage. Many people can still have small amounts.",
        tasks: ["lactosefree", "triggers"],
        seeDoctor: ["Symptoms continue without lactose", "Weight loss or blood in stool", "It started suddenly after age 50 or after another illness"],
        sources: ["lactose", "lactosediet", "lactosebook", "calcium"],
        tips: ["Many adults manage up to about 12 to 15 grams a day, roughly a cup of milk, best with a meal.",
               "Hard cheese, yogurt with live cultures and lactose-free milk are usually easier.",
               "Take lactase tablets with the first bite or sip of dairy, not afterwards.",
               "Calcium needed each day: 1,000 mg for most adults, and 1,200 mg for women over 50 and everyone over 70.",
               "Lactose hides in bread, soups, sauces and some tablets. Ask a pharmacist about your medicines.",
               "When it starts in adulthood, celiac disease, Crohn's disease or an infection can be behind it, so mention it to a doctor."])
}
