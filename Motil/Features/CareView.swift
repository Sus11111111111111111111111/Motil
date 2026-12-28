import SwiftUI

struct CareView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.layout) private var layout
    @State private var editing: UserMedication?
    @State private var isAdding = false

    var body: some View {
        Page(fills: true) {
            HStack(alignment: .bottom) {
                PageHeader(title: tr("Care"), detail: tr("Your conditions, medicines and guides"))
                Spacer(minLength: 8)
                RoundButton(symbol: "plus", label: tr("Add medicine")) { isAdding = true }
            }
            if layout == .phone {
                OwnConditions()
                medicines
                guides
                learn
            } else {
                TwoColumns {
                    OwnConditions()
                    medicines
                    learn
                } trailing: {
                    guides
                }
            }
            Text(tr("Motil offers general information, not a diagnosis or treatment. For anything new, severe or worrying, talk to a clinician."))
                .font(.app(.footnote)).foregroundStyle(.muted)
        }
        .sheet(isPresented: $isAdding) { MedicationEditView(existing: nil).panelSheet() }
        .sheet(item: $editing) { MedicationEditView(existing: $0).panelSheet() }
    }

    @ViewBuilder private var medicines: some View {
        SectionTitle(text: tr("Medicines"))
        let meds = store.data.activeMedications
        if meds.isEmpty {
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    Text(tr("Add what you take to get reminders, how-to tips and safety notes.")).font(.app(.subheadline)).foregroundStyle(.muted)
                    Button(tr("Add medicine")) { isAdding = true }.buttonStyle(QuietButtonStyle())
                }
            }
        }
        ForEach(meds) { med in MedicationCard(med: med) { editing = med } }
    }

    @ViewBuilder private var guides: some View {
        SectionTitle(text: tr("Conditions explained"))
        GuideLinks(list: ConditionLibrary.all(minor: store.data.profile.isMinor))
    }

    @ViewBuilder private var learn: some View {
        SectionTitle(text: tr("Learn"))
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

struct MedicationCard: View {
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
                    NavigationLink { ChooseMedicineView(selection: $med.medicationID) } label: {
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

    private func time(_ index: Int) -> Binding<Date> {
        Binding(get: { med.times.indices.contains(index) ? med.times[index].date : Date() },
                set: { if med.times.indices.contains(index) { med.times[index] = ClockTime($0) } })
    }
}

private struct ChooseMedicineView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var selection: String
    @State private var search = ""

    var body: some View {
        Page {
            InputField(tr("Search medicines"), text: $search, icon: "search")
            group(tr("Creams and antiseptics"), MedicationLibrary.all.filter { MedicationLibrary.topical.contains($0.id) })
            group(tr("Medicines you take"), MedicationLibrary.all.filter { !MedicationLibrary.topical.contains($0.id) })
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
