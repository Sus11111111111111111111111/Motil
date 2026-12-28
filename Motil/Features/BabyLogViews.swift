import SwiftUI

extension BabyColor {
    var swatch: Color {
        switch self {
        case .mustard: return Color(hex: 0xD9A92E)
        case .tan: return Color(hex: 0xC59A62)
        case .brown: return Color(hex: 0x8A5F3C)
        case .green: return Color(hex: 0x6E8544)
        case .black: return Color(hex: 0x2B2A2C)
        case .red: return Color(hex: 0xB23A34)
        case .pale: return Color(hex: 0xE9DFC0)
        case .white: return Color(hex: 0xEDECEA)
        }
    }
}

struct DiaperView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var log: DiaperLog
    var baby: Baby
    @State private var confirmDelete = false

    private var isNew: Bool { !store.data.diaperLogs.contains { $0.id == log.id } }

    var body: some View {
        NavigationStack {
            Page {
                ForEach(BabyAlerts.alerts(for: log, baby: baby).sorted { $0.level > $1.level }) { AlertCard(alert: $0) }
                Card {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(tr("What was in it?")).font(.app(.headline))
                        FlowLayout {
                            Chip(title: tr("Wet"), selected: log.wet) { log.wet.toggle() }
                            Chip(title: tr("Stool"), selected: log.isDirty) { log.stool = log.isDirty ? nil : (baby.days(at: log.date) < 4 ? .meconium : .loose) }
                            Chip(title: tr("Rash on the skin"), selected: log.rash, alarming: true) { log.rash.toggle() }
                        }
                    }
                }
                if let stool = log.stool { stoolCards(stool) }
                Card {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(tr("Anything that worries you?")).font(.app(.headline))
                        FlowLayout {
                            ForEach(BabySign.allCases) { sign in
                                Chip(title: sign.title, selected: log.signs.contains(sign), alarming: true) {
                                    if let i = log.signs.firstIndex(of: sign) { log.signs.remove(at: i) } else { log.signs.append(sign) }
                                }
                            }
                        }
                        InputField(tr("Add a note"), text: $log.note, lines: 4)
                    }
                }
                Card { DateRow(tr("When"), date: $log.date, parts: .both, from: baby.birthDate, to: Date()) }
                if !isNew {
                    Card { ActionRow(tr("Delete log"), icon: "trash-2", tint: Theme.bad) { confirmDelete = true } }
                }
            }
            .screen(tr("Diaper"), trailing: BarAction(title: tr("Save")) { store.save(cleaned); dismiss() }, closes: true)
        }
        .dialog(tr("Delete this log?"), isPresented: $confirmDelete, actions: [
            DialogAction(title: tr("Delete"), destructive: true) { store.deleteDiaper(log.id); dismiss() },
        ])
    }

    /// Clears stool details when there was none, so they can't raise an alert.
    private var cleaned: DiaperLog {
        var log = log
        if !log.isDirty { log.color = .mustard; log.blood = .none; log.mucus = false; log.strained = false }
        return log
    }

    @ViewBuilder private func stoolCards(_ stool: BabyStool) -> some View {
        let days = baby.days(at: log.date)
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text(tr("What was it like?")).font(.app(.headline))
                FlowLayout {
                    ForEach(BabyStool.allCases) { kind in Chip(title: kind.title, selected: stool == kind) { log.stool = kind } }
                }
                Text(stool.meaning(days: days)).font(.app(.footnote)).foregroundStyle(.muted)
            }
        }
        Card {
            VStack(alignment: .leading, spacing: 14) {
                PanelTitle(text: tr("Color"), note: log.color.title)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 14) {
                    ForEach(BabyColor.allCases) { color in
                        Button { log.color = color } label: {
                            Circle().fill(color.swatch).frame(width: 44, height: 44)
                                .overlay(Circle().strokeBorder(Theme.hairline, lineWidth: 1))
                                .padding(5)
                                .overlay(Circle().strokeBorder(log.color == color ? Theme.ink : Color.clear, lineWidth: 2.5))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(color.title)
                        .accessibilityAddTraits(log.color == color ? .isSelected : [])
                    }
                }
                Text(log.color.meaning(days: days)).font(.app(.footnote)).foregroundStyle(.muted)
            }
        }
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text(tr("Any blood?")).font(.app(.headline))
                FlowLayout {
                    ForEach(BabyBlood.allCases) { option in Chip(title: option.title, selected: log.blood == option, alarming: option != .none) { log.blood = option } }
                }
                Hairline()
                FlowLayout {
                    Chip(title: tr("Mucus"), selected: log.mucus) { log.mucus.toggle() }
                    Chip(title: tr("Strained or cried"), selected: log.strained) { log.strained.toggle() }
                }
                if log.strained && stool != .pellets && stool != .formed {
                    Text(tr("Straining before soft stool is common in the first 9 months. It isn't constipation.")).font(.app(.footnote)).foregroundStyle(.muted)
                }
            }
        }
    }
}

struct FeedView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var feed: FeedLog

    private var isNew: Bool { !store.data.feedLogs.contains { $0.id == feed.id } }

    var body: some View {
        NavigationStack {
            Page {
                Card {
                    VStack(alignment: .leading, spacing: 16) {
                        PillPicker(options: FeedLog.Kind.allCases.map { ($0, $0.title) }, selection: $feed.kind)
                        Hairline()
                        switch feed.kind {
                        case .breast:
                            Ruler(title: tr("Minutes"), value: number(\.minutes, or: 15), range: 0...90, label: { tr("\($0) min") })
                        case .bottle, .water:
                            StepRow(tr("Amount"), text: tr("\(Int(feed.milliliters ?? 0)) ml"), value: Binding(get: { feed.milliliters ?? 0 }, set: { feed.milliliters = $0 }), in: 0...400, step: 10)
                        case .solids:
                            InputField(tr("What did they eat?"), text: $feed.what, lines: 3)
                        }
                    }
                }
                if let warning { Text(warning).font(.app(.subheadline, .medium)).padding(.horizontal, 6) }
                if feed.kind == .bottle { bottleTimes } else {
                    Card { DateRow(tr("When"), date: $feed.date, parts: .both, from: store.data.baby?.birthDate ?? .distantPast, to: Date()) }
                }
                if !isNew { Card { ActionRow(tr("Delete"), icon: "trash-2", tint: Theme.bad) { store.deleteFeed(feed.id); dismiss() } } }
            }
            .screen(tr("Feed"), trailing: BarAction(title: tr("Save")) { store.save(cleaned); dismiss() }, closes: true)
        }
    }

    /// When the bottle began and when it was empty.
    private var bottleTimes: some View {
        RowGroup(note: feed.bottleTime.map { tr("This bottle took \(Int(($0 / 60).rounded())) min.") } ?? "") {
            DateRow(tr("Bottle started"), date: $feed.date, parts: .both, from: store.data.baby?.birthDate ?? .distantPast, to: Date())
            Hairline()
            SwitchRow(tr("Bottle is empty"), isOn: Binding(get: { feed.ended != nil }, set: { on in
                feed.ended = on ? min(Date(), feed.date.addingTimeInterval(20 * 60)) : nil
                if on { feed.running = nil }
            }))
            if let ended = feed.ended {
                Hairline()
                DateRow(tr("Empty at"), date: Binding(get: { max(ended, feed.date) }, set: { feed.ended = $0 }), parts: .both, from: feed.date, to: Date())
            }
        }
    }

    private var cleaned: FeedLog {
        var feed = feed
        if feed.kind != .bottle { feed.ended = nil; feed.running = nil }
        if let ended = feed.ended, ended < feed.date { feed.ended = feed.date }
        if feed.kind == .breast { feed.minutes = feed.minutes ?? 15 } else { feed.minutes = nil }
        if feed.kind == .breast || feed.kind == .solids { feed.milliliters = nil }
        if feed.kind != .solids { feed.what = "" }
        return feed
    }

    private var warning: String? {
        guard let months = store.data.baby?.months(at: feed.date) else { return nil }
        if feed.kind == .water && months < 6 { return tr("Babies under 6 months don't need water. It can fill them up without feeding them, and too much is dangerous.") }
        if feed.kind == .solids && months < 4 { return tr("Solid food isn't recommended before 4 months. Most babies are ready at about 6 months.") }
        if feed.kind == .solids && months < 12 { return tr("No honey before 12 months.") }
        return nil
    }

    private func number(_ path: WritableKeyPath<FeedLog, Int?>, or start: Int) -> Binding<Int> {
        Binding(get: { feed[keyPath: path] ?? start }, set: { feed[keyPath: path] = $0 })
    }
}

/// Every diaper, newest first.
struct BabyHistoryView: View {
    @Environment(AppStore.self) private var store
    @State private var open: DiaperLog?
    var baby: Baby

    var body: some View {
        let days = Dictionary(grouping: store.data.diaperLogs) { Calendar.app.startOfDay(for: $0.date) }
        Page {
            if days.isEmpty { Text(tr("Nothing logged yet")).foregroundStyle(.muted).padding(.horizontal, 6) }
            ForEach(days.keys.sorted(by: >), id: \.self) { day in
                RowGroup(day.formatted(Language.dates.weekday(.wide).day().month(.wide))) {
                    let logs = (days[day] ?? []).sorted { $0.date > $1.date }
                    ForEach(logs) { log in
                        if log.id != logs.first?.id { Hairline() }
                        Button { open = log } label: { row(log) }.buttonStyle(.plain)
                    }
                }
            }
        }
        .screen(tr("Diapers"))
        .sheet(item: $open) { DiaperView(log: $0, baby: baby).panelSheet() }
    }

    private func row(_ log: DiaperLog) -> some View {
        HStack(spacing: 12) {
            Circle().fill(log.isDirty ? log.color.swatch : Theme.sky).frame(width: 16, height: 16).overlay(Circle().strokeBorder(Theme.hairline, lineWidth: 1))
            VStack(alignment: .leading, spacing: 2) {
                Text(log.stool?.title ?? (log.wet ? tr("Wet") : tr("Dry"))).font(.app(.subheadline, .medium))
                let extras = [log.isDirty && log.wet ? tr("Wet") : nil, log.blood == .none ? nil : tr("Blood"), log.rash ? tr("Rash") : nil].compactMap { $0 } + log.signs.map(\.title)
                if !extras.isEmpty { Text(extras.joined(separator: " · ")).font(.app(.footnote)).foregroundStyle(.muted) }
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            Text(log.date.shown(date: .omitted, time: .shortened)).font(.mono(12)).foregroundStyle(.muted)
        }
        .frame(minHeight: 40)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
