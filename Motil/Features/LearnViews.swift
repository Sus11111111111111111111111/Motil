import SwiftUI

struct TipsView: View {
    var body: some View {
        Page { ForEach(Tips.all) { TipCard(tip: $0) } }
            .navigationTitle("Tips")
            .navigationBarTitleDisplayMode(.inline)
    }
}

struct SourcesView: View {
    var body: some View {
        Page {
            Text("Health facts in Motil come from the pages below. Research and guidance change, so check with a clinician before acting on something important.")
                .font(.app(.subheadline)).foregroundStyle(.muted)
            Card { SourceLinks(ids: Sources.all.map(\.id)) }
            SectionTitle(text: "What is our own")
            Card {
                BulletList(items: [
                    "The weekly score, the strain estimate and the size of each food's effect are simple formulas made for this app. They haven't been clinically tested.",
                    "The day added to a recovery window after a setback is a rule of thumb.",
                    "Heart rate can't show pain or pushing by itself. It only adds a hint.",
                ], symbol: "function", tint: Theme.accent)
            }
        }
        .navigationTitle("Sources")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct WarningGuideView: View {
    var body: some View {
        Page {
            group("Call emergency services", Theme.bad, "exclamationmark.octagon.fill", [
                "Heavy bleeding from the rectum, or bleeding with dizziness or fainting",
                "Vomiting blood",
                "Sudden, severe belly pain",
                "Not passing gas or stool, with vomiting or a swollen belly",
            ])
            group("Contact a doctor today", Theme.bad, "phone.circle.fill", [
                "Black, tarry stool, or red stool you can't explain with food",
                "Pale or clay-colored stool, especially with yellow skin or eyes or dark urine",
                "Diarrhea for more than 2 days, or with a fever of 102 °F (39 °C) or higher",
                "Under 18: diarrhea for more than 1 day, or any blood in the stool",
                "Signs of dehydration: great thirst, dark urine, dizziness",
                "Severe anal pain, or a painful swelling with fever",
            ])
            group("Book an appointment", Theme.warn, "calendar", [
                "Blood on the paper that is new or keeps coming back",
                "Hemorrhoids that aren't better after 1 week of home care",
                "A change in bowel habit that lasts for weeks",
                "A child who has been constipated for more than 2 weeks. Ask before giving a laxative",
                "Weight loss without trying",
                "Bowel cancer in your close family, or no screening yet once you're 45",
            ])
            Card { SourceLinks(ids: ["diarrhea", "color", "hem", "constipation", "constipationkids"]) }
        }
        .navigationTitle("When to see a doctor")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func group(_ title: String, _ tint: Color, _ symbol: String, _ items: [String]) -> some View {
        VStack(alignment: .leading, spacing: Theme.gap) {
            SectionTitle(text: title)
            Card { BulletList(items: items, symbol: symbol, tint: tint) }
        }
    }
}
