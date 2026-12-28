import SwiftUI

struct StoolLogView: View {
    @Environment(AppStore.self) private var store
    @State var log: StoolLog
    var isNew: Bool
    @State private var showAllResidues = false
    @State private var confirmDiscard = false

    var body: some View {
        NavigationStack {
            Page {
                outcome
                if log.passed {
                    formCard
                    colorCard
                }
                comfortCard
                bleedingCard
                if log.passed { residueCard }
                extrasCard
                timeCard
            }
            .navigationTitle(isNew ? "How did it go?" : "Edit log")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(isNew ? "Discard" : "Cancel") {
                        if isNew { confirmDiscard = true } else { store.flow = nil }
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button("Save") { store.save(cleaned, isNew: isNew) }
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.horizontal, 24)
                    .padding(.vertical, 10)
                    .background(Theme.canvas, ignoresSafeAreaEdges: .bottom)
            }
            .confirmationDialog("Discard this log?", isPresented: $confirmDiscard, titleVisibility: .visible) {
                Button("Discard", role: .destructive) { store.cancelSession() }
                Button("Keep editing", role: .cancel) {}
            }
        }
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
                Text("Did anything come out?").font(.app(.headline))
                Picker("Did anything come out?", selection: $log.passed) {
                    Text("Yes").tag(true)
                    Text("Nothing").tag(false)
                }
                .pickerStyle(.segmented)
            }
        }
    }

    private var formValue: Binding<Double> {
        Binding(get: { Double(log.form.rawValue) }, set: { log.form = .nearest(to: $0) })
    }

    private var formCard: some View {
        Card {
            VStack(spacing: 14) {
                StoolArt(form: log.form, color: log.color)
                    .frame(height: 140)
                    .animation(.easeInOut(duration: 0.2), value: log.form)
                VStack(spacing: 4) {
                    Text(log.form.title).font(.app(.title2, .medium))
                    Text(log.form.detail).font(.app(.subheadline)).foregroundStyle(.muted).multilineTextAlignment(.center)
                    Text("Bristol type \(log.form.rawValue)").font(.app(.caption)).foregroundStyle(.muted)
                }
                Slider(value: formValue, in: 1...7, step: 1) { Text("Stool form") }
                    .tint(Theme.accent)
                    .accessibilityValue("Type \(log.form.rawValue), \(log.form.title)")
                HStack {
                    Text("Solid")
                    Spacer()
                    Text("Liquid")
                }
                .font(.app(.footnote))
                .foregroundStyle(.muted)
            }
            .frame(maxWidth: .infinity)
            .sensoryFeedback(.selection, trigger: log.form)
        }
    }

    private var colorCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("Color").font(.app(.headline))
                    Spacer()
                    Text(log.color.title).foregroundStyle(.muted)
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
                ScaleSlider(title: log.passed && log.form.isLoose ? "Did the diarrhea hurt?" : "Did it hurt?",
                            value: $log.pain, low: "No pain", high: "Worst pain")
                Divider()
                ScaleSlider(title: "How hard did you push?", value: $log.effort, low: "Effortless", high: "Very hard")
            }
        }
    }

    private var bleedingCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("Any blood?").font(.app(.headline))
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
                Text("Undigested food").font(.app(.headline))
                Text(expected.isEmpty ? "Did you see or feel any pieces of food?" : "Based on your meals, you might notice these.")
                    .font(.app(.subheadline)).foregroundStyle(.muted)
                FlowLayout {
                    ForEach(shown) { residue in
                        Chip(title: residue.title, selected: log.residues.contains(residue)) { toggle(residue) }
                    }
                    if !showAllResidues { Chip(title: "Something else", selected: false) { showAllResidues = true } }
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
                Text("Anything else?").font(.app(.headline))
                FlowLayout {
                    Chip(title: "Urgent", selected: log.urgent) { log.urgent.toggle() }
                    if log.passed { Chip(title: "Mucus", selected: log.mucus) { log.mucus.toggle() } }
                    Chip(title: "Not fully empty", selected: log.incomplete) { log.incomplete.toggle() }
                    ForEach(WarningSign.allCases) { sign in
                        Chip(title: sign.title, selected: log.warningSigns.contains(sign), alarming: true) { toggle(sign) }
                    }
                }
                TextField("Add a note", text: $log.note, axis: .vertical)
                    .lineLimit(1...4)
                    .padding(12)
                    .background(Theme.raised, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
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
                DatePicker("When", selection: $log.date, in: ...Date())
                Divider()
                Stepper(value: minutes, in: 0...180) {
                    HStack {
                        Text("On the toilet")
                        Spacer()
                        Text(log.duration == nil ? "Not timed" : (minutes.wrappedValue == 0 ? "Under 1 min" : "\(minutes.wrappedValue) min"))
                            .foregroundStyle(.muted)
                    }
                }
            }
        }
    }
}

struct ScaleSlider: View {
    var title: String
    @Binding var value: Int
    var low: String
    var high: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title).font(.app(.headline))
                Spacer()
                Text("\(value)").font(.app(.title3, .medium)).monospacedDigit()
            }
            Slider(value: Binding(get: { Double(value) }, set: { value = Int($0.rounded()) }), in: 0...10, step: 1) { Text(title) }
                .tint(Theme.accent)
                .accessibilityValue("\(value) out of 10")
            HStack {
                Text(low)
                Spacer()
                Text(high)
            }
            .font(.app(.footnote))
            .foregroundStyle(.muted)
        }
    }
}
