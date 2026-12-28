import SwiftUI

struct HistoryView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        let logs = store.data.stools.sorted { $0.date > $1.date }
        Page {
            if logs.isEmpty {
                Card {
                    VStack(alignment: .leading, spacing: 6) {
                        PanelTitle(text: tr("No logs yet"))
                        Text(tr("Your movements will appear here.")).font(.app(.subheadline)).foregroundStyle(.muted)
                    }
                }
            }
            LazyVStack(spacing: 10) {
                ForEach(logs) { log in
                    NavigationLink { LogDetailView(logID: log.id) } label: { HistoryRow(log: log) }.buttonStyle(.plain)
                }
            }
        }
        .screen(tr("All logs"))
    }
}

private struct HistoryRow: View {
    var log: StoolLog

    var body: some View {
        HStack(spacing: 14) {
            if log.passed {
                StoolArt(form: log.form, color: log.color).frame(width: 72, height: 44)
            } else {
                Icon("minus", size: 20).foregroundStyle(.muted).frame(width: 72, height: 44)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(log.passed ? tr("Type \(log.form.rawValue) · \(log.form.title)") : tr("Nothing came")).font(.app(.subheadline, .medium))
                Text(detail).font(.app(.footnote)).foregroundStyle(.muted).multilineTextAlignment(.leading)
            }
            Spacer(minLength: 0)
            ArrowDot()
        }
        .padding(14)
        .panel(26)
        .contentShape(Rectangle())
    }

    private var detail: String {
        var parts = [log.date.shown(date: .abbreviated, time: .shortened)]
        if let m = log.minutes { parts.append(tr("\(Int(m.rounded())) min")) }
        if log.pain > 0 { parts.append(tr("pain \(log.pain)")) }
        if log.bleeding != .none { parts.append(tr("blood")) }
        return parts.joined(separator: " · ")
    }
}

struct LogDetailView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var confirmDelete = false
    var logID: UUID

    var body: some View {
        Page {
            if let log = store.data.stools.first(where: { $0.id == logID }) {
                if log.passed {
                    Card {
                        VStack(spacing: 12) {
                            StoolArt(form: log.form, color: log.color).frame(height: 120)
                            Text(log.form.title).font(.app(.title3))
                            Text(log.color.meaning).font(.app(.subheadline)).foregroundStyle(.muted).multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                Card { facts(log) }
                StrainCard(log: log)
                ForEach(AlertEngine.alerts(for: log, data: store.data)) { AlertCard(alert: $0) }
                Card { ActionRow(tr("Delete log"), icon: "trash-2", tint: Theme.bad) { confirmDelete = true } }
            }
        }
        .screen(tr("Log"), trailing: BarAction(title: tr("Edit")) {
            if let log = store.data.stools.first(where: { $0.id == logID }) { store.flow = .log(log, isNew: false) }
        })
        .dialog(tr("Delete this log?"), isPresented: $confirmDelete, actions: [
            DialogAction(title: tr("Delete"), destructive: true) { dismiss(); store.deleteStool(logID) },
        ])
    }

    private func facts(_ log: StoolLog) -> some View {
        VStack(spacing: 12) {
            fact(tr("When"), log.date.shown(date: .abbreviated, time: .shortened))
            fact(tr("On the toilet"), log.duration.map(Format.clock) ?? tr("Not timed"))
            if log.passed { fact(tr("Color"), log.color.title) }
            fact(tr("Pain"), tr("\(log.pain) of 10"))
            fact(tr("Effort"), tr("\(log.effort) of 10"))
            fact(tr("Blood"), log.bleeding.title)
            if !log.residues.isEmpty { fact(tr("Undigested"), log.residues.map(\.title).joined(separator: ", ")) }
            if !log.warningSigns.isEmpty { fact(tr("Symptoms"), log.warningSigns.map(\.title).joined(separator: ", ")) }
            if !flags(log).isEmpty { fact(tr("Also"), flags(log)) }
            if !log.note.isEmpty { fact(tr("Note"), log.note) }
        }
    }

    private func flags(_ log: StoolLog) -> String {
        var out: [String] = []
        if log.urgent { out.append(tr("Urgent")) }
        if log.mucus { out.append(tr("Mucus")) }
        if log.incomplete { out.append(tr("Not fully empty")) }
        return out.joined(separator: ", ")
    }

    private func fact(_ name: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(name).foregroundStyle(.muted)
            Spacer()
            Text(value).multilineTextAlignment(.trailing)
        }
        .font(.app(.subheadline))
        .accessibilityElement(children: .combine)
    }
}
