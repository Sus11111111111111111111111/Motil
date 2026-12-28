import Charts
import SwiftUI

// The feeding, trends and care pages of baby mode.

struct BabyFeedingView: View {
    @Environment(AppStore.self) private var store
    @State private var open: FeedLog?
    var baby: Baby

    var body: some View {
        let today = BabyDay.on(Date(), store.data)
        let recent = store.data.feedLogs.filter { Date().timeIntervalSince($0.date) < 3 * 86400 }.sorted { $0.date > $1.date }
        Page(fills: true) {
            HStack(alignment: .bottom) {
                PageHeader(title: tr("Feeding"), detail: baby.age())
                Spacer(minLength: 8)
                RoundButton(symbol: "plus", label: tr("Add a feed")) { open = FeedLog(date: Date(), kind: baby.milk == .formula ? .bottle : .breast) }
            }
            TwoColumns {
                TilePair {
                    ReadingTile(title: tr("Feeds today"), wash: .periwinkle, value: "\(today.feeds)", caption: baby.days() < 28 ? tr("often 8 to 12 a day") : tr("today")) { Coils(progress: Double(today.feeds) / 8) }
                    ReadingTile(title: tr("From bottles"), wash: .aqua, value: "\(Int(today.milliliters))", unit: tr("ml"), caption: tr("today")) { Contours(progress: today.milliliters / 700) }
                }
                BottleCard()
                NavigationLink { JourneyView(baby: true) } label: { JourneyLink(baby: true) }.buttonStyle(.plain)
                RowGroup(tr("Add quickly")) {
                    FlowLayout {
                        ForEach(FeedLog.Kind.allCases) { kind in
                            if kind != .water || baby.months() >= 6 { Chip(title: kind.title, selected: false) { open = FeedLog(date: Date(), kind: kind) } }
                        }
                    }
                }
                RowGroup(tr("At this age"), note: baby.stage().title) { BulletList(items: baby.stage().feeding, symbol: "check", tint: Theme.good) }
                Card { SourceLinks(ids: ["babydrinks", "babysolids", "pacedbottle", "formulasafety"]) }
            } trailing: {
                RowGroup(tr("Last three days")) {
                    if recent.isEmpty { Text(tr("Nothing logged yet")).foregroundStyle(.muted) }
                    ForEach(recent) { feed in
                        if feed.id != recent.first?.id { Hairline() }
                        Button { open = feed } label: { row(feed) }.buttonStyle(.plain)
                    }
                }
            }
        }
        .sheet(item: $open) { FeedView(feed: $0).panelSheet() }
    }

    private func row(_ feed: FeedLog) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(feed.kind.title).font(.app(.subheadline, .medium))
                if !feed.what.isEmpty { Text(feed.what).font(.app(.footnote)).foregroundStyle(.muted) }
                Text(feed.isRunning ? tr("Feeding now") : Format.ago(feed.date)).font(.app(.footnote)).foregroundStyle(.muted)
                if let ended = feed.ended, let time = feed.bottleTime {
                    Text(tr("\(Format.moment(feed.date)) to \(ended.shown(date: .omitted, time: .shortened)), \(Int((time / 60).rounded())) min")).font(.app(.footnote)).foregroundStyle(.muted)
                }
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            Text(feed.milliliters.map { tr("\(Int($0)) ml") } ?? feed.minutes.map { tr("\($0) min") } ?? "").font(.mono(12, medium: true)).foregroundStyle(.muted)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

struct BabyTrendsView: View {
    @Environment(AppStore.self) private var store
    @State private var days = 7
    var baby: Baby

    var body: some View {
        let since = Calendar.app.startOfDay(for: Day.adding(1 - days, to: Date()))
        let logs = store.data.diaperLogs.filter { $0.date >= since }
        let stools = logs.filter(\.isDirty)
        Page(fills: true) {
            PageHeader(title: tr("Trends"), detail: logs.isEmpty ? tr("Your charts start with the first log") : tr("\(logs.count) diapers in this range"))
            PillPicker(options: [(7, tr("Week")), (30, tr("Month")), (90, tr("3 months"))], selection: $days)
            if logs.isEmpty {
                Card { Text(tr("Log a few diapers and feeds, and you'll see here what's usual for your baby.")).font(.app(.subheadline)).foregroundStyle(.muted) }
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 330), spacing: Theme.gap, alignment: .top)], spacing: Theme.gap) {
                chart(tr("Wet diapers"), Theme.sky, reference: Double(BabyDay.expectedWet(days: baby.days()))) { Double(BabyDay.on($0, store.data).wet) }
                chart(tr("Stools"), Color(hex: 0xC59A62)) { Double(BabyDay.on($0, store.data).dirty) }
                chart(tr("Feeds"), Color(hex: 0x3FB79A)) { Double(BabyDay.on($0, store.data).feeds) }
                if !stools.isEmpty {
                    mix(tr("Stool texture"), BabyStool.allCases.map { kind in (kind.title, stools.filter { $0.stool == kind }.count, kind == .pellets || kind == .watery) }, of: stools.count)
                    mix(tr("Stool color"), BabyColor.allCases.map { color in (color.title, stools.filter { $0.color == color }.count, color.isPale || color == .red) }, of: stools.count)
                }
            }
            Card {
                NavigationLink { BabyHistoryView(baby: baby) } label: {
                    HStack {
                        IconText(tr("All diapers"), icon: "list", size: 18)
                        Spacer()
                        ArrowDot()
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder private func chart(_ title: String, _ tint: Color, reference: Double? = nil, _ value: @escaping (Date) -> Double) -> some View {
        let values = Insights.daily(days, value)
        let logged = values.filter { $0.value > 0 }
        if !logged.isEmpty {
            ChartCard(title: title, value: Format.number(logged.map(\.value).mean ?? 0), unit: tr("a day"), summary: tr("On the \(logged.count) days you logged")) {
                Chart {
                    ForEach(values) { item in
                        BarMark(x: .value("Day", item.date), y: .value("Count", item.value), width: .fixed(days > 30 ? 2 : (days > 7 ? 5 : 16)))
                            .foregroundStyle(tint)
                            .cornerRadius(3)
                    }
                    if let reference {
                        RuleMark(y: .value("Expected", reference)).foregroundStyle(Theme.muted).lineStyle(StrokeStyle(lineWidth: 1))
                    }
                }
                .chartXScale(domain: dateDomain(days), range: .plotDimension(startPadding: 20, endPadding: 6))
                .chartXAxis { dateMarks() }
                .chartYAxis { numberMarks() }
            }
        }
    }

    private func mix(_ title: String, _ parts: [(String, Int, Bool)], of total: Int) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                PanelTitle(text: title)
                ForEach(parts.filter { $0.1 > 0 }, id: \.0) { name, count, flagged in
                    SpectrumRow(name: name, progress: Double(count) / Double(total), value: "\(count)", colors: Spectrum.sea, flagged: flagged)
                }
            }
        }
    }
}

struct BabyCareView: View {
    @Environment(AppStore.self) private var store
    @State private var adding = false
    var baby: Baby

    var body: some View {
        let active = store.data.babyCare.filter(\.isActive)
        Page(fills: true) {
            HStack(alignment: .bottom) {
                PageHeader(title: tr("Care"), detail: tr("What helps at \(baby.stage().title.lowercased())"))
                Spacer(minLength: 8)
                RoundButton(symbol: "plus", label: tr("Add condition")) { adding = true }
            }
            TwoColumns {
                if active.isEmpty {
                    Card {
                        VStack(alignment: .leading, spacing: 12) {
                            PanelTitle(text: tr("Is your baby dealing with something?"))
                            Text(tr("Add constipation, diaper rash, reflux, lactose intolerance and more. The steps, times and warning signs are made for this age."))
                                .font(.app(.subheadline)).foregroundStyle(.muted)
                            Button(tr("Add condition")) { adding = true }.buttonStyle(QuietButtonStyle())
                        }
                    }
                }
                ForEach(active) { condition in
                    let info = BabyLibrary.info(for: condition, days: baby.days())
                    NavigationLink { BabyConditionView(baby: baby, conditionID: condition.id) } label: {
                        StripCard(title: condition.customName ?? info.name, tag: tr("Day \(Day.between(condition.startDate, Date()) + 1)"), footer: CarePlan.outlook(info.course), link: tr("Details")) {
                            Text(info.courseNote).font(.app(.subheadline)).multilineTextAlignment(.leading)
                        }
                    }
                    .buttonStyle(.plain)
                }
                BabyPlanCard(baby: baby)
            } trailing: {
                RowGroup(tr("Not without a doctor")) { BulletList(items: BabyLibrary.never, symbol: "ban", tint: Theme.bad) }
                Card {
                    VStack(spacing: 16) {
                        NavigationLink { BabyWarningView() } label: { link(tr("When to get help"), "stethoscope") }
                        Hairline()
                        NavigationLink { BabyGuideView(baby: baby) } label: { link(tr("All conditions explained"), "library") }
                        Hairline()
                        NavigationLink { LactoseGuideView() } label: { link(tr("Lactose intolerance by age"), "milk") }
                        Hairline()
                        NavigationLink { SourcesView() } label: { link(tr("Where our facts come from"), "info") }
                    }
                    .buttonStyle(.plain)
                }
                Text(tr("Motil offers general information. It can't examine your baby. If something feels wrong, call your child's doctor, even without a warning here."))
                    .font(.app(.footnote)).foregroundStyle(.muted)
            }
        }
        .sheet(isPresented: $adding) { AddBabyConditionView(baby: baby).panelSheet() }
    }

    private func link(_ title: String, _ symbol: String) -> some View {
        HStack {
            IconText(title, icon: symbol, size: 18)
            Spacer()
            ArrowDot()
        }
        .contentShape(Rectangle())
    }
}

/// What a condition means and what to do, for the baby pages and the guides.
struct ConditionFacts: View {
    var info: ConditionInfo
    var showsSteps = true

    var body: some View {
        Text(info.summary).foregroundStyle(.muted).padding(.horizontal, 6)
        RowGroup(CarePlan.outlook(info.course)) { Text(info.courseNote).font(.app(.subheadline)) }
        if !info.tips.isEmpty { RowGroup(tr("What helps")) { BulletList(items: info.tips, symbol: "check", tint: Theme.good) } }
        RowGroup(tr("See a doctor if")) { BulletList(items: info.seeDoctor, symbol: "stethoscope", tint: Theme.bad) }
        if !info.sources.isEmpty { RowGroup(tr("Sources")) { SourceLinks(ids: info.sources) } }
    }
}

struct BabyConditionView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var confirmDelete = false
    var baby: Baby
    var conditionID: UUID

    var body: some View {
        let condition = store.data.babyCare.first { $0.id == conditionID }
        Page {
            if let condition {
                let info = BabyLibrary.info(for: condition, days: baby.days())
                ConditionFacts(info: info)
                Card {
                    DateRow(info.startLabel, date: Binding(get: { condition.startDate }, set: { new in
                        var changed = condition
                        changed.startDate = new
                        store.saveBabyCondition(changed)
                    }), from: baby.birthDate, to: Date())
                }
                Button(tr("Mark as resolved")) {
                    var changed = condition
                    changed.resolvedDate = Date()
                    dismiss()
                    store.saveBabyCondition(changed)
                }
                .buttonStyle(QuietButtonStyle())
                .frame(maxWidth: .infinity)
                Button(tr("Remove")) { confirmDelete = true }.buttonStyle(.plain).font(.app(.subheadline, .medium)).foregroundStyle(Theme.bad).frame(maxWidth: .infinity, minHeight: 44)
            }
        }
        .screen(condition.map { $0.customName ?? BabyLibrary.info(for: $0, days: baby.days()).name } ?? "")
        .dialog(tr("Remove this condition?"), isPresented: $confirmDelete, message: tr("The diaper logs stay."), actions: [
            DialogAction(title: tr("Remove"), destructive: true) { dismiss(); store.deleteBabyCondition(conditionID) },
        ])
    }
}

/// Every condition that fits the baby's age, to read or to add.
private struct BabyConditionList: View {
    var baby: Baby
    var pick: (ConditionInfo) -> Void
    @State private var search = ""

    var body: some View {
        let query = search.trimmingCharacters(in: .whitespaces)
        InputField(tr("Search conditions"), text: $search, icon: "search")
        ForEach(ConditionInfo.Group.allCases) { group in
            let matches = BabyLibrary.all(days: baby.days()).filter { $0.group == group && (Search.matches($0.name, query) || Search.matches($0.summary, query)) }
            if !matches.isEmpty {
                RowGroup(group.title) {
                    ForEach(matches) { info in
                        if info.id != matches.first?.id { Hairline() }
                        Button { pick(info) } label: {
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
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

struct AddBabyConditionView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var picked: ConditionInfo?
    @State private var date = Date()
    @State private var name = ""
    var baby: Baby

    var body: some View {
        NavigationStack {
            Page {
                BabyConditionList(baby: baby) { picked = $0 }
                Button(tr("Something else")) { picked = BabyLibrary.other }.buttonStyle(QuietButtonStyle())
            }
            .screen(tr("Add condition"), closes: true)
            .navigationDestination(item: $picked) { info in
                let isOther = info.id == BabyLibrary.other.id
                let trimmed = name.trimmingCharacters(in: .whitespaces)
                Page {
                    if isOther { InputField(tr("Name"), text: $name) }
                    Card { DateRow(info.startLabel, date: $date, from: baby.birthDate, to: Date()) }
                    Button(tr("Add")) {
                        store.saveBabyCondition(UserCondition(conditionID: info.id, customName: isOther ? trimmed : nil, startDate: date))
                        dismiss()
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .frame(maxWidth: .infinity)
                    .disabled(isOther && trimmed.isEmpty)
                    .opacity(isOther && trimmed.isEmpty ? 0.35 : 1)
                    ConditionFacts(info: info)
                }
                .screen(info.name)
            }
        }
    }
}

struct BabyGuideView: View {
    @State private var picked: ConditionInfo?
    var baby: Baby

    var body: some View {
        Page { BabyConditionList(baby: baby) { picked = $0 } }
            .screen(tr("All conditions explained"))
            .navigationDestination(item: $picked) { info in
                Page { ConditionFacts(info: info) }.screen(info.name)
            }
    }
}

struct BabyWarningView: View {
    var body: some View {
        Page {
            group(tr("Go now, or call emergency services"), "octagon-alert", Theme.bad, [
                tr("Floppy, very hard to wake, or struggling to breathe"), tr("Fever of 38 °C (100.4 °F) or more under 3 months"), tr("Green or bloody vomit"),
                tr("Bouts of crying with the knees pulled up, above all with vomiting or blood"), tr("A hard, swollen belly with vomiting"),
                tr("A lot of blood in the diaper"), tr("No wet diaper for 8 hours together with a dry mouth, no tears or a sunken soft spot"),
            ])
            group(tr("Call the doctor today"), "phone", Theme.bad, [
                tr("Pale, white or gray stool at any age"), tr("Yellow skin or eyes after 2 weeks of age"), tr("Any blood in the stool"), tr("Black stool after the first days"),
                tr("No first stool within 48 hours of birth"), tr("Watery diarrhea under 3 months, or for more than a day at any age"), tr("Missed feeds, or fewer than 6 wet diapers a day after day 5"),
                tr("A red, painful lump beside the anus"), tr("Forceful vomiting after feeds"),
            ])
            group(tr("Book a visit"), "calendar", Theme.warn, [
                tr("Constipation that lasts more than 2 weeks, or keeps coming back"), tr("Diaper rash that isn't better after 3 days"), tr("Slow weight gain"),
                tr("Something in your baby's stool or feeding that keeps worrying you"),
            ])
            Card { SourceLinks(ids: ["babywarning", "babyvomit", "babydehydration", "stoolcard", "hirschsprung", "intussusception"]) }
        }
        .screen(tr("When to get help"))
    }

    private func group(_ title: String, _ symbol: String, _ tint: Color, _ items: [String]) -> some View {
        RowGroup(title) { BulletList(items: items, symbol: symbol, tint: tint) }
    }
}

/// The four versions side by side, because the same words mean different things at each age.
struct LactoseGuideView: View {
    private enum Age: String, CaseIterable { case newborn, infant, minor, adult }
    @State private var age = Age.adult
    var start: Int = 3

    var body: some View {
        Page {
            PillPicker(options: [(Age.newborn, tr("Newborn")), (Age.infant, tr("Infant")), (Age.minor, tr("Under 18")), (Age.adult, tr("Adult"))], selection: $age)
            ConditionFacts(info: info)
        }
        .screen(tr("Lactose intolerance"))
        .onAppear { age = Age.allCases[start] }
    }

    private var info: ConditionInfo {
        switch age {
        case .newborn: return ConditionLibrary.translated(Lactose.newborns)
        case .infant: return ConditionLibrary.translated(Lactose.infants)
        case .minor: return ConditionLibrary.translated(Lactose.minors)
        case .adult: return ConditionLibrary.translated(Lactose.adults)
        }
    }
}

/// Name, birth date and milk. Used for the first setup and for changes later.
struct BabyFields: View {
    @Binding var baby: Baby

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 16) {
                InputField(tr("Baby's name (optional)"), text: $baby.name)
                Hairline()
                DateRow(tr("Birth date"), date: $baby.birthDate, from: Baby.earliestBirth(), to: Date())
                Text(baby.age()).font(.app(.footnote)).foregroundStyle(.muted)
                Hairline()
                Text(tr("Main milk")).font(.app(.headline))
                PillPicker(options: Milk.allCases.map { ($0, $0.title) }, selection: $baby.milk)
            }
        }
    }
}

struct BabySetupView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var baby: Baby

    var body: some View {
        NavigationStack {
            Page {
                Text(tr("For children of 2 and under. Diapers, feeds, care and warning signs all follow your baby's age.")).foregroundStyle(.muted).padding(.horizontal, 6)
                BabyFields(baby: $baby)
            }
            .screen(store.data.baby == nil ? tr("Add your baby") : tr("Your baby"), trailing: BarAction(title: tr("Save")) { store.save(baby); dismiss() }, closes: true)
        }
    }
}

/// The two languages, each written in itself.
struct LanguagePicker: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        PillPicker(options: Language.allCases.map { ($0, $0.ownName) }, selection: Binding(get: { store.language }, set: { store.speak($0) }))
    }
}
