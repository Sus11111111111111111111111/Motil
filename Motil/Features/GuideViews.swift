import SwiftUI

/// The conditions the person switched on, each a tap from its guide.
struct OwnConditions: View {
    @Environment(AppStore.self) private var store
    @State private var isChoosing = false
    /// Set in baby mode.
    var baby: Baby?

    var body: some View {
        let list = baby == nil ? store.data.activeConditions : store.data.activeBabyConditions
        Card {
            VStack(alignment: .leading, spacing: 16) {
                PanelTitle(text: baby == nil ? tr("What your doctor told you") : tr("What your baby's doctor told you"))
                if list.isEmpty {
                    Text(baby == nil ? tr("Add a condition and Motil keeps its guide here, marks foods to watch and uses it for your stool prediction.")
                         : tr("Add a condition to keep its guide here, in the version for your baby's age."))
                        .font(.app(.subheadline)).foregroundStyle(.muted)
                }
                ForEach(list) { condition in
                    if let info = info(condition) {
                        NavigationLink { GuideView(info: info, months: baby?.months()) } label: {
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(info.name).font(.app(.body, .medium))
                                    Text(info.outlook).font(.app(.footnote)).foregroundStyle(.muted)
                                }
                                .multilineTextAlignment(.leading)
                                Spacer(minLength: 0)
                                ArrowDot()
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    } else {
                        // Named by hand in an older version, so there's no guide for it.
                        HStack {
                            Text(condition.customName ?? tr("Something else")).font(.app(.body, .medium))
                            Spacer(minLength: 8)
                            Button(tr("Remove")) { store.removeCondition(condition.id) }.buttonStyle(QuietButtonStyle())
                        }
                    }
                    Hairline()
                }
                Button(list.isEmpty ? tr("Add a condition") : tr("Change the list")) { isChoosing = true }.buttonStyle(QuietButtonStyle())
            }
        }
        .sheet(isPresented: $isChoosing) { ChooseConditionsView(baby: baby).panelSheet() }
    }

    private func info(_ condition: UserCondition) -> ConditionInfo? {
        if let baby { return BabyLibrary.info(condition.conditionID, days: baby.days()) }
        return ConditionLibrary.all(minor: store.data.profile.isMinor).first { $0.id == condition.conditionID }
    }
}

struct ChooseConditionsView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    var baby: Baby?

    var body: some View {
        Page {
            Text(tr("Pick only what a doctor has told you. Motil doesn't decide what anyone has.")).foregroundStyle(.muted).padding(.horizontal, 6)
            if let baby {
                let on = store.data.activeBabyConditions.map(\.conditionID)
                ConditionChips(list: BabyLibrary.all(days: baby.days()), isOn: { id in on.contains { BabyLibrary.versions(of: id).contains($0) } }) { store.setBabyCondition($0, $1) }
            } else {
                let on = Set(store.data.activeConditions.map(\.conditionID))
                ConditionChips(list: ConditionLibrary.all(minor: store.data.profile.isMinor), common: ConditionLibrary.common, isOn: on.contains) { store.setCondition($0, $1) }
            }
        }
        .screen(tr("Conditions"), trailing: BarAction(title: tr("Done")) { dismiss() }, hasBack: false)
    }
}

/// Every condition as a chip, in groups, with a search field.
struct ConditionChips: View {
    var list: [ConditionInfo]
    /// The ones to show before "Show all", for the longest group.
    var common: Set<String> = []
    var isOn: (String) -> Bool
    var set: (String, Bool) -> Void
    @State private var search = ""
    @State private var showAll = false

    var body: some View {
        let query = search.trimmingCharacters(in: .whitespaces)
        InputField(tr("Search conditions"), text: $search, icon: "search")
        ForEach(ConditionInfo.Group.allCases) { group in
            let found = list.filter { $0.group == group && (query.isEmpty || Search.matches($0.name, query) || Search.matches($0.summary, query)) }
            let shortens = group == .anorectal && !common.isEmpty && !showAll && query.isEmpty
            let shown = shortens ? found.filter { common.contains($0.id) || isOn($0.id) } : found
            if !shown.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    Text(group.title).font(.app(.headline)).padding(.horizontal, 6)
                    FlowLayout {
                        ForEach(shown) { info in
                            Chip(title: info.name, selected: isOn(info.id)) { set(info.id, !isOn(info.id)) }
                        }
                        if shortens { Chip(title: tr("Show all"), selected: false) { showAll = true } }
                    }
                }
            }
        }
    }
}

/// Puts a condition on the person's own list. It's their statement, not the app's.
struct HaveItSwitch: View {
    @Environment(AppStore.self) private var store
    var info: ConditionInfo
    var forBaby: Bool

    var body: some View {
        RowGroup(note: forBaby || !changesForecast ? tr("Only switch this on if a doctor told you. Motil can't check it.")
                 : tr("Only switch this on if a doctor told you. Motil can't check it. It changes your stool prediction.")) {
            SwitchRow(forBaby ? tr("My baby has this") : tr("I have this"), isOn: Binding(
                get: {
                    forBaby ? store.data.activeBabyConditions.contains { BabyLibrary.versions(of: info.id).contains($0.conditionID) }
                        : store.data.hasCondition(info.id)
                },
                set: { forBaby ? store.setBabyCondition(info.id, $0) : store.setCondition(info.id, $0) }))
        }
    }

    private var changesForecast: Bool { ["lactose", "celiac", "ibs-c", "ibs-d", "ibs-m", "constipation", "gastroenteritis"].contains(info.id) }
}

/// Marks a food that the person asked to look out for, such as milk with lactose intolerance.
struct WatchNote: View {
    @Environment(AppStore.self) private var store
    var food: Food?

    var body: some View {
        if let trait = food?.traits.first(where: store.data.watchedTraits.contains) {
            IconText(trait.title, icon: "triangle-alert", size: 13).font(.app(.footnote, .semibold)).foregroundStyle(Theme.warn)
        }
    }
}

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
            HaveItSwitch(info: info, forBaby: months != nil)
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
