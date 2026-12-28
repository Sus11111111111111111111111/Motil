import SwiftUI

struct StoolLogView: View {
    @Environment(AppStore.self) private var store
    @State var log: StoolLog
    var isNew: Bool
    @State private var showAllResidues = false
    @State private var confirmDiscard = false

    var body: some View {
            Page(fills: true) {
                TwoColumns {
                    outcome
                    if log.passed {
                        formCard
                        colorCard
                    }
                } trailing: {
                    comfortCard
                    bleedingCard
                    if log.passed { residueCard }
                    extrasCard
                    timeCard
                }
            }
            .screen(isNew ? tr("How did it go?") : tr("Edit log"), leading: BarAction(title: isNew ? tr("Discard") : tr("Cancel")) {
                if isNew { confirmDiscard = true } else { store.flow = nil }
            })
            .safeAreaInset(edge: .bottom) {
                Button(tr("Save")) { store.save(cleaned, isNew: isNew) }
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.horizontal, 24)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity)
                    .background { BottomFade() }
            }
            .dialog(tr("Discard this log?"), isPresented: $confirmDiscard, cancel: tr("Keep editing"), actions: [
                DialogAction(title: tr("Discard"), destructive: true) { store.cancelSession() },
            ])
    }

    /// Clears stool details when nothing came, so they can't skew the statistics.
    private var cleaned: StoolLog {
        var log = log
        if !log.passed { log.residues = []; log.color = .brown; log.mucus = false }
        return log
    }

    private var outcome: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text(tr("Did anything come out?")).font(.app(.headline))
                PillPicker(options: [(true, tr("Yes")), (false, tr("Nothing came"))], selection: $log.passed)
            }
        }
    }

    private var formCard: some View {
        Card(padding: 18) {
            VStack(spacing: 16) {
                PanelTitle(text: tr("What was it like?"), note: tr("type \(log.form.rawValue)"))
                StoolArt(form: log.form, color: log.color)
                    .frame(height: 150)
                    .id(log.form)
                    .transition(.opacity)
                    .animation(.easeInOut(duration: 0.2), value: log.form)
                VStack(spacing: 4) {
                    Text(log.form.title).font(.app(.title2))
                    Text(log.form.detail).font(.app(.subheadline)).foregroundStyle(.muted).multilineTextAlignment(.center)
                }
                HStack(spacing: 4) {
                    ForEach(StoolForm.allCases) { form in
                        let on = form == log.form
                        Button { log.form = form } label: {
                            VStack(spacing: 5) {
                                Image("Stool\(form.rawValue)").resizable().scaledToFit()
                                    .colorMultiply(on ? log.color.clay : Color(hex: 0xC9CEDA))
                                    .frame(height: 24)
                                Text("\(form.rawValue)").font(.mono(12, medium: true))
                            }
                            .foregroundStyle(on ? Color.white : Theme.muted)
                            .padding(.horizontal, 4)
                            .frame(maxWidth: .infinity, minHeight: 60)
                            .background(on ? Theme.ink : Theme.raised, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(tr("Type \(form.rawValue), \(form.title)"))
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                HStack {
                    Text(tr("Solid"))
                    Spacer()
                    Text(tr("Liquid"))
                }
                .font(.mono(11))
                .foregroundStyle(.muted)
            }
            .sensoryFeedback(.selection, trigger: log.form)
        }
    }

    private var colorCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    PanelTitle(text: tr("Color"), note: log.color.title.lowercased())
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 14) {
                    ForEach(StoolColor.allCases) { color in
                        Button { log.color = color } label: {
                            Circle()
                                .fill(color.swatch)
                                .frame(width: 44, height: 44)
                                .padding(5)
                                .overlay(Circle().strokeBorder(log.color == color ? Theme.ink : Color.clear, lineWidth: 2.5))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(color.title)
                        .accessibilityAddTraits(log.color == color ? .isSelected : [])
                    }
                }
                Text(log.color.meaning).font(.app(.footnote)).foregroundStyle(.muted)
            }
        }
    }

    private var comfortCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 18) {
                ScaleSlider(title: log.passed && log.form.isLoose ? tr("Did the diarrhea hurt?") : tr("Did it hurt?"),
                            value: $log.pain, low: tr("No pain"), high: tr("Worst pain"))
                Hairline()
                ScaleSlider(title: tr("How hard did you push?"), value: $log.effort, low: tr("Effortless"), high: tr("Very hard"))
            }
        }
    }

    private var bleedingCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text(tr("Any blood?")).font(.app(.headline))
                FlowLayout {
                    ForEach(Bleeding.allCases) { option in
                        Chip(title: option.title, selected: log.bleeding == option, alarming: option != .none) { log.bleeding = option }
                    }
                }
            }
        }
    }

    private var residueCard: some View {
        let expected = store.forecast().residues.map(\.residue)
        let shown = showAllResidues ? expected + Residue.allCases.filter { !expected.contains($0) }
            : expected + log.residues.filter { !expected.contains($0) }
        return Card {
            VStack(alignment: .leading, spacing: 12) {
                Text(tr("Undigested food")).font(.app(.headline))
                Text(expected.isEmpty ? tr("Did you see or feel any pieces of food?") : tr("Based on your meals, you might notice these."))
                    .font(.app(.subheadline)).foregroundStyle(.muted)
                FlowLayout {
                    ForEach(shown) { residue in
                        Chip(title: residue.title, selected: log.residues.contains(residue)) { toggle(residue) }
                    }
                    if !showAllResidues { Chip(title: tr("Something else"), selected: false) { showAllResidues = true } }
                }
            }
        }
    }

    private func toggle(_ residue: Residue) {
        if let i = log.residues.firstIndex(of: residue) { log.residues.remove(at: i) } else { log.residues.append(residue) }
    }

    private func toggle(_ sign: WarningSign) {
        if let i = log.warningSigns.firstIndex(of: sign) { log.warningSigns.remove(at: i) } else { log.warningSigns.append(sign) }
    }

    private var extrasCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text(tr("Anything else?")).font(.app(.headline))
                FlowLayout {
                    Chip(title: tr("Urgent"), selected: log.urgent) { log.urgent.toggle() }
                    if log.passed { Chip(title: tr("Mucus"), selected: log.mucus) { log.mucus.toggle() } }
                    Chip(title: tr("Not fully empty"), selected: log.incomplete) { log.incomplete.toggle() }
                    ForEach(WarningSign.allCases) { sign in
                        Chip(title: sign.title, selected: log.warningSigns.contains(sign), alarming: true) { toggle(sign) }
                    }
                }
                InputField(tr("Add a note"), text: $log.note, lines: 4)
            }
        }
    }

    private var minutes: Binding<Int> {
        Binding(get: { Int(((log.duration ?? 0) / 60).rounded()) },
                set: { log.duration = $0 == 0 ? nil : TimeInterval($0 * 60) })
    }

    private var timeCard: some View {
        Card {
            VStack(spacing: 14) {
                DateRow(tr("When"), date: $log.date, parts: .both, to: Date())
                Hairline()
                StepRow(tr("On the toilet"), text: log.duration == nil ? tr("Not timed") : (minutes.wrappedValue == 0 ? tr("Under 1 min") : tr("\(minutes.wrappedValue) min")),
                        value: minutes, in: 0...180, step: 1)
            }
        }
    }
}

/// Lets content fade away behind a floating button.
struct BottomFade: View {
    var body: some View {
        LinearGradient(stops: [
            Gradient.Stop(color: Theme.canvas.opacity(0), location: 0),
            Gradient.Stop(color: Theme.canvas.opacity(0.95), location: 0.4),
            Gradient.Stop(color: Theme.canvas, location: 1),
        ], startPoint: .top, endPoint: .bottom)
        .ignoresSafeArea(edges: .bottom)
        .accessibilityHidden(true)
    }
}
