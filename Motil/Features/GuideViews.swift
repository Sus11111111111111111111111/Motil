import SwiftUI

/// The way into the condition guides: one row for each part of the body.
struct GuideLinks: View {
    var list: [ConditionInfo]
    /// The child's age in months, when these are the baby guides.
    var months: Int?

    var body: some View {
        Card {
            VStack(spacing: 16) {
                ForEach(ConditionInfo.Group.allCases) { group in
                    let count = list.filter { $0.group == group }.count
                    if group != ConditionInfo.Group.allCases.first { Hairline() }
                    NavigationLink { GuideListView(list: list, months: months, group: group) } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(group.title).font(.app(.body, .medium))
                                Text(tr("\(count) guides")).font(.app(.footnote)).foregroundStyle(.muted)
                            }
                            .multilineTextAlignment(.leading)
                            Spacer()
                            ArrowDot()
                        }
                        .contentShape(Rectangle())
                    }
                }
            }
            .buttonStyle(.plain)
        }
    }
}

/// Every guide of one group. Searching looks through all of them.
struct GuideListView: View {
    var list: [ConditionInfo]
    var months: Int?
    var group: ConditionInfo.Group
    @State private var search = ""

    var body: some View {
        let query = search.trimmingCharacters(in: .whitespaces)
        Page {
            Text(tr("General information to read. Motil can't tell you what you have. Only a clinician can.")).foregroundStyle(.muted).padding(.horizontal, 6)
            InputField(tr("Search conditions"), text: $search, icon: "search")
            ForEach(ConditionInfo.Group.allCases) { section in
                let matches = list.filter { $0.group == section && (query.isEmpty ? section == group : Search.matches($0.name, query) || Search.matches($0.summary, query)) }
                if !matches.isEmpty {
                    RowGroup(query.isEmpty ? "" : section.title) {
                        ForEach(matches) { info in
                            if info.id != matches.first?.id { Hairline() }
                            NavigationLink { GuideView(info: info, months: months) } label: { row(info) }.buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .screen(group.title)
    }

    private func row(_ info: ConditionInfo) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(info.name).foregroundStyle(Theme.ink)
                Text(info.summary).font(.app(.footnote)).foregroundStyle(.muted)
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            ArrowDot()
        }
        .contentShape(Rectangle())
    }
}

struct GuideView: View {
    @Environment(AppStore.self) private var store
    var info: ConditionInfo
    var months: Int?

    var body: some View {
        Page {
            ConditionFacts(info: info, months: months)
            if months == nil && store.data.profile.isMinor { MinorNote(conditionID: info.id) }
            Text(tr("This is general information. It doesn't say what you have, and it doesn't replace what a clinician tells you."))
                .font(.app(.footnote)).foregroundStyle(.muted).padding(.horizontal, 6)
        }
        .screen(info.name)
    }
}

/// What a condition is, how long it tends to last, what often helps and when to see a doctor.
struct ConditionFacts: View {
    var info: ConditionInfo
    var months: Int?

    var body: some View {
        let habits = months.map { BabyTasks.fitting(info.tasks, months: $0) } ?? info.tasks.compactMap { CareTasks.byID[$0] }
        Text(info.summary).foregroundStyle(.muted).padding(.horizontal, 6)
        RowGroup(info.outlook) { Text(info.courseNote).font(.app(.subheadline)) }
        RowGroup(tr("See a doctor if")) { BulletList(items: info.seeDoctor, symbol: "stethoscope", tint: Theme.bad) }
        if !habits.isEmpty {
            RowGroup(tr("What often helps")) {
                ForEach(habits) { habit in
                    HStack(alignment: .top, spacing: 14) {
                        Icon(habit.symbol, size: 17).frame(width: 34, height: 34).background(Theme.raised, in: Circle())
                        VStack(alignment: .leading, spacing: 2) {
                            Text(habit.title).font(.app(.subheadline, .semibold))
                            Text(habit.detail).font(.app(.footnote)).foregroundStyle(.muted)
                        }
                        .multilineTextAlignment(.leading)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        if !info.tips.isEmpty { RowGroup(tr("Good to know")) { BulletList(items: info.tips, symbol: "check", tint: Theme.good) } }
        if !info.sources.isEmpty { RowGroup(tr("Sources")) { SourceLinks(ids: info.sources) } }
    }
}

/// Extra care for people under 18.
struct MinorNote: View {
    var conditionID: String
    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                PanelTitle(text: tr("If you're under 18"))
                Text(tr("Timing here comes mostly from adults, so your doctor may expect something different. Go through this page with a parent or guardian."))
                    .font(.app(.subheadline)).foregroundStyle(.muted)
                if ["warts", "sti"].contains(conditionID) {
                    Text(tr("Please see a doctor about this one. If anyone has touched you in a way that felt wrong, it isn't your fault. Tell the doctor or an adult you trust."))
                        .font(.app(.subheadline))
                }
            }
        }
    }
}
