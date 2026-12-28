import SwiftUI

struct TipsView: View {
    var body: some View {
        Page { ForEach(Tips.all) { TipCard(tip: $0) } }
            .screen(tr("Tips"))
    }
}

struct SourcesView: View {
    var body: some View {
        Page {
            Text(tr("Health facts in Motil come from the pages below. Research and guidance change, so check with a clinician before acting on something important."))
                .font(.app(.subheadline)).foregroundStyle(.muted)
            Card { SourceLinks(ids: Sources.all.map(\.id)) }
            SectionTitle(text: tr("What is our own"))
            Card {
                BulletList(items: [
                    tr("The weekly score, the strain estimate and the size of each food's effect are simple formulas made for this app. They haven't been clinically tested."),
                    tr("The day added to a recovery window after a setback is a rule of thumb."),
                    tr("Heart rate can't show pain or pushing by itself. It only adds a hint."),
                ], symbol: "sigma", tint: Theme.accent)
            }
        }
        .screen(tr("Sources"))
    }
}

struct WarningGuideView: View {
    var body: some View {
        Page {
            group(tr("Call emergency services"), Theme.bad, "octagon-alert", [
                tr("Heavy bleeding from the rectum, or bleeding with dizziness or fainting"),
                tr("Vomiting blood"),
                tr("Sudden, severe belly pain"),
                tr("Not passing gas or stool, with vomiting or a swollen belly"),
            ])
            group(tr("Contact a doctor today"), Theme.bad, "phone", [
                tr("Black, tarry stool, or red stool you can't explain with food"),
                tr("Pale or clay-colored stool, especially with yellow skin or eyes or dark urine"),
                tr("Diarrhea for more than 2 days, or with a fever of 102 °F (39 °C) or higher"),
                tr("Under 18: diarrhea for more than 1 day, or any blood in the stool"),
                tr("Signs of dehydration: great thirst, dark urine, dizziness"),
                tr("Severe anal pain, or a painful swelling with fever"),
            ])
            group(tr("Book an appointment"), Theme.warn, "calendar", [
                tr("Blood on the paper that is new or keeps coming back"),
                tr("Hemorrhoids that aren't better after 1 week of home care"),
                tr("A change in bowel habit that lasts for weeks"),
                tr("A child who has been constipated for more than 2 weeks. Ask before giving a laxative"),
                tr("Weight loss without trying"),
                tr("Bowel cancer in your close family, or no screening yet once you're 45"),
            ])
            Card { SourceLinks(ids: ["diarrhea", "color", "hem", "constipation", "constipationkids"]) }
        }
        .screen(tr("When to see a doctor"))
    }

    private func group(_ title: String, _ tint: Color, _ symbol: String, _ items: [String]) -> some View {
        VStack(alignment: .leading, spacing: Theme.gap) {
            SectionTitle(text: title)
            Card { BulletList(items: items, symbol: symbol, tint: tint) }
        }
    }
}
