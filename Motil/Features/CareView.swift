import SwiftUI

struct CareView: View {
    private enum Sheet: Identifiable {
        case addCondition
        case medication(UserMedication?)
        var id: String {
            switch self {
            case .addCondition: return "condition"
            case .medication(let med): return med?.id.uuidString ?? "medication"
            }
        }
    }

    @Environment(AppStore.self) private var store
    @Environment(\.layout) private var layout
    @State private var sheet: Sheet?
    @State private var isAdding = false

    var body: some View {
        Page(fills: true) {
            HStack(alignment: .bottom) {
                PageHeader(title: tr("Care"), detail: tr("Your plan, your medicines, your recovery"))
                Spacer(minLength: 8)
                RoundButton(symbol: isAdding ? "x" : "plus", label: isAdding ? tr("Close") : tr("Add")) {
                    withAnimation(.easeOut(duration: 0.2)) { isAdding.toggle() }
                }
            }
            if isAdding {
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        ActionRow(tr("Add condition"), icon: "heart-pulse") { isAdding = false; sheet = .addCondition }
                        Hairline()
                        ActionRow(tr("Add medicine"), icon: "pill") { isAdding = false; sheet = .medication(nil) }
                    }
                }
                .transition(.opacity)
            }
            if layout == .phone {
                conditions
                planSection
                medicines
                learn
            } else {
                TwoColumns {
                    conditions
                    medicines
                    learn
                } trailing: {
                    planSection
                }
            }
            Text(tr("Motil offers general information, not a diagnosis or treatment. For anything new, severe or worrying, talk to a clinician."))
                .font(.app(.footnote)).foregroundStyle(.muted)
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .addCondition: AddConditionView().panelSheet()
            case .medication(let med): MedicationEditView(existing: med).panelSheet()
            }
        }
    }

    @ViewBuilder private var conditions: some View {
        let active = store.data.activeConditions
        if active.isEmpty {
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    PanelTitle(text: tr("Anything you're dealing with?"))
                    Text(tr("Add a condition to get a plan made for it, a recovery timeline and medicine reminders."))
                        .font(.app(.subheadline)).foregroundStyle(.muted)
                    Button(tr("Add condition")) { sheet = .addCondition }.buttonStyle(QuietButtonStyle())
                }
            }
        }
        ForEach(active) { condition in
            NavigationLink { ConditionView(conditionID: condition.id) } label: {
                RecoveryStrip(condition: condition, link: tr("Details"))
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder private var medicines: some View {
        SectionTitle(text: tr("Medicines"))
        let meds = store.data.activeMedications
        if meds.isEmpty {
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    Text(tr("Add what you take to get reminders, how-to tips and safety notes.")).font(.app(.subheadline)).foregroundStyle(.muted)
                    Button(tr("Add medicine")) { sheet = .medication(nil) }.buttonStyle(QuietButtonStyle())
                }
            }
        }
        ForEach(meds) { med in MedicationCard(med: med) { sheet = .medication(med) } }
    }

    private var planSection: some View {
        let plan = store.plan
        let done = plan.steps.filter { store.isTicked($0) }.count
        let cheer = Cheer.today(store.data)
        return VStack(alignment: .leading, spacing: Theme.gap) {
            SectionTitle(text: tr("Today's plan"))
            Card {
                VStack(alignment: .leading, spacing: 18) {
                    PanelTitle(text: cheer.title, note: tr("\(done) of \(plan.steps.count)"))
                    Text(cheer.body).font(.app(.subheadline)).foregroundStyle(.muted)
                    WeekDots(days: Cheer.activeDays(store.data))
                    ForEach(PlanMoment.allCases) { moment in
                        let steps = plan.steps(at: moment)
                        if !steps.isEmpty {
                            VStack(alignment: .leading, spacing: 14) {
                                MonoLabel(text: moment.title)
                                ForEach(steps) { step in
                                    Button { store.toggleTask(step) } label: { TaskRow(task: step, done: store.isTicked(step)) }.buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    if done == plan.steps.count { Text(tr("All done today. Your body has what it needs.")).font(.app(.subheadline, .semibold)) }
                    PlanNote(minor: plan.forMinor)
                }
            }
            .sensoryFeedback(.success, trigger: done)
        }
    }

    @ViewBuilder private var learn: some View {
        SectionTitle(text: tr("Learn"))
        learnLinks
    }

    private var learnLinks: some View {
        Card {
            VStack(spacing: 16) {
                NavigationLink { TipsView() } label: { row(tr("All tips"), "lightbulb") }
                Hairline()
                NavigationLink { WarningGuideView() } label: { row(tr("When to see a doctor"), "stethoscope") }
                Hairline()
                NavigationLink { LactoseGuideView(start: store.data.profile.isMinor ? 2 : 3) } label: { row(tr("Lactose intolerance by age"), "milk") }
                Hairline()
                NavigationLink { SourcesView() } label: { row(tr("Where our facts come from"), "library") }
            }
            .buttonStyle(.plain)
        }
    }

    private func row(_ title: String, _ symbol: String) -> some View {
        HStack {
            IconText(title, icon: symbol, size: 18)
            Spacer()
            ArrowDot()
        }
        .contentShape(Rectangle())
    }
}

/// Says what the plan is and isn't.
struct PlanNote: View {
    var minor: Bool
    var body: some View {
        Text(minor
             ? tr("Follow this plan together with a parent or guardian, and show it to your doctor. Check with a doctor or pharmacist before any medicine, creams included.")
             : tr("This plan supports your treatment and doesn't replace it. If your clinician told you something different, follow them."))
            .font(.app(.footnote)).foregroundStyle(.muted)
    }
}

struct TaskRow: View {
    var task: CareTask
    var done: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                Circle().fill(done ? AnyShapeStyle(LinearGradient(colors: Spectrum.deep, startPoint: .topLeading, endPoint: .bottomTrailing)) : AnyShapeStyle(Theme.raised))
                Circle().strokeBorder(done ? Color.clear : Theme.ink.opacity(0.18), lineWidth: 1.2)
                if done { Icon("check", size: 15).foregroundStyle(.white) }
            }
            .frame(width: 28, height: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(task.title).font(.app(.subheadline, .semibold))
                Text(task.detail).font(.app(.footnote)).foregroundStyle(.muted)
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(done ? .isSelected : [])
    }
}

extension UserCondition {
    var displayName: String {
        if let customName, !customName.isEmpty { return customName }
        return ConditionLibrary.info(for: self).name
    }
}

private struct MedicationCard: View {
    @Environment(AppStore.self) private var store
    var med: UserMedication
    var edit: () -> Void

    var body: some View {
        let info = MedicationLibrary.byID[med.medicationID]
        let week = store.data.adherence(med)
        Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(med.name).font(.app(.headline))
                        if !med.instructions.isEmpty {
                            Text(med.instructions).font(.app(.subheadline)).foregroundStyle(.muted)
                        }
                    }
                    Spacer()
                    Button(tr("Edit"), action: edit).buttonStyle(QuietButtonStyle())
                }
                if med.times.isEmpty {
                    Button(tr("Log a dose now")) { store.toggleDose(med, slot: nil) }.buttonStyle(QuietButtonStyle())
                    if let last = store.data.doses.filter({ $0.medicationID == med.id }).map(\.date).max() {
                        Text(tr("Last taken \(Format.ago(last))")).font(.app(.footnote)).foregroundStyle(.muted)
                    }
                } else {
                    FlowLayout {
                        ForEach(med.times, id: \.self) { slot in
                            Chip(title: slot.label, selected: store.data.isTaken(med, slot: slot, on: Date())) {
                                store.toggleDose(med, slot: slot)
                            }
                        }
                    }
                    if week.due > 0 {
                        Text(tr("\(week.taken) of \(week.due) doses in the last 7 days")).font(.app(.footnote)).foregroundStyle(.muted)
                    }
                }
                if let notice = store.data.courseNotice(med) { Text(notice).font(.app(.footnote, .medium)) }
                if let info {
                    NavigationLink { MedicationInfoView(info: info) } label: {
                        IconText(tr("How to use and what to watch for"), icon: "info").font(.app(.subheadline)).frame(minHeight: 36)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

extension ClockTime {
    var date: Date { Calendar.app.date(bySettingHour: hour, minute: minute, second: 0, of: Date()) ?? Date() }
    var label: String { date.shown(date: .omitted, time: .shortened) }
    init(_ date: Date) {
        let parts = Calendar.app.dateComponents([.hour, .minute], from: date)
        self.init(hour: parts.hour ?? 8, minute: parts.minute ?? 0)
    }
}

struct MedicationInfoView: View {
    var info: MedicationInfo

    var body: some View {
        Page {
            Text(info.purpose).foregroundStyle(.muted)
            SectionTitle(text: tr("How to use it"))
            Card { BulletList(items: info.howTo, symbol: "check", tint: Theme.good) }
            SectionTitle(text: tr("Watch out for"))
            Card { BulletList(items: info.caution, symbol: "triangle-alert", tint: Theme.warn) }
            Text(tr("General label information. Your prescriber's or pharmacist's instructions come first.")).font(.app(.footnote)).foregroundStyle(.muted)
            if !info.sources.isEmpty {
                SectionTitle(text: tr("Sources"))
                Card { SourceLinks(ids: info.sources) }
            }
        }
        .screen(info.name)
    }
}

struct ConditionView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var confirmDelete = false
    @State private var addingMedicine = false
    var conditionID: UUID

    var body: some View {
        Page(fills: true) {
            if let condition = store.data.conditions.first(where: { $0.id == conditionID }) {
                let info = ConditionLibrary.info(for: condition, minor: store.data.profile.isMinor)
                let status = RecoveryEngine.status(condition, data: store.data)
                Text(info.summary).foregroundStyle(.muted).padding(.horizontal, 6)
                TwoColumns {
                RecoveryStrip(condition: condition)
                Card {
                    VStack(alignment: .leading, spacing: 6) {
                        PanelTitle(text: tr("How it's going"), note: status.trend.title.lowercased())
                        Text(status.message).font(.app(.subheadline)).foregroundStyle(.muted)
                    }
                }
                if store.data.profile.isMinor { MinorNote(conditionID: condition.conditionID) }
                timeline(condition, info, status)
                } trailing: {
                StagesCard(condition: condition, setbacks: status.setbacks)
                SectionTitle(text: tr("Medicines"))
                Card {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(tr("Using a cream, antiseptic or other medicine for this? Add it to get directions, warnings and reminders."))
                            .font(.app(.subheadline)).foregroundStyle(.muted)
                        Button(tr("Add medicine")) { addingMedicine = true }.buttonStyle(QuietButtonStyle())
                    }
                }
                if !info.tips.isEmpty {
                    SectionTitle(text: tr("What helps"))
                    Card { BulletList(items: info.tips, symbol: "check", tint: Theme.good) }
                }
                SectionTitle(text: tr("See a doctor if"))
                Card { BulletList(items: info.seeDoctor, symbol: "stethoscope", tint: Theme.bad) }
                if !info.sources.isEmpty {
                    SectionTitle(text: tr("Sources"))
                    Card { SourceLinks(ids: info.sources) }
                }
                }
                Button(tr("Mark as resolved")) {
                    var c = condition
                    c.resolvedDate = Date()
                    dismiss()
                    store.save(c)
                }
                .buttonStyle(QuietButtonStyle())
                .frame(maxWidth: .infinity)
                Button(tr("Remove")) { confirmDelete = true }.buttonStyle(.plain).font(.app(.subheadline, .medium)).foregroundStyle(Theme.bad).frame(maxWidth: .infinity, minHeight: 44)
            }
        }
        .screen(store.data.conditions.first { $0.id == conditionID }?.displayName ?? "")
        .sheet(isPresented: $addingMedicine) { MedicationEditView(existing: nil).panelSheet() }
        .dialog(tr("Remove this condition?"), isPresented: $confirmDelete, message: tr("Your stool logs stay."), actions: [
            DialogAction(title: tr("Remove"), destructive: true) { dismiss(); store.deleteCondition(conditionID) },
        ])
    }

    private func timeline(_ condition: UserCondition, _ info: ConditionInfo, _ status: RecoveryStatus) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                if case .window(let earliest, let latest, _, _) = status.kind {
                    ValueRow(status.fromClinician ? tr("Your clinician's date") : tr("Usual window"),
                             earliest == latest ? latest.shown(date: .abbreviated, time: .omitted)
                             : tr("\(earliest.formatted(Language.dates.month().day())) to \(latest.formatted(Language.dates.month().day()))"))
                }
                ValueRow(tr("Last 7 days"), status.trend.title)
                if status.setbacks > 0 { ValueRow(tr("Setback days"), "\(status.setbacks)") }
                Text(info.courseNote).font(.app(.subheadline)).foregroundStyle(.muted)
                if case .heals = info.course, !status.fromClinician {
                    Text(tr("This is how long it takes most people, not a promise. Days with hard stool, bleeding or heavy straining each move the window back a day. That is the app's rule of thumb."))
                        .font(.app(.footnote)).foregroundStyle(.muted)
                }
                Hairline()
                DateRow(info.course == .ongoing ? tr("Since") : tr("Started"), date: binding(condition, \.startDate), to: Date())
                if info.course != .ongoing {
                    SwitchRow(tr("My clinician gave me a date"), isOn: Binding(
                        get: { condition.clinicianDate != nil },
                        set: { on in
                            var c = condition
                            c.clinicianDate = on ? Day.adding(14, to: Date()) : nil
                            store.save(c)
                        }))
                    if let date = condition.clinicianDate {
                        DateRow(tr("Expected recovery"), date: Binding(
                            get: { date },
                            set: { var c = condition; c.clinicianDate = $0; store.save(c) }), from: condition.startDate)
                    }
                }
            }
        }
    }

    private func binding(_ condition: UserCondition, _ path: WritableKeyPath<UserCondition, Date>) -> Binding<Date> {
        Binding(get: { condition[keyPath: path] }, set: { var c = condition; c[keyPath: path] = $0; store.save(c) })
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

/// Recovery laid out step by step, with the likely current stage marked.
private struct StagesCard: View {
    var condition: UserCondition
    var setbacks: Int

    var body: some View {
        let stages = RecoveryStages.stages(for: condition.conditionID)
        let current = RecoveryStages.currentIndex(condition, setbacks: setbacks)
        if !stages.isEmpty {
            SectionTitle(text: current == nil ? tr("Steps to recovery") : tr("Your recovery stages"))
            Card {
                VStack(alignment: .leading, spacing: 18) {
                    ForEach(Array(stages.enumerated()), id: \.element.id) { index, stage in
                        row(stage, index: index, current: current)
                    }
                    if current != nil {
                        Text(tr("Based on typical timing. How you feel, and what your clinician sees, matters more.")).font(.app(.footnote)).foregroundStyle(.muted)
                    }
                }
            }
        }
    }

    private func row(_ stage: RecoveryStage, index: Int, current: Int?) -> some View {
        let isNow = index == current
        let isPast = current.map { index < $0 } ?? false
        return HStack(alignment: .top, spacing: 14) {
            ZStack {
                Circle().fill(isPast ? AnyShapeStyle(LinearGradient(colors: Spectrum.deep, startPoint: .topLeading, endPoint: .bottomTrailing))
                              : AnyShapeStyle(isNow ? Theme.ink : Theme.raised))
                if isPast {
                    Icon("check", size: 15).foregroundStyle(.white)
                } else {
                    Text("\(index + 1)").font(.mono(12, medium: true)).foregroundStyle(isNow ? Color.white : Theme.muted)
                }
            }
            .frame(width: 28, height: 28)
            .accessibilityLabel(isPast ? tr("Done") : (isNow ? tr("Now") : tr("Step \(index + 1)")))
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(stage.title).font(.app(.subheadline, .semibold))
                    Spacer()
                    if let day = stage.fromDay {
                        Text(isNow ? tr("Now") : (day == 0 ? tr("Start") : tr("Day \(day + 1)"))).font(.mono(11, medium: isNow)).foregroundStyle(isNow ? Theme.ink : Theme.muted)
                    }
                }
                Text(stage.detail).font(.app(.footnote)).foregroundStyle(.muted)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct AddConditionView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var picked: ConditionInfo?
    @State private var date = Date()
    @State private var customName = ""
    @State private var search = ""

    var body: some View {
        NavigationStack {
            Page {
                InputField(tr("Search conditions"), text: $search, icon: "search")
                ForEach(ConditionInfo.Group.allCases) { group in
                    let matches = ConditionLibrary.all(minor: store.data.profile.isMinor).filter { $0.group == group && isMatch($0) }
                    if !matches.isEmpty {
                        RowGroup(group.title) {
                            ForEach(matches) { info in
                                if info.id != matches.first?.id { Hairline() }
                                row(info)
                            }
                        }
                    }
                }
                RowGroup { row(ConditionLibrary.other) }
            }
            .screen(tr("Add condition"), closes: true)
            .navigationDestination(item: $picked) { info in details(info) }
        }
    }

    private func isMatch(_ info: ConditionInfo) -> Bool {
        let query = search.trimmingCharacters(in: .whitespaces)
        return query.isEmpty || Search.matches(info.name, query) || Search.matches(info.summary, query)
    }

    private func row(_ info: ConditionInfo) -> some View {
        Button { picked = info } label: {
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

    private func details(_ info: ConditionInfo) -> some View {
        Page {
            if info.id == "other" { InputField(tr("Name"), text: $customName) }
            RowGroup(note: info.courseNote) {
                DateRow(info.course == .ongoing ? tr("Since when?") : info.startLabel, date: $date, to: Date())
            }
            Button(tr("Add")) {
                store.save(UserCondition(conditionID: info.id, customName: info.id == "other" ? customName : nil, startDate: date))
                dismiss()
            }
            .buttonStyle(PrimaryButtonStyle())
            .frame(maxWidth: .infinity)
            .disabled(needsName(info))
            .opacity(needsName(info) ? 0.35 : 1)
            .padding(.top, 8)
        }
        .screen(info.name)
    }

    private func needsName(_ info: ConditionInfo) -> Bool { info.id == "other" && customName.trimmingCharacters(in: .whitespaces).isEmpty }
}

struct MedicationEditView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    var existing: UserMedication?
    @State private var med = UserMedication(medicationID: "", name: "", startDate: Date())
    @State private var loaded = false
    @State private var confirmDelete = false

    var body: some View {
        NavigationStack {
            Page {
                RowGroup(note: tr("Motil never suggests a dose. Copy it from your label or prescription.")
                    + (store.data.profile.isMinor ? tr(" Under 18, check with a doctor or pharmacist first. Many labels are written for adults.") : "")) {
                    NavigationLink { ChooseMedicineView(suggested: suggested, selection: $med.medicationID) } label: {
                        HStack(spacing: 12) {
                            Text(tr("Medicine"))
                            Spacer(minLength: 0)
                            Text(chosenName).foregroundStyle(.muted).multilineTextAlignment(.trailing)
                            ArrowDot()
                        }
                        .frame(minHeight: 40)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    if !med.medicationID.isEmpty { InputField(tr("Name on the label"), text: $med.name) }
                    InputField(tr("Dose and directions from your label"), text: $med.instructions, lines: 5)
                }
                RowGroup(tr("Reminders")) {
                    ForEach(med.times.indices, id: \.self) { index in
                        HStack(alignment: .top, spacing: 8) {
                            DateRow(tr("Time \(index + 1)"), date: time(index), parts: .time)
                            Button { if med.times.indices.contains(index) { med.times.remove(at: index) } } label: {
                                Icon("x", size: 16).foregroundStyle(.muted).frame(width: 36, height: 40).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(tr("Remove time \(index + 1)"))
                        }
                        Hairline()
                    }
                    ActionRow(tr("Add a time"), icon: "plus") { med.times.append(ClockTime(hour: med.times.isEmpty ? 8 : 20, minute: 0)) }
                        .disabled(med.times.count >= 6)
                }
                RowGroup(tr("Course")) {
                    DateRow(tr("Started"), date: $med.startDate, to: Date())
                    Hairline()
                    SwitchRow(tr("Fixed course"), isOn: Binding(get: { med.courseDays != nil }, set: { med.courseDays = $0 ? 7 : nil }))
                    if let days = med.courseDays {
                        StepRow(tr("Length"), text: days == 1 ? tr("1 day") : tr("\(days) days"), value: Binding(get: { days }, set: { med.courseDays = $0 }), in: 1...365, step: 1)
                    }
                }
                if let info = MedicationLibrary.byID[med.medicationID] {
                    RowGroup(tr("Watch out for")) { BulletList(items: info.caution, symbol: "triangle-alert", tint: Theme.warn) }
                }
                if existing != nil {
                    RowGroup(note: tr("Ask your prescriber before you stop taking a prescription.")) {
                        ActionRow(tr("Stop tracking"), icon: "ban") { var m = med; m.stoppedDate = Date(); store.save(m); dismiss() }
                        Hairline()
                        ActionRow(tr("Delete with dose history"), icon: "trash-2", tint: Theme.bad) { confirmDelete = true }
                    }
                }
            }
            .screen(existing == nil ? tr("Add medicine") : tr("Edit medicine"), trailing: BarAction(title: tr("Save"), isEnabled: canSave, action: save), closes: true)
            .onAppear {
                if !loaded, let existing { med = existing }
                loaded = true
            }
            .onChange(of: med.medicationID) { old, new in
                // Fill in the name unless the person already typed their own.
                let previous = MedicationLibrary.byID[old]?.name ?? ""
                if med.name.isEmpty || med.name == previous { med.name = MedicationLibrary.byID[new]?.name ?? "" }
            }
        }
        .dialog(tr("Delete this medicine?"), isPresented: $confirmDelete, message: tr("Its dose history goes too."), actions: [
            DialogAction(title: tr("Delete"), destructive: true) { store.deleteMedication(med.id); dismiss() },
        ])
    }

    private var chosenName: String {
        if med.medicationID.isEmpty { return tr("Choose") }
        return MedicationLibrary.byID[med.medicationID]?.name ?? tr("Something else")
    }

    private var canSave: Bool { !med.medicationID.isEmpty && !med.name.trimmingCharacters(in: .whitespaces).isEmpty }

    private func save() {
        var saved = med
        saved.times = Array(Set(saved.times)).sorted()
        store.save(saved)
        dismiss()
    }

    private var suggested: [MedicationInfo] {
        var seen = Set<String>()
        return store.data.activeConditions
            .flatMap { MedicationLibrary.common(for: $0.conditionID) }
            .filter { seen.insert($0).inserted }
            .compactMap { MedicationLibrary.byID[$0] }
    }

    private func time(_ index: Int) -> Binding<Date> {
        Binding(get: { med.times.indices.contains(index) ? med.times[index].date : Date() },
                set: { if med.times.indices.contains(index) { med.times[index] = ClockTime($0) } })
    }
}

private struct ChooseMedicineView: View {
    @Environment(\.dismiss) private var dismiss
    var suggested: [MedicationInfo]
    @Binding var selection: String
    @State private var search = ""

    var body: some View {
        Page {
            InputField(tr("Search medicines"), text: $search, icon: "search")
            group(tr("Common for you"), suggested)
            group(tr("Creams and antiseptics"), MedicationLibrary.all.filter { !suggested.contains($0) && MedicationLibrary.topical.contains($0.id) })
            group(tr("Medicines you take"), MedicationLibrary.all.filter { !suggested.contains($0) && !MedicationLibrary.topical.contains($0.id) })
            RowGroup { row(tr("Something else"), id: "other") }
        }
        .screen(tr("Medicine"))
    }

    @ViewBuilder private func group(_ title: String, _ list: [MedicationInfo]) -> some View {
        let query = search.trimmingCharacters(in: .whitespaces)
        let shown = query.isEmpty ? list : list.filter { Search.matches($0.name, query) }
        if !shown.isEmpty {
            RowGroup(title) {
                ForEach(shown) { info in
                    if info.id != shown.first?.id { Hairline() }
                    row(info.name, id: info.id)
                }
            }
        }
    }

    private func row(_ name: String, id: String) -> some View {
        Button { selection = id; dismiss() } label: {
            HStack(spacing: 12) {
                Text(name).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                if selection == id { Icon("check", size: 18) }
            }
            .frame(minHeight: 36)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selection == id ? .isSelected : [])
    }
}
