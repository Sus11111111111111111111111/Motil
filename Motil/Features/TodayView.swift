import SwiftUI

struct TodayView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.layout) private var layout
    @Environment(\.windowWidth) private var windowWidth
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var addingFood = false
    @State private var days = 30
    var openCare: () -> Void

    var body: some View {
        Page(fills: true) {
            switch layout {
            case .phone: phone
            case .tall: tall
            case .wide: wide
            }
        }
        .sheet(isPresented: $addingFood) { AddFoodView().panelSheet() }
    }

    @ViewBuilder private var phone: some View {
        PageHeader(title: greeting, detail: status)
        alerts
        hero
        if typeSize.isAccessibilitySize || windowWidth < 360 {
            orbs.frame(maxWidth: .infinity)
            visitTile
        } else {
            HStack(spacing: 12) { orbs; visitTile }
        }
        TilePair { intakeTiles }
        streakRow
        PlanCard(open: openCare)
        recovery
        week
        makeup
        TipCard(tip: Tips.today(store.data))
    }

    /// The design's own arrangement: instruments on the left, the picture in the middle, the panel and the strip on the right.
    @ViewBuilder private var wide: some View {
        alerts
        Columns(shares: [0.27, 0.39, 0.34], spacing: 20) {
            VStack(alignment: .leading, spacing: 16) {
                PageHeader(title: greeting, detail: status)
                week
                orbs.frame(maxWidth: .infinity)
                makeup
            }
            VStack(spacing: 4) {
                hero
                HStack(alignment: .top, spacing: 12) { visitTile; intakeTiles }.fixedSize(horizontal: false, vertical: true)
                streakRow.padding(.top, 10)
            }
            VStack(alignment: .leading, spacing: 16) {
                VisitsPanel(days: $days)
                recovery
            }
        }
        TwoColumns(split: 0.6) {
            PlanCard(open: openCare)
        } trailing: {
            TipCard(tip: Tips.today(store.data))
        }
    }

    @ViewBuilder private var tall: some View {
        PageHeader(title: greeting, detail: status)
        alerts
        TwoColumns(split: 0.56) {
            hero
        } trailing: {
            week
            orbs.frame(maxWidth: .infinity).padding(.vertical, 6)
            streakRow
        }
        HStack(alignment: .top, spacing: 14) { visitTile; intakeTiles }.fixedSize(horizontal: false, vertical: true)
        TwoColumns {
            VisitsPanel(days: $days)
            makeup
        } trailing: {
            recovery
            PlanCard(open: openCare)
            TipCard(tip: Tips.today(store.data))
        }
    }

    private var alerts: some View {
        ForEach(store.alerts) { alert in
            AlertCard(alert: alert) { store.dismiss(alert) }
        }
    }

    private var hero: some View {
        VStack(spacing: 0) {
            NavigationLink { JourneyView() } label: { GutHero() }.buttonStyle(.plain)
            NavigationLink { ForecastView(forecast: store.forecast()) } label: { ForecastReadout(forecast: store.forecast()) }.buttonStyle(.plain)
        }
    }

    private var greeting: String {
        let hour = Calendar.app.component(.hour, from: Date())
        let base = hour < 5 ? tr("Good night") : (hour < 12 ? tr("Good morning") : (hour < 18 ? tr("Good afternoon") : tr("Good evening")))
        let name = store.data.profile.name.trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? base : "\(base)\(Language.isArabic ? "،" : ",") \(name)"
    }

    private var status: String {
        let day = Date().formatted(Language.dates.weekday(.abbreviated).day().month(.abbreviated))
        guard let last = store.data.movements.last else { return tr("\(day) · Nothing logged yet") }
        return tr("\(day) · Last movement \(Format.ago(last.date)), type \(last.form.rawValue)")
    }

    /// The design's four circles. The dark one is the main action of the whole app.
    private var orbs: some View {
        ZStack(alignment: .topLeading) {
            Button { store.startSession() } label: { Orb(title: tr("Start"), detail: tr("timer"), symbol: "play", dark: true, size: 84) }
                .offset(x: 51, y: 0)
            Button { store.newManualLog() } label: { Orb(title: tr("Log"), detail: tr("by hand"), symbol: "pencil-line") }
                .offset(x: 0, y: 63)
            Button { store.addWater(250) } label: { Orb(title: tr("Water"), detail: tr("+250 ml"), symbol: "droplet") }
                .offset(x: 108, y: 63)
            Button { addingFood = true } label: { Orb(title: tr("Food"), detail: tr("add"), symbol: "utensils") }
                .offset(x: 54, y: 118)
        }
        .buttonStyle(.plain)
        .frame(width: 186, height: 196, alignment: .topLeading)
        .sensoryFeedback(.success, trigger: store.data.water.count)
    }

    private var visitTile: some View {
        let minutes = Insights.inRange(store.data, days: 7).compactMap(\.minutes)
        let limit = Double(store.data.profile.limitMinutes)
        return NavigationLink { HistoryView() } label: {
            ReadingTile(title: tr("Toilet time"), wash: .rose, value: minutes.mean.map { Format.number($0) } ?? "–", unit: minutes.isEmpty ? "" : tr("min"),
                        caption: minutes.isEmpty ? tr("No timed visits yet") : ((minutes.max() ?? 0) > limit ? tr("Average. Longest \(Int((minutes.max() ?? 0).rounded())) min") : tr("Average, all under \(Int(limit)) min")),
                        opens: true) { SpikeTrace(values: Array(minutes.suffix(5))) }
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder private var intakeTiles: some View {
        let profile = store.data.profile
        let fiber = store.fiberToday, water = store.waterToday
        ReadingTile(title: tr("Fiber today"), wash: .periwinkle, value: Format.number(fiber), unit: tr("g"),
                    caption: fiber >= profile.fiberGoal ? tr("Goal reached") : tr("of \(Int(profile.fiberGoal)) g goal")) { Coils(progress: fiber / profile.fiberGoal) }
        ReadingTile(title: tr("Water today"), wash: .aqua, value: Format.number(water / 1000), unit: tr("L"),
                    caption: water >= profile.waterGoal ? tr("Goal reached") : tr("of \(Format.number(profile.waterGoal / 1000)) L goal")) { Contours(progress: water / profile.waterGoal) }
    }

    private var streakRow: some View {
        let streak = store.streak
        return HStack {
            StatusPill(text: streak.current == 1 ? tr("1-day streak") : tr("\(streak.current)-day streak"), dot: streak.loggedToday ? Color(hex: 0x22B07D) : Theme.coral)
                .accessibilityLabel(tr("\(streak.current)-day streak. \(streak.loggedToday ? tr("Today counts.") : tr("Today doesn't count yet."))"))
            Spacer(minLength: 8)
            if !store.data.hasLogged(on: Date()) {
                Button(tr("Nothing today")) { store.checkIn() }.buttonStyle(QuietButtonStyle())
            }
        }
    }

    @ViewBuilder private var recovery: some View {
        if let condition = store.data.activeConditions.first {
            NavigationLink { ConditionView(conditionID: condition.id) } label: {
                RecoveryStrip(condition: condition, link: tr("Details"))
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder private var week: some View {
        if let score = GutScore.compute(store.data) {
            DialCard(caption: tr("Your week"), note: tr("7 days"), progress: Double(score.total) / 100, value: "\(score.total)", unit: "/100",
                     low: "0", high: "100", footer: score.label)
        } else {
            Card {
                VStack(alignment: .leading, spacing: 6) {
                    PanelTitle(text: tr("Your week"))
                    Text(tr("Log \(GutScore.minimumLogs) movements in a week to see your form, time, ease and rhythm in one score."))
                        .font(.app(.subheadline)).foregroundStyle(.muted)
                }
            }
        }
    }

    @ViewBuilder private var makeup: some View {
        if let score = GutScore.compute(store.data) {
            Card {
                VStack(alignment: .leading, spacing: 16) {
                    PanelTitle(text: tr("What makes it up"))
                    let weakest = score.parts.min { $0.value < $1.value }
                    ForEach(Array(score.parts.enumerated()), id: \.element.id) { index, part in
                        SpectrumRow(name: part.name, progress: part.value, value: "\(Int((part.value * 100).rounded()))%",
                                    colors: Spectrum.all[index % Spectrum.all.count], flagged: part.id == weakest?.id && part.value < 0.7)
                    }
                }
            }
        }
    }
}

/// The centerpiece: the digestive system at work, with the last meal where it should be by now.
struct GutHero: View {
    @Environment(AppStore.self) private var store
    @Environment(\.layout) private var layout

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { time in
            let journeys = Digestion.journeys(store.data, baby: false, now: time.date)
            let last = journeys.first
            VStack(spacing: 0) {
                GutPicture(figure: .adult, journeys: journeys, chosen: last)
                    .mask { LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.07), .init(color: .black, location: 0.84), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom) }
                HStack(spacing: 8) {
                    if let last {
                        let place = last.place(at: time.date)
                        StatusPill(text: "\(last.meal.names.first ?? "") · \(place.isWaiting ? tr("Ready to come out") : place.part.label)", dot: Color(hex: 0xF2B53A))
                    } else {
                        StatusPill(text: tr("Log food to see where it is"), dot: Theme.track)
                    }
                    ArrowDot()
                }
                .padding(.top, -26)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(last.map { "\(tr("Where your food is")). \($0.meal.title): \($0.place(at: time.date).part.title)" } ?? tr("Log food to see where it is"))
            .accessibilityAddTraits(.isButton)
        }
        .padding(.horizontal, layout == .phone ? -16 : 0)
        .padding(.top, layout == .wide ? -30 : -14)
    }
}

/// The next stool, read out under the picture.
struct ForecastReadout: View {
    var forecast: StoolForecast

    var body: some View {
        VStack(spacing: 8) {
            MonoLabel(text: tr("Your next stool"), color: Theme.ink.opacity(0.7))
            BigNumber(value: tr("Type \(forecast.form.rawValue)"), size: 60)
            StatusPill(text: tr("\(forecast.headline) · \(forecast.confidence.title.lowercased()) confidence"))
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 14)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(tr("Your next stool: around type \(forecast.form.rawValue). \(forecast.headline). \(forecast.confidence.title) confidence."))
        .accessibilityAddTraits(.isButton)
    }
}

/// Encouragement plus the next steps of today's plan, ready to tick.
struct PlanCard: View {
    @Environment(AppStore.self) private var store
    var open: () -> Void

    var body: some View {
        let steps = store.plan.steps
        let left = steps.filter { !store.isTicked($0) }
        let cheer = Cheer.today(store.data)
        Card {
            VStack(alignment: .leading, spacing: 16) {
                PanelTitle(text: tr("Your plan today"), note: tr("\(steps.count - left.count) of \(steps.count)"))
                VStack(alignment: .leading, spacing: 4) {
                    Text(cheer.title).font(.app(.title3))
                    Text(cheer.body).font(.app(.subheadline)).foregroundStyle(.muted)
                }
                WeekDots(days: Cheer.activeDays(store.data))
                ForEach(left.prefix(2)) { step in
                    Button { store.toggleTask(step) } label: { TaskRow(task: step, done: false) }.buttonStyle(.plain)
                }
                Button(left.isEmpty ? tr("All done. See the plan") : tr("See the whole plan"), action: open).buttonStyle(QuietButtonStyle())
            }
        }
        .sensoryFeedback(.success, trigger: left.count)
    }
}

/// The last seven days, filled where at least one step was done.
struct WeekDots: View {
    var days: [Bool]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(days.enumerated()), id: \.offset) { index, done in
                let date = Day.adding(index - (days.count - 1), to: Date())
                VStack(spacing: 6) {
                    ZStack {
                        Circle().fill(done ? AnyShapeStyle(LinearGradient(colors: Spectrum.deep, startPoint: .topLeading, endPoint: .bottomTrailing)) : AnyShapeStyle(Theme.track))
                        if done { Icon("check", size: 14).foregroundStyle(.white) }
                    }
                    .frame(width: 28, height: 28)
                    Text(date.formatted(Language.dates.weekday(.narrow))).font(.mono(11)).foregroundStyle(.muted)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(tr("Plan steps done on \(days.filter { $0 }.count) of the last 7 days"))
    }
}

struct TipCard: View {
    var tip: Tip
    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                MonoLabel(text: tr("Tip"))
                Text(tip.title).font(.app(.headline))
                Text(tip.body).font(.app(.subheadline)).foregroundStyle(.muted)
                if let source = tip.source.flatMap({ Sources.byID[$0] }), let url = URL(string: source.url) {
                    Link(source.publisher, destination: url).font(.app(.footnote, .medium)).foregroundStyle(Theme.blue).frame(minHeight: 32)
                }
            }
        }
    }
}

/// The dark strip for a condition: pain and effort over the last visits, with the hardest one under the lens.
struct RecoveryStrip: View {
    @Environment(AppStore.self) private var store
    var condition: UserCondition
    var link = ""

    var body: some View {
        let status = RecoveryEngine.status(condition, data: store.data)
        let logs = Array(store.data.stools.filter { $0.date <= Date() }.sorted { $0.date < $1.date }.suffix(14))
        let hardest = logs.indices.max { load(logs[$0]) < load(logs[$1]) }
        StripCard(title: condition.displayName, tag: tr("Day \(Day.between(condition.startDate, Date()) + 1)"), footer: footer(status), link: link) {
            TraceStrip(topName: tr("Pain"), bottomName: tr("Effort"), top: logs.map { Double($0.pain) / 10 }, bottom: logs.map { Double($0.effort) / 10 },
                       focus: hardest.flatMap { load(logs[$0]) > 0 ? $0 : nil })
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(tr("\(condition.displayName), day \(Day.between(condition.startDate, Date()) + 1). \(footer(status)). Last 7 days: \(status.trend.title)."))
    }

    private func load(_ log: StoolLog) -> Int { log.pain + log.effort }

    private func footer(_ status: RecoveryStatus) -> String {
        if let stage = RecoveryEngine.stageTitle(condition, status: status) { return "\(status.headline) · \(stage)" }
        return status.headline
    }
}

extension RecoveryStatus {
    var headline: String {
        switch kind {
        case .window(_, _, _, let left):
            if left.upperBound == 0 { return tr("Expected to settle about now") }
            if left.lowerBound == left.upperBound { return left.lowerBound == 1 ? tr("1 day to go") : tr("\(left.lowerBound) days to go") }
            if left.lowerBound == 0 { return left.upperBound == 1 ? tr("Up to 1 more day") : tr("Up to \(left.upperBound) more days") }
            return tr("\(left.lowerBound) to \(left.upperBound) days to go")
        case .overdue: return tr("Taking longer than usual")
        case .calm(let days, _): return days == 1 ? tr("1 calm day") : tr("\(days) calm days")
        case .none: return tr("Tracking with you")
        }
    }
}
