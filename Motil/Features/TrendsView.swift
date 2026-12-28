import Charts
import SwiftUI

struct TrendsView: View {
    @Environment(AppStore.self) private var store
    @State private var days = 30

    var body: some View {
        let logs = Insights.inRange(store.data, days: days)
        NavigationStack {
            Page {
                Picker("Range", selection: $days) {
                    Text("Week").tag(7)
                    Text("Month").tag(30)
                    Text("3 months").tag(90)
                }
                .pickerStyle(.segmented)
                if logs.isEmpty {
                    ContentUnavailableView("No logs in this range", systemImage: "chart.xyaxis.line",
                                           description: Text("Log a movement and your charts will start here."))
                        .padding(.top, 60)
                } else {
                    charts(logs)
                }
                fiberChart
                patterns
                NavigationLink { HistoryView() } label: {
                    Card {
                        HStack {
                            Label("All logs", systemImage: "list.bullet")
                            Spacer()
                            Image(systemName: "chevron.right").font(.app(.footnote)).foregroundStyle(.muted)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
            .navigationTitle("Trends")
        }
    }

    @ViewBuilder private func charts(_ logs: [StoolLog]) -> some View {
        let moves = logs.filter(\.passed)
        let timed = logs.filter { $0.duration != nil }
        let limit = Double(store.data.profile.limitMinutes)
        if !moves.isEmpty {
            let typical = moves.filter { $0.form.isTypical }.count
            FormChart(logs: moves, days: days, summary: "\(Int((Double(typical) / Double(moves.count) * 100).rounded()))% in the typical range")
        }
        if !timed.isEmpty {
            let over = timed.filter { ($0.minutes ?? 0) > limit }.count
            MetricChart(title: "Toilet time", unit: "min", logs: timed, days: days, bars: true, reference: limit, referenceLabel: "Your limit",
                        summary: over == 0 ? "Every visit was within your limit" : "\(over) of \(timed.count) visits went over your limit") { $0.minutes ?? 0 }
        }
        MetricChart(title: "Strain estimate", unit: "of 100", logs: logs, days: days, bars: false, ceiling: 100,
                    summary: "Average level: \(averageLevel(logs))") { Double(StrainEstimator.estimate($0).score) }
        MetricChart(title: "Pain", unit: "of 10", logs: logs, days: days, bars: true, ceiling: 10,
                    summary: painSummary(logs)) { Double($0.pain) }
        if !moves.isEmpty {
            RhythmChart(logs: moves, days: days)
            ColorMix(logs: moves)
        }
    }

    private func averageLevel(_ logs: [StoolLog]) -> String {
        let mean = logs.map { Double(StrainEstimator.estimate($0).score) }.mean ?? 0
        return StrainEstimate(score: Int(mean.rounded()), parts: [], usedHeartRate: false).level.rawValue.lowercased()
    }

    private func painSummary(_ logs: [StoolLog]) -> String {
        let painful = logs.filter { $0.pain > 0 }.count
        return painful == 0 ? "Pain-free in this range" : "Some pain in \(painful) of \(logs.count) visits"
    }

    @ViewBuilder private var fiberChart: some View {
        let values = Insights.daily(days) { store.data.fiber(on: $0) }
        let logged = values.filter { $0.value > 0 }
        if !logged.isEmpty {
            ChartCard(title: "Fiber", value: Format.number(logged.map(\.value).mean ?? 0), unit: "g average",
                      summary: "On the \(logged.count) days you logged food") {
                Chart {
                    ForEach(values) { item in
                        BarMark(x: .value("Day", item.date, unit: .day), y: .value("Grams", item.value))
                            .foregroundStyle(Theme.accent)
                            .cornerRadius(3)
                    }
                    RuleMark(y: .value("Goal", store.data.profile.fiberGoal))
                        .foregroundStyle(Color.secondary)
                        .lineStyle(StrokeStyle(lineWidth: 1))
                        .annotation(position: .top, alignment: .trailing) { Text("Goal").font(.app(.caption2)).foregroundStyle(.muted) }
                }
            }
        }
    }

    @ViewBuilder private var patterns: some View {
        let found = Insights.patterns(store.data).prefix(5)
        SectionTitle(text: "Food patterns")
        Card {
            if found.isEmpty {
                Text("Nothing stands out yet. Patterns need at least 10 movements and 4 meals with the same food.")
                    .font(.app(.subheadline)).foregroundStyle(.muted)
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(Array(found)) { pattern in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(pattern.name).font(.app(.subheadline, .medium))
                                Text("After \(pattern.meals) meals").font(.app(.footnote)).foregroundStyle(.muted)
                            }
                            Spacer()
                            Label("\(Format.number(abs(pattern.difference))) types \(pattern.difference > 0 ? "looser" : "firmer")",
                                  systemImage: pattern.difference > 0 ? "arrow.right" : "arrow.left")
                                .font(.app(.subheadline)).foregroundStyle(.muted)
                        }
                    }
                    Text("These happened together. That doesn't prove the food was the cause.").font(.app(.footnote)).foregroundStyle(.muted)
                }
            }
        }
        let accuracy = Insights.forecastAccuracy(store.data)
        if accuracy.total >= 5 {
            Text("Forecasts landed within one type \(accuracy.hits) of \(accuracy.total) times.").font(.app(.footnote)).foregroundStyle(.muted)
        }
    }
}

struct ChartCard<Plot: View>: View {
    var title: String
    var value: String
    var unit: String
    var summary: String
    @ViewBuilder var plot: Plot

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.app(.headline))
                    BigNumber(value: value, unit: unit, size: 34)
                    Text(summary).font(.app(.subheadline)).foregroundStyle(.muted)
                }
                plot.frame(height: 170)
            }
        }
    }
}

private func dateDomain(_ days: Int) -> ClosedRange<Date> {
    let calendar = Calendar.current
    let start = calendar.startOfDay(for: Day.adding(-(days - 1), to: Date()))
    return start...calendar.startOfDay(for: Day.adding(1, to: Date()))
}

/// Finds the log nearest to where the person is touching.
private func nearest(_ logs: [StoolLog], to date: Date?) -> StoolLog? {
    guard let date else { return nil }
    return logs.min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }
}

private struct FormChart: View {
    var logs: [StoolLog]
    var days: Int
    var summary: String
    @State private var touched: Date?

    var body: some View {
        let selected = nearest(logs, to: touched)
        let shown = selected.map { Double($0.form.rawValue) } ?? logs.map { Double($0.form.rawValue) }.mean ?? 0
        ChartCard(title: "Stool form", value: "Type \(Format.number(shown))", unit: selected == nil ? "average" : "",
                  summary: selected.map { "\($0.form.title), \($0.date.formatted(date: .abbreviated, time: .shortened))" } ?? summary) {
            Chart {
                RectangleMark(yStart: .value("Low", 2.5), yEnd: .value("High", 4.5))
                    .foregroundStyle(Theme.band)
                ForEach(logs) { log in
                    LineMark(x: .value("Date", log.date), y: .value("Type", log.form.rawValue))
                        .foregroundStyle(Theme.accent.opacity(0.35))
                        .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                }
                ForEach(logs) { log in
                    PointMark(x: .value("Date", log.date), y: .value("Type", log.form.rawValue))
                        .foregroundStyle(Theme.accent)
                        .symbolSize(log.id == selected?.id ? 120 : 50)
                }
            }
            .chartXScale(domain: dateDomain(days), range: .plotDimension(startPadding: 20, endPadding: 6))
            .chartXAxis { AxisMarks(preset: .aligned, values: .automatic(desiredCount: 4)) }
            .chartYScale(domain: 0.5...7.5)
            .chartYAxis {
                AxisMarks(values: [1, 4, 7]) { mark in
                    AxisGridLine()
                    AxisValueLabel {
                        switch mark.as(Int.self) {
                        case 1: Text("Solid")
                        case 4: Text("Typical")
                        default: Text("Liquid")
                        }
                    }
                }
            }
            .chartXSelection(value: $touched)
        }
    }
}

private struct MetricChart: View {
    var title: String
    var unit: String
    var logs: [StoolLog]
    var days: Int
    var bars: Bool
    var ceiling: Double?
    var reference: Double?
    var referenceLabel: String = ""
    var summary: String
    var value: (StoolLog) -> Double
    @State private var touched: Date?

    init(title: String, unit: String, logs: [StoolLog], days: Int, bars: Bool, reference: Double? = nil, referenceLabel: String = "",
         ceiling: Double? = nil, summary: String, value: @escaping (StoolLog) -> Double) {
        self.title = title
        self.unit = unit
        self.logs = logs
        self.days = days
        self.bars = bars
        self.reference = reference
        self.referenceLabel = referenceLabel
        self.ceiling = ceiling
        self.summary = summary
        self.value = value
    }

    private var top: Double {
        ceiling ?? max((logs.map(value).max() ?? 1) * 1.15, (reference ?? 0) * 1.25)
    }

    var body: some View {
        let selected = nearest(logs, to: touched)
        let shown = selected.map(value) ?? logs.map(value).mean ?? 0
        ChartCard(title: title, value: Format.number(shown), unit: selected == nil ? "\(unit), average" : unit,
                  summary: selected?.date.formatted(date: .abbreviated, time: .shortened) ?? summary) {
            Chart {
                ForEach(logs) { log in
                    if bars {
                        BarMark(x: .value("Date", log.date), y: .value(title, value(log)), width: .fixed(days > 30 ? 2 : (days > 7 ? 5 : 12)))
                            .foregroundStyle(Theme.accent.opacity(selected == nil || selected?.id == log.id ? 1 : 0.4))
                            .cornerRadius(3)
                    } else {
                        AreaMark(x: .value("Date", log.date), y: .value(title, value(log)))
                            .foregroundStyle(LinearGradient(colors: [Theme.accent.opacity(0.22), Theme.accent.opacity(0)], startPoint: .top, endPoint: .bottom))
                        LineMark(x: .value("Date", log.date), y: .value(title, value(log)))
                            .foregroundStyle(Theme.accent)
                            .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    }
                }
                if !bars, let last = selected ?? logs.last {
                    PointMark(x: .value("Date", last.date), y: .value(title, value(last)))
                        .foregroundStyle(Theme.lime.opacity(0.7))
                        .symbolSize(380)
                    PointMark(x: .value("Date", last.date), y: .value(title, value(last)))
                        .foregroundStyle(Theme.accent)
                        .symbolSize(80)
                }
                if let reference {
                    RuleMark(y: .value("Limit", reference))
                        .foregroundStyle(Color.secondary)
                        .lineStyle(StrokeStyle(lineWidth: 1))
                        .annotation(position: .top, alignment: .trailing) { Text(referenceLabel).font(.app(.caption2)).foregroundStyle(.muted) }
                }
            }
            .chartXScale(domain: dateDomain(days), range: .plotDimension(startPadding: 20, endPadding: 6))
            .chartXAxis { AxisMarks(preset: .aligned, values: .automatic(desiredCount: 4)) }
            .chartYScale(domain: 0...max(1, top))
            .chartYAxis { AxisMarks(values: .automatic(desiredCount: 3)) }
            .chartXSelection(value: $touched)
        }
    }
}

private struct RhythmChart: View {
    var logs: [StoolLog]
    var days: Int

    private struct Slot: Identifiable {
        var hour: Int
        var count: Int
        var id: Int { hour }
    }

    var body: some View {
        let hours = Dictionary(grouping: logs) { Calendar.current.component(.hour, from: $0.date) / 3 * 3 }
        let slots = stride(from: 0, to: 24, by: 3).map { Slot(hour: $0, count: hours[$0]?.count ?? 0) }
        let first = logs.map(\.date).min() ?? Date()
        let span = max(1, min(days, Day.between(first, Date()) + 1))
        ChartCard(title: "Rhythm", value: Format.number(Double(logs.count) / Double(span) * 7), unit: "per week",
                  summary: "Three a week to three a day is typical") {
            Chart(slots) { slot in
                BarMark(x: .value("Time", label(slot.hour)), y: .value("Movements", slot.count))
                    .foregroundStyle(Theme.accent)
                    .cornerRadius(4)
            }
            .chartYAxis { AxisMarks(values: .automatic(desiredCount: 3)) }
        }
    }

    private func label(_ hour: Int) -> String {
        hour == 0 ? "12a" : (hour < 12 ? "\(hour)a" : (hour == 12 ? "12p" : "\(hour - 12)p"))
    }
}

/// Swatches show the real color, so each row also carries its name and count.
private struct ColorMix: View {
    var logs: [StoolLog]

    var body: some View {
        let counts = Dictionary(grouping: logs, by: \.color).mapValues(\.count)
        let rows = StoolColor.allCases.filter { counts[$0] != nil }.sorted { (counts[$0] ?? 0) > (counts[$1] ?? 0) }
        Card {
            VStack(alignment: .leading, spacing: 14) {
                Text("Color").font(.app(.headline))
                ForEach(rows) { color in
                    let count = counts[color] ?? 0
                    HStack(spacing: 12) {
                        Circle().fill(color.swatch).frame(width: 20, height: 20)
                        Text(color.title).font(.app(.subheadline)).frame(width: 100, alignment: .leading)
                        Bar(progress: Double(count) / Double(logs.count), tint: Theme.accent)
                        Text("\(count)").font(.app(.subheadline)).monospacedDigit().foregroundStyle(.muted)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}
