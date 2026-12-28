import Charts
import SwiftUI

struct TrendsView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.layout) private var layout
    @State private var days = 30
    @State private var healthProblem: String?

    var body: some View {
        let logs = Insights.inRange(store.data, days: days)
        Page(fills: true) {
            PageHeader(title: tr("Trends"), detail: logs.isEmpty ? tr("Your charts start with the first log") : tr("\(logs.count) visits in this range"))
            TwoColumns {
                VisitsPanel(days: $days)
            } trailing: {
                if !logs.isEmpty { comfort(logs) }
                if layout != .phone { ColorMix(logs: logs.filter(\.passed)) }
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 330), spacing: Theme.gap, alignment: .top)], spacing: Theme.gap) {
                if !logs.isEmpty { charts(logs) }
                fiberChart
            }
            TwoColumns {
                VStack(alignment: .leading, spacing: Theme.gap) { health }
            } trailing: {
                VStack(alignment: .leading, spacing: Theme.gap) { patterns }
            }
        }
    }

    private func comfort(_ logs: [StoolLog]) -> some View {
        let shown = Array(logs.suffix(24))
        let strain = shown.map { Double(StrainEstimator.estimate($0).score) / 100 }
        let hardest = shown.indices.max { strain[$0] + Double(shown[$0].pain) / 10 < strain[$1] + Double(shown[$1].pain) / 10 }
        let note = hardest.map { tr("Hardest visit: \(shown[$0].date.formatted(Language.dates.day().month(.abbreviated)))") } ?? ""
        return StripCard(title: tr("Pain and strain"), tag: tr("Last \(shown.count)"), footer: note, link: "") {
            TraceStrip(topName: tr("Pain"), bottomName: tr("Strain"), top: shown.map { Double($0.pain) / 10 }, bottom: strain, focus: hardest)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(tr("Pain and strain over the last \(shown.count) visits. \(note). The charts below have the details."))
    }

    @ViewBuilder private var health: some View {
        let range = store.healthDays.suffix(days)
        let metrics = HealthMetric.allCases.compactMap { metric in HealthInsights.average(metric, Array(range)).map { (metric, $0) } }
        if store.data.profile.healthAll == true {
            SectionTitle(text: tr("Apple Health"))
            Card {
                if metrics.isEmpty {
                    Text(tr("No data yet. In the Health app, tap your picture, then Apps, then Motil, and check what's switched on."))
                        .font(.app(.subheadline)).foregroundStyle(.muted)
                } else {
                    VStack(alignment: .leading, spacing: 16) {
                        PanelTitle(text: tr("Daily averages"), note: tr("\(range.count) days"))
                        ForEach(metrics, id: \.0) { metric, value in
                            HStack(alignment: .firstTextBaseline) {
                                Text(metric.title).font(.app(.subheadline)).foregroundStyle(.muted)
                                Spacer()
                                BigNumber(value: metric == .steps ? Int(value).formatted(.number.locale(Language.locale)) : Format.number(value), unit: metric == .steps ? "" : metric.unit, size: 20)
                            }
                            .accessibilityElement(children: .combine)
                        }
                        let symptoms = HealthInsights.symptoms(Array(range))
                        if !symptoms.isEmpty {
                            Hairline()
                            Text(tr("Symptoms logged: ") + symptoms.prefix(4).map { $0.days == 1 ? tr("\($0.name.lowercased()) on 1 day") : tr("\($0.name.lowercased()) on \($0.days) days") }.joined(separator: ", "))
                                .font(.app(.subheadline))
                        }
                    }
                }
            }
            let links = HealthInsights.links(store.healthDays, movements: store.data.movements)
            if !links.isEmpty {
                Card {
                    VStack(alignment: .leading, spacing: 16) {
                        PanelTitle(text: tr("What goes with better days"), note: tr("typical form"))
                        ForEach(links) { link in
                            VStack(alignment: .leading, spacing: 10) {
                                SpectrumRow(name: tr("More \(link.metric.title.lowercased())"), progress: link.withMore, value: percent(link.withMore), colors: Spectrum.sea)
                                SpectrumRow(name: tr("Less"), progress: link.withLess, value: percent(link.withLess), colors: Spectrum.gray)
                            }
                        }
                        Text(tr("Split at your own midpoint. These happened together, which doesn't prove one caused the other.")).font(.app(.footnote)).foregroundStyle(.muted)
                    }
                }
            }
        } else if HealthService.isAllowedBySigning {
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    PanelTitle(text: tr("See what goes with better days"))
                    Text(tr("Let Motil read sleep, steps, water, fiber, heart and gut symptoms from Apple Health. It stays on this device."))
                        .font(.app(.subheadline)).foregroundStyle(.muted)
                    Button(tr("Use Apple Health data")) { Task { healthProblem = await store.connectHealth(everything: true) } }.buttonStyle(QuietButtonStyle())
                    if let healthProblem { Text(healthProblem).font(.app(.footnote)) }
                }
            }
        }
    }

    private func percent(_ value: Double) -> String { "\(Int((value * 100).rounded()))%" }

    @ViewBuilder private func charts(_ logs: [StoolLog]) -> some View {
        let moves = logs.filter(\.passed)
        let timed = logs.filter { $0.duration != nil }
        let limit = Double(store.data.profile.limitMinutes)
        if !moves.isEmpty {
            let typical = moves.filter { $0.form.isTypical }.count
            FormChart(logs: moves, days: days, summary: tr("\(Int((Double(typical) / Double(moves.count) * 100).rounded()))% in the typical range"))
        }
        if !timed.isEmpty {
            let over = timed.filter { ($0.minutes ?? 0) > limit }.count
            MetricChart(title: tr("Toilet time"), unit: tr("min"), logs: timed, days: days, bars: true, reference: limit, referenceLabel: tr("Your limit"),
                        summary: over == 0 ? tr("Every visit was within your limit") : tr("\(over) of \(timed.count) visits went over your limit")) { $0.minutes ?? 0 }
        }
        MetricChart(title: tr("Strain estimate"), unit: tr("of 100"), logs: logs, days: days, bars: false, ceiling: 100,
                    summary: tr("Average level: \(averageLevel(logs))")) { Double(StrainEstimator.estimate($0).score) }
        MetricChart(title: tr("Pain"), unit: tr("of 10"), logs: logs, days: days, bars: true, ceiling: 10,
                    summary: painSummary(logs)) { Double($0.pain) }
        if !moves.isEmpty {
            RhythmChart(logs: moves, days: days)
            if layout == .phone { ColorMix(logs: moves) }
        }
    }

    private func averageLevel(_ logs: [StoolLog]) -> String {
        let mean = logs.map { Double(StrainEstimator.estimate($0).score) }.mean ?? 0
        return StrainEstimate(score: Int(mean.rounded()), parts: [], usedHeartRate: false).level.title.lowercased()
    }

    private func painSummary(_ logs: [StoolLog]) -> String {
        let painful = logs.filter { $0.pain > 0 }.count
        return painful == 0 ? tr("Pain-free in this range") : tr("Some pain in \(painful) of \(logs.count) visits")
    }

    @ViewBuilder private var fiberChart: some View {
        let values = Insights.daily(days) { store.data.fiber(on: $0) }
        let logged = values.filter { $0.value > 0 }
        if !logged.isEmpty {
            ChartCard(title: tr("Fiber"), value: Format.number(logged.map(\.value).mean ?? 0), unit: tr("g average"),
                      summary: tr("On the \(logged.count) days you logged food")) {
                Chart {
                    ForEach(values) { item in
                        BarMark(x: .value("Day", item.date), y: .value("Grams", item.value), width: .fixed(days > 30 ? 2 : (days > 7 ? 5 : 12)))
                            .foregroundStyle(LinearGradient(colors: [Color(hex: 0x3FB79A), Color(hex: 0x213F95)], startPoint: .top, endPoint: .bottom))
                            .cornerRadius(3)
                    }
                    RuleMark(y: .value("Goal", store.data.profile.fiberGoal))
                        .foregroundStyle(Theme.muted)
                        .lineStyle(StrokeStyle(lineWidth: 1))
                        .annotation(position: .top, alignment: .trailing) { Text(tr("Goal")).font(.app(.caption2)).foregroundStyle(.muted) }
                }
                .chartXScale(domain: dateDomain(days), range: .plotDimension(startPadding: 20, endPadding: 6))
                .chartXAxis { dateMarks() }
                .chartYAxis { numberMarks() }
            }
        }
    }

    @ViewBuilder private var patterns: some View {
        let found = Insights.patterns(store.data).prefix(5)
        SectionTitle(text: tr("Food patterns"))
        Card {
            if found.isEmpty {
                Text(tr("Nothing stands out yet. Patterns need at least 10 movements and 4 meals with the same food."))
                    .font(.app(.subheadline)).foregroundStyle(.muted)
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(Array(found)) { pattern in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(pattern.name).font(.app(.subheadline, .medium))
                                Text(tr("After \(pattern.meals) meals")).font(.app(.footnote)).foregroundStyle(.muted)
                            }
                            Spacer()
                            IconText(tr("\(Format.number(abs(pattern.difference))) types \(pattern.difference > 0 ? tr("looser") : tr("firmer"))"),
                                     icon: pattern.difference > 0 ? "arrow-right" : "arrow-left", size: 14)
                                .font(.app(.subheadline)).foregroundStyle(.muted)
                        }
                    }
                    Text(tr("These happened together. That doesn't prove the food was the cause.")).font(.app(.footnote)).foregroundStyle(.muted)
                }
            }
        }
        let accuracy = Insights.forecastAccuracy(store.data)
        if accuracy.total >= 5 {
            Text(tr("Forecasts landed within one type \(accuracy.hits) of \(accuracy.total) times.")).font(.app(.footnote)).foregroundStyle(.muted)
        }
    }
}

/// The design's four-tile panel.
struct VisitsPanel: View {
    @Environment(AppStore.self) private var store
    @Binding var days: Int

    var body: some View {
        let logs = Insights.inRange(store.data, days: days)
        let moves = logs.filter(\.passed)
        let typical = moves.map(\.form.isTypical)
        let share = moves.isEmpty ? nil : Int((Double(typical.filter { $0 }.count) / Double(moves.count) * 100).rounded())
        let minutes = logs.compactMap(\.minutes)
        let limit = Double(store.data.profile.limitMinutes)
        let over = minutes.filter { $0 > limit }.count
        let hours = Dictionary(grouping: moves) { Calendar.app.component(.hour, from: $0.date) }.mapValues(\.count)
        let usual = hours.max { ($0.value, $1.key) < ($1.value, $0.key) }?.key
        let easy = logs.map { StrainEstimator.estimate($0).level == .low && $0.pain <= 2 }
        let easyShare = logs.isEmpty ? nil : Int((Double(easy.filter { $0 }.count) / Double(logs.count) * 100).rounded())
        return Card(padding: 18) {
            VStack(alignment: .leading, spacing: 16) {
                PillPicker(options: [(7, tr("Week")), (30, tr("Month")), (90, tr("3 months"))], selection: $days)
                NavigationLink { HistoryView() } label: {
                    HStack {
                        Text(tr("Your visits")).font(.app(.title2))
                        Spacer()
                        Text(tr("All logs")).font(.app(.footnote, .medium)).foregroundStyle(.muted)
                        ArrowDot(size: 32)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                TilePair {
                    ReadingTile(title: tr("Form"), wash: nil, value: share.map { "\($0)" } ?? "–", unit: share == nil ? "" : "%",
                                caption: tr("in the typical range")) { VisitMap(typical: typical) }
                    ReadingTile(title: tr("Toilet time"), wash: .coral, value: minutes.mean.map { Format.number($0) } ?? "–", unit: minutes.isEmpty ? "" : tr("min"),
                                caption: minutes.isEmpty ? tr("No timed visits") : (over == 0 ? tr("All under your limit") : tr("\(over) of \(minutes.count) over your limit"))) {
                        LimitSlider(progress: (minutes.mean ?? 0) / limit)
                    }
                }
                TilePair {
                    ReadingTile(title: tr("Usual time"), wash: nil, value: usual.map(clock) ?? "–",
                                caption: usual == nil ? tr("Shows after a few logs") : tr("Midnight to midnight")) { DayTrace(hours: hours) }
                    ReadingTile(title: tr("Easy visits"), wash: .lagoon, value: easyShare.map { "\($0)" } ?? "–", unit: easyShare == nil ? "" : "%",
                                caption: tr("Low strain, little pain")) { EaseTrace(easy: easy) }
                }
            }
        }
    }

    private func clock(_ hour: Int) -> String { ClockTime(hour: hour, minute: 0).date.formatted(Language.dates.hour()) }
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
                    BigNumber(value: value, unit: unit, size: 36)
                    Text(summary).font(.app(.footnote)).foregroundStyle(.muted)
                }
                plot.frame(height: 170).font(.mono(11)).scaleDirection()
            }
        }
    }
}

/// Axis marks in the app's own type instead of the chart's defaults.
@AxisContentBuilder func dateMarks() -> some AxisContent {
    AxisMarks(preset: .aligned, values: .automatic(desiredCount: 4)) { _ in
        AxisGridLine().foregroundStyle(Theme.hairline)
        AxisValueLabel(format: Language.dates.month(.abbreviated).day()).font(.mono(10)).foregroundStyle(Theme.muted)
    }
}

@AxisContentBuilder func numberMarks() -> some AxisContent {
    AxisMarks(values: .automatic(desiredCount: 3)) { _ in
        AxisGridLine().foregroundStyle(Theme.hairline)
        AxisValueLabel().font(.mono(10)).foregroundStyle(Theme.muted)
    }
}

func dateDomain(_ days: Int) -> ClosedRange<Date> {
    let calendar = Calendar.app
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
        ChartCard(title: tr("Stool form"), value: tr("Type \(Format.number(shown))"), unit: selected == nil ? tr("average") : "",
                  summary: selected.map { "\($0.form.title), \($0.date.shown(date: .abbreviated, time: .shortened))" } ?? summary) {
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
            .chartXAxis { dateMarks() }
            .chartYScale(domain: 0.5...7.5)
            .chartYAxis {
                AxisMarks(values: [1, 4, 7]) { mark in
                    AxisGridLine().foregroundStyle(Theme.hairline)
                    AxisValueLabel {
                        switch mark.as(Int.self) {
                        case 1: Text(tr("Solid")).font(.mono(10)).foregroundStyle(.muted)
                        case 4: Text(tr("Typical")).font(.mono(10)).foregroundStyle(.muted)
                        default: Text(tr("Liquid")).font(.mono(10)).foregroundStyle(.muted)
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

    /// Time is sky blue and discomfort is coral, on every screen.
    private var tint: Color { title == "Toilet time" ? Color(hex: 0x0077BE) : Color(hex: 0xD0573E) }

    private var top: Double {
        ceiling ?? max((logs.map(value).max() ?? 1) * 1.15, (reference ?? 0) * 1.25)
    }

    var body: some View {
        let selected = nearest(logs, to: touched)
        let shown = selected.map(value) ?? logs.map(value).mean ?? 0
        ChartCard(title: title, value: Format.number(shown), unit: selected == nil ? tr("\(unit), average") : unit,
                  summary: selected?.date.shown(date: .abbreviated, time: .shortened) ?? summary) {
            Chart {
                ForEach(logs) { log in
                    if bars {
                        BarMark(x: .value("Date", log.date), y: .value(title, value(log)), width: .fixed(days > 30 ? 2 : (days > 7 ? 5 : 12)))
                            .foregroundStyle(LinearGradient(colors: [tint, tint.opacity(0.55)], startPoint: .top, endPoint: .bottom).opacity(selected == nil || selected?.id == log.id ? 1 : 0.35))
                            .cornerRadius(3)
                    } else {
                        AreaMark(x: .value("Date", log.date), y: .value(title, value(log)))
                            .foregroundStyle(LinearGradient(colors: [tint.opacity(0.28), tint.opacity(0)], startPoint: .top, endPoint: .bottom))
                        LineMark(x: .value("Date", log.date), y: .value(title, value(log)))
                            .foregroundStyle(tint)
                            .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    }
                }
                if !bars, let last = selected ?? logs.last {
                    PointMark(x: .value("Date", last.date), y: .value(title, value(last)))
                        .foregroundStyle(Theme.coral.opacity(0.28))
                        .symbolSize(380)
                    PointMark(x: .value("Date", last.date), y: .value(title, value(last)))
                        .foregroundStyle(Theme.coral)
                        .symbolSize(80)
                }
                if let reference {
                    RuleMark(y: .value("Limit", reference))
                        .foregroundStyle(Theme.muted)
                        .lineStyle(StrokeStyle(lineWidth: 1))
                        .annotation(position: .top, alignment: .trailing) { Text(referenceLabel).font(.app(.caption2)).foregroundStyle(.muted) }
                }
            }
            .chartXScale(domain: dateDomain(days), range: .plotDimension(startPadding: 20, endPadding: 6))
            .chartXAxis { dateMarks() }
            .chartYScale(domain: 0...max(1, top))
            .chartYAxis { numberMarks() }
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
        let hours = Dictionary(grouping: logs) { Calendar.app.component(.hour, from: $0.date) / 3 * 3 }
        let slots = stride(from: 0, to: 24, by: 3).map { Slot(hour: $0, count: hours[$0]?.count ?? 0) }
        let first = logs.map(\.date).min() ?? Date()
        let span = max(1, min(days, Day.between(first, Date()) + 1))
        ChartCard(title: tr("Rhythm"), value: Format.number(Double(logs.count) / Double(span) * 7), unit: tr("per week"),
                  summary: tr("Three a week to three a day is typical")) {
            Chart(slots) { slot in
                BarMark(x: .value("Time", label(slot.hour)), y: .value("Movements", slot.count))
                    .foregroundStyle(LinearGradient(colors: [Color(hex: 0x35A4C8), Color(hex: 0x213F95)], startPoint: .top, endPoint: .bottom))
                    .cornerRadius(5)
            }
            .chartYAxis { numberMarks() }
            .chartXAxis {
                AxisMarks { _ in AxisValueLabel().font(.mono(10)).foregroundStyle(Theme.muted) }
            }
        }
    }

    private func label(_ hour: Int) -> String {
        hour < 12 ? tr("\(hour == 0 ? 12 : hour)a") : tr("\(hour == 12 ? 12 : hour - 12)p")
    }
}

/// Bars wear the real color, so each row also carries its name and count.
private struct ColorMix: View {
    var logs: [StoolLog]

    var body: some View {
        let counts = Dictionary(grouping: logs, by: \.color).mapValues(\.count)
        let rows = StoolColor.allCases.filter { counts[$0] != nil }.sorted { (counts[$0] ?? 0) > (counts[$1] ?? 0) }
        if !rows.isEmpty { Card {
            VStack(alignment: .leading, spacing: 16) {
                PanelTitle(text: tr("Color"), note: tr("\(logs.count) stools"))
                ForEach(rows) { color in
                    let share = Double(counts[color] ?? 0) / Double(logs.count)
                    SpectrumRow(name: color.title, progress: share, value: "\(Int((share * 100).rounded()))%", colors: [color.clay, color.swatch])
                }
            }
        } }
    }
}
