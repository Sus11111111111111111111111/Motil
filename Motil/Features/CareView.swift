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

    var body: some View {
        Page(fills: true) {
            HStack(alignment: .bottom) {
                PageHeader(title: "Care", detail: "Your plan, your medicines, your recovery")
                Spacer(minLength: 8)
                Menu {
                    Button("Add condition", systemImage: "heart.text.square") { sheet = .addCondition }
                    Button("Add medicine", systemImage: "pills") { sheet = .medication(nil) }
                } label: { RoundSymbol(symbol: "plus") }
                    .accessibilityLabel("Add")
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
            Text("Motil offers general information, not a diagnosis or treatment. For anything new, severe or worrying, talk to a clinician.")
                .font(.app(.footnote)).foregroundStyle(.muted)
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .addCondition: AddConditionView()
            case .medication(let med): MedicationEditView(existing: med)
            }
        }
    }

    @ViewBuilder private var conditions: some View {
        let active = store.data.activeConditions
        if active.isEmpty {
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    PanelTitle(text: "Anything you're dealing with?")
                    Text("Add a condition to get a plan made for it, a recovery timeline and medicine reminders.")
                        .font(.app(.subheadline)).foregroundStyle(.muted)
                    Button("Add condition") { sheet = .addCondition }.buttonStyle(QuietButtonStyle())
                }
            }
        }
        ForEach(active) { condition in
            NavigationLink { ConditionView(conditionID: condition.id) } label: {
                RecoveryStrip(condition: condition, link: "Details")
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder private var medicines: some View {
        SectionTitle(text: "Medicines")
        let meds = store.data.activeMedications
        if meds.isEmpty {
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Add what you take to get reminders, how-to tips and safety notes.").font(.app(.subheadline)).foregroundStyle(.muted)
                    Button("Add medicine") { sheet = .medication(nil) }.buttonStyle(QuietButtonStyle())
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
            SectionTitle(text: "Today's plan")
            Card {
                VStack(alignment: .leading, spacing: 18) {
                    PanelTitle(text: cheer.title, note: "\(done) of \(plan.steps.count)")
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
                    if done == plan.steps.count { Text("All done today. Your body has what it needs.").font(.app(.subheadline, .semibold)) }
                    PlanNote(minor: plan.forMinor)
                }
            }
            .sensoryFeedback(.success, trigger: done)
        }
    }

    @ViewBuilder private var learn: some View {
        SectionTitle(text: "Learn")
        learnLinks
    }

    private var learnLinks: some View {
        Card {
            VStack(spacing: 16) {
                NavigationLink { TipsView() } label: { row("All tips", "lightbulb") }
                Divider()
                NavigationLink { WarningGuideView() } label: { row("When to see a doctor", "stethoscope") }
                Divider()
                NavigationLink { SourcesView() } label: { row("Where our facts come from", "books.vertical") }
            }
            .buttonStyle(.plain)
        }
    }

    private func row(_ title: String, _ symbol: String) -> some View {
        HStack {
            Label(title, systemImage: symbol)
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
             ? "Follow this plan together with a parent or guardian, and show it to your doctor. Check with a doctor or pharmacist before any medicine, creams included."
             : "This plan supports your treatment and doesn't replace it. If your clinician told you something different, follow them.")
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
                if done { Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(.white) }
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
                    Button("Edit", action: edit).font(.app(.subheadline)).frame(minHeight: 44)
                }
                if med.times.isEmpty {
                    Button("Log a dose now") { store.toggleDose(med, slot: nil) }.buttonStyle(QuietButtonStyle())
                    if let last = store.data.doses.filter({ $0.medicationID == med.id }).map(\.date).max() {
                        Text("Last taken \(Format.ago(last))").font(.app(.footnote)).foregroundStyle(.muted)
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
                        Text("\(week.taken) of \(week.due) doses in the last 7 days").font(.app(.footnote)).foregroundStyle(.muted)
                    }
                }
                if let notice = store.data.courseNotice(med) { Text(notice).font(.app(.footnote, .medium)) }
                if let info {
                    NavigationLink { MedicationInfoView(info: info) } label: {
                        Label("How to use and what to watch for", systemImage: "info.circle").font(.app(.subheadline))
                    }
                }
            }
        }
    }
}

extension ClockTime {
    var date: Date { Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: Date()) ?? Date() }
    var label: String { date.formatted(date: .omitted, time: .shortened) }
    init(_ date: Date) {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        self.init(hour: parts.hour ?? 8, minute: parts.minute ?? 0)
    }
}

struct MedicationInfoView: View {
    var info: MedicationInfo

    var body: some View {
        Page {
            Text(info.purpose).foregroundStyle(.muted)
            SectionTitle(text: "How to use it")
            Card { BulletList(items: info.howTo, symbol: "checkmark", tint: Theme.good) }
            SectionTitle(text: "Watch out for")
            Card { BulletList(items: info.caution, symbol: "exclamationmark.triangle.fill", tint: Theme.warn) }
            Text("General label information. Your prescriber's or pharmacist's instructions come first.").font(.app(.footnote)).foregroundStyle(.muted)
            if !info.sources.isEmpty {
                SectionTitle(text: "Sources")
                Card { SourceLinks(ids: info.sources) }
            }
        }
        .navigationTitle(info.name)
        .navigationBarTitleDisplayMode(.inline)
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
                let info = ConditionLibrary.info(for: condition)
                let status = RecoveryEngine.status(condition, data: store.data)
                Text(info.summary).foregroundStyle(.muted).padding(.horizontal, 6)
                TwoColumns {
                RecoveryStrip(condition: condition)
                Card {
                    VStack(alignment: .leading, spacing: 6) {
                        PanelTitle(text: "How it's going", note: status.trend.rawValue.lowercased())
                        Text(status.message).font(.app(.subheadline)).foregroundStyle(.muted)
                    }
                }
                if store.data.profile.isMinor { MinorNote(conditionID: condition.conditionID) }
                timeline(condition, info, status)
                } trailing: {
                StagesCard(condition: condition, setbacks: status.setbacks)
                SectionTitle(text: "Medicines")
                Card {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Using a cream, antiseptic or other medicine for this? Add it to get directions, warnings and reminders.")
                            .font(.app(.subheadline)).foregroundStyle(.muted)
                        Button("Add medicine") { addingMedicine = true }.buttonStyle(QuietButtonStyle())
                    }
                }
                SectionTitle(text: "See a doctor if")
                Card { BulletList(items: info.seeDoctor, symbol: "stethoscope", tint: Theme.bad) }
                if !info.sources.isEmpty {
                    SectionTitle(text: "Sources")
                    Card { SourceLinks(ids: info.sources) }
                }
                }
                Button("Mark as resolved") {
                    var c = condition
                    c.resolvedDate = Date()
                    dismiss()
                    store.save(c)
                }
                .buttonStyle(QuietButtonStyle())
                .frame(maxWidth: .infinity)
                Button("Remove", role: .destructive) { confirmDelete = true }.foregroundStyle(Theme.bad).frame(maxWidth: .infinity, minHeight: 44)
            }
        }
        .navigationTitle(store.data.conditions.first { $0.id == conditionID }?.displayName ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $addingMedicine) { MedicationEditView(existing: nil) }
        .confirmationDialog("Remove this condition?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Remove", role: .destructive) { dismiss(); store.deleteCondition(conditionID) }
        } message: {
            Text("Your stool logs stay.")
        }
    }

    private func timeline(_ condition: UserCondition, _ info: ConditionInfo, _ status: RecoveryStatus) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                if case .window(let earliest, let latest, _, _) = status.kind {
                    LabeledContent(status.fromClinician ? "Your clinician's date" : "Usual window") {
                        Text(earliest == latest ? latest.formatted(date: .abbreviated, time: .omitted)
                             : "\(earliest.formatted(.dateTime.month().day())) to \(latest.formatted(.dateTime.month().day()))")
                    }
                }
                LabeledContent("Last 7 days", value: status.trend.rawValue)
                if status.setbacks > 0 { LabeledContent("Setback days", value: "\(status.setbacks)") }
                Text(info.courseNote).font(.app(.subheadline)).foregroundStyle(.muted)
                if case .heals = info.course, !status.fromClinician {
                    Text("This is how long it takes most people, not a promise. Days with hard stool, bleeding or heavy straining each move the window back a day. That is the app's rule of thumb.")
                        .font(.app(.footnote)).foregroundStyle(.muted)
                }
                Divider()
                DatePicker(info.course == .ongoing ? "Since" : "Started", selection: binding(condition, \.startDate), in: ...Date(), displayedComponents: .date)
                if info.course != .ongoing {
                    Toggle("My clinician gave me a date", isOn: Binding(
                        get: { condition.clinicianDate != nil },
                        set: { on in
                            var c = condition
                            c.clinicianDate = on ? Day.adding(14, to: Date()) : nil
                            store.save(c)
                        }))
                    if let date = condition.clinicianDate {
                        DatePicker("Expected recovery", selection: Binding(
                            get: { date },
                            set: { var c = condition; c.clinicianDate = $0; store.save(c) }), in: condition.startDate..., displayedComponents: .date)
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
                PanelTitle(text: "If you're under 18")
                Text("Timing here comes mostly from adults, so your doctor may expect something different. Go through this page with a parent or guardian.")
                    .font(.app(.subheadline)).foregroundStyle(.muted)
                if ["warts", "sti"].contains(conditionID) {
                    Text("Please see a doctor about this one. If anyone has touched you in a way that felt wrong, it isn't your fault. Tell the doctor or an adult you trust.")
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
            SectionTitle(text: current == nil ? "Steps to recovery" : "Your recovery stages")
            Card {
                VStack(alignment: .leading, spacing: 18) {
                    ForEach(Array(stages.enumerated()), id: \.element.id) { index, stage in
                        row(stage, index: index, current: current)
                    }
                    if current != nil {
                        Text("Based on typical timing. How you feel, and what your clinician sees, matters more.").font(.app(.footnote)).foregroundStyle(.muted)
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
                    Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(.white)
                } else {
                    Text("\(index + 1)").font(.mono(12, medium: true)).foregroundStyle(isNow ? Color.white : Theme.muted)
                }
            }
            .frame(width: 28, height: 28)
            .accessibilityLabel(isPast ? "Done" : (isNow ? "Now" : "Step \(index + 1)"))
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(stage.title).font(.app(.subheadline, .semibold))
                    Spacer()
                    if let day = stage.fromDay {
                        Text(isNow ? "Now" : (day == 0 ? "Start" : "Day \(day + 1)")).font(.mono(11, medium: isNow)).foregroundStyle(isNow ? Theme.ink : Theme.muted)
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
            List {
                ForEach(ConditionInfo.Group.allCases) { group in
                    let matches = ConditionLibrary.all.filter { $0.group == group && isMatch($0) }
                    if !matches.isEmpty {
                        Section(group.rawValue) { ForEach(matches) { info in row(info) } }
                    }
                }
                Section { row(ConditionLibrary.other) }
            }
            .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search conditions")
            .appForm()
            .navigationTitle("Add condition")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .navigationDestination(item: $picked) { info in details(info) }
        }
    }

    private func isMatch(_ info: ConditionInfo) -> Bool {
        let query = search.trimmingCharacters(in: .whitespaces)
        return query.isEmpty || info.name.localizedCaseInsensitiveContains(query) || info.summary.localizedCaseInsensitiveContains(query)
    }

    private func row(_ info: ConditionInfo) -> some View {
        Button { picked = info } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(info.name).foregroundStyle(Theme.ink)
                Text(info.summary).font(.app(.footnote)).foregroundStyle(.muted)
            }
        }
    }

    private func details(_ info: ConditionInfo) -> some View {
        Form {
            if info.id == "other" { TextField("Name", text: $customName) }
            DatePicker(info.course == .ongoing ? "Since when?" : info.startLabel, selection: $date, in: ...Date(), displayedComponents: .date)
            Section {
                Button("Add") {
                    store.save(UserCondition(conditionID: info.id, customName: info.id == "other" ? customName : nil, startDate: date))
                    dismiss()
                }
                .disabled(info.id == "other" && customName.trimmingCharacters(in: .whitespaces).isEmpty)
            } footer: {
                Text(info.courseNote)
            }
        }
        .appForm()
        .navigationTitle(info.name)
        .navigationBarTitleDisplayMode(.inline)
    }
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
            Form {
                Section {
                    Picker("Medicine", selection: $med.medicationID) {
                        Text("Choose").tag("")
                        if !suggested.isEmpty {
                            Section("Common for you") { ForEach(suggested) { Text($0.name).tag($0.id) } }
                        }
                        Section("Creams and antiseptics") {
                            ForEach(MedicationLibrary.all.filter { !suggested.contains($0) && MedicationLibrary.topical.contains($0.id) }) { Text($0.name).tag($0.id) }
                        }
                        Section("Medicines you take") {
                            ForEach(MedicationLibrary.all.filter { !suggested.contains($0) && !MedicationLibrary.topical.contains($0.id) }) { Text($0.name).tag($0.id) }
                        }
                        Text("Something else").tag("other")
                    }
                    .pickerStyle(.navigationLink)
                    if !med.medicationID.isEmpty { TextField("Name on the label", text: $med.name) }
                    TextField("Dose and directions from your label", text: $med.instructions, axis: .vertical)
                } footer: {
                    Text("Motil never suggests a dose. Copy it from your label or prescription."
                        + (store.data.profile.isMinor ? " Under 18, check with a doctor or pharmacist first. Many labels are written for adults." : ""))
                }
                Section("Reminders") {
                    ForEach(med.times.indices, id: \.self) { index in
                        DatePicker("Time \(index + 1)", selection: time(index), displayedComponents: .hourAndMinute)
                    }
                    .onDelete { med.times.remove(atOffsets: $0) }
                    Button("Add a time") { med.times.append(ClockTime(hour: med.times.isEmpty ? 8 : 20, minute: 0)) }
                        .disabled(med.times.count >= 6)
                }
                Section {
                    DatePicker("Started", selection: $med.startDate, in: ...Date(), displayedComponents: .date)
                    Toggle("Fixed course", isOn: Binding(get: { med.courseDays != nil }, set: { med.courseDays = $0 ? 7 : nil }))
                    if let days = med.courseDays {
                        Stepper("\(days) days", value: Binding(get: { days }, set: { med.courseDays = $0 }), in: 1...365)
                    }
                }
                if let info = MedicationLibrary.byID[med.medicationID] {
                    Section("Watch out for") {
                        ForEach(info.caution, id: \.self) { Text($0).font(.app(.subheadline)) }
                    }
                }
                if existing != nil {
                    Section {
                        Button("Stop tracking") { var m = med; m.stoppedDate = Date(); store.save(m); dismiss() }
                        Button("Delete with dose history", role: .destructive) { confirmDelete = true }
                    } footer: {
                        Text("Ask your prescriber before you stop taking a prescription.")
                    }
                }
            }
            .appForm()
            .navigationTitle(existing == nil ? "Add medicine" : "Edit medicine")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        var saved = med
                        saved.times = Array(Set(saved.times)).sorted()
                        store.save(saved)
                        dismiss()
                    }
                    .disabled(med.medicationID.isEmpty || med.name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                if !loaded, let existing { med = existing }
                loaded = true
            }
            .onChange(of: med.medicationID) { old, new in
                // Fill in the name unless the person already typed their own.
                let previous = MedicationLibrary.byID[old]?.name ?? ""
                if med.name.isEmpty || med.name == previous { med.name = MedicationLibrary.byID[new]?.name ?? "" }
            }
            .confirmationDialog("Delete this medicine?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) { store.deleteMedication(med.id); dismiss() }
            }
        }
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
