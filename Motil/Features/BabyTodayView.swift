import SwiftUI

/// The first page in baby mode.
struct BabyTodayView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.layout) private var layout
    @State private var diaper: DiaperLog?
    @State private var feed: FeedLog?
    var baby: Baby
    var openCare: () -> Void

    var body: some View {
        let today = BabyDay.on(Date(), store.data)
        Page(fills: true) {
            PageHeader(title: baby.name.trimmingCharacters(in: .whitespaces).isEmpty ? tr("Your baby") : baby.name, detail: detail)
            if baby.hasOutgrown() { outgrown }
            ForEach(BabyAlerts.alerts(store.data)) { alert in AlertCard(alert: alert) { store.dismiss(alert) } }
            if layout == .phone {
                hero
                HStack(spacing: 12) { orbs; stoolTile }
                BottleCard()
                wetDial(today)
                TilePair { feedTiles(today) }
                streak
                BabyPlanCard(baby: baby, open: openCare)
                StageCard(baby: baby)
            } else {
                TwoColumns {
                    hero
                    orbs.frame(maxWidth: .infinity).padding(.vertical, 6)
                    BottleCard()
                    wetDial(today)
                    TilePair { feedTiles(today) }
                    stoolTile
                    streak
                } trailing: {
                    BabyPlanCard(baby: baby, open: openCare)
                    StageCard(baby: baby)
                }
            }
        }
        .sheet(item: $diaper) { DiaperView(log: $0, baby: baby).panelSheet() }
        .sheet(item: $feed) { FeedView(feed: $0).panelSheet() }
    }

    private var hero: some View {
        NavigationLink { JourneyView(baby: true) } label: { BabyGutHero(baby: baby) }.buttonStyle(.plain)
    }

    private var detail: String {
        guard let last = store.data.diaperLogs.max(by: { $0.date < $1.date }) else { return tr("\(baby.age()) · Nothing logged yet") }
        return tr("\(baby.age()) · Last diaper \(Format.ago(last.date))")
    }

    private var orbs: some View {
        ZStack(alignment: .topLeading) {
            Button { diaper = DiaperLog(date: Date(), stool: .loose) } label: { Orb(title: tr("Diaper"), detail: tr("with stool"), symbol: "baby", dark: true, size: 84) }
                .offset(x: 51, y: 0)
            Button { store.save(DiaperLog(date: Date())) } label: { Orb(title: tr("Wet"), detail: tr("one tap"), symbol: "droplet") }
                .offset(x: 0, y: 63)
            Button { feed = FeedLog(date: Date(), kind: baby.milk == .formula ? .bottle : .breast) } label: { Orb(title: tr("Feed"), detail: tr("add"), symbol: "milk") }
                .offset(x: 108, y: 63)
            Button { diaper = DiaperLog(date: Date()) } label: { Orb(title: tr("Worry"), detail: tr("a sign"), symbol: "thermometer") }
                .offset(x: 54, y: 118)
        }
        .buttonStyle(.plain)
        .frame(width: 186, height: 196, alignment: .topLeading)
        .sensoryFeedback(.success, trigger: store.data.diaperLogs.count)
    }

    private func wetDial(_ today: BabyDay) -> some View {
        let expected = BabyDay.expectedWet(days: baby.days())
        return DialCard(caption: tr("Wet diapers today"), note: tr("\(today.dirty) with stool"), progress: Double(today.wet) / Double(expected), value: "\(today.wet)", unit: "/\(expected)",
                        low: "0", high: "\(expected)", footer: baby.stage().wet)
    }

    private var stoolTile: some View {
        let last = store.data.diaperLogs.filter(\.isDirty).max { $0.date < $1.date }
        return NavigationLink { BabyHistoryView(baby: baby) } label: {
            ReadingTile(title: tr("Last stool"), wash: .rose, value: last.map { "\(max(0, Day.between($0.date, Date())))" } ?? "–", unit: last == nil ? "" : tr("days ago"),
                        caption: last.map { "\($0.stool?.title ?? ""), \($0.color.title.lowercased())" } ?? tr("Nothing logged yet"), opens: true) { Coils(progress: 0.7) }
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder private func feedTiles(_ today: BabyDay) -> some View {
        let last = store.data.feedLogs.max { $0.date < $1.date }
        ReadingTile(title: tr("Feeds today"), wash: .periwinkle, value: "\(today.feeds)", caption: last.map { tr("Last \(Format.ago($0.date))") } ?? tr("Nothing logged yet")) { Coils(progress: Double(today.feeds) / 8) }
        ReadingTile(title: tr("From bottles"), wash: .aqua, value: "\(Int(today.milliliters))", unit: tr("ml"), caption: tr("today")) { Contours(progress: today.milliliters / 700) }
    }

    private var streak: some View {
        let streak = store.streak
        return HStack {
            StatusPill(text: streak.current == 1 ? tr("1-day streak") : tr("\(streak.current)-day streak"), dot: Color(hex: 0x22B07D))
            Spacer(minLength: 0)
        }
    }

    private var outgrown: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                PanelTitle(text: tr("Three years old already"))
                Text(tr("Baby mode is made for ages 2 and under. From now on the regular side of Motil fits better, with goals for your child's age. Your baby logs stay here."))
                    .font(.app(.subheadline)).foregroundStyle(.muted)
                Button(tr("Open the regular side")) { store.show(baby: false) }.buttonStyle(QuietButtonStyle())
            }
        }
    }
}

/// The baby's own gut, with the last feed where it should be by now.
struct BabyGutHero: View {
    @Environment(AppStore.self) private var store
    var baby: Baby

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { time in
            let journeys = Digestion.journeys(store.data, baby: true, now: time.date)
            VStack(spacing: 10) {
                GutPicture(figure: .baby, journeys: journeys, chosen: journeys.first)
                    .frame(maxWidth: 460)
                    .mask { LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.08), .init(color: .black, location: 0.86), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom) }
                if let last = journeys.first {
                    let place = last.place(at: time.date)
                    VStack(spacing: 6) {
                        MonoLabel(text: tr("The last feed is in the"), color: Theme.ink.opacity(0.7))
                        Text(place.part.title).font(.app(.title)).multilineTextAlignment(.center)
                        StatusPill(text: tr("\(last.meal.title), \(Format.moment(last.meal.date))"))
                    }
                } else {
                    Text(tr("Log a feed to follow it through the body")).font(.app(.subheadline)).foregroundStyle(.muted)
                }
                HStack(spacing: 6) {
                    Text(tr("Where the milk is")).font(.app(.subheadline, .medium))
                    ArrowDot()
                }
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
        }
    }
}

/// Times a bottle from the first sip until it's empty.
struct BottleCard: View {
    @Environment(AppStore.self) private var store
    @State private var editing: FeedLog?

    var body: some View {
        Group {
            if let bottle = store.data.runningBottle { running(bottle) } else { ready }
        }
        .sheet(item: $editing) { FeedView(feed: $0).panelSheet() }
        .sensoryFeedback(.success, trigger: store.data.runningBottle == nil)
    }

    private func running(_ bottle: FeedLog) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 16) {
                PanelTitle(text: tr("Bottle"), note: tr("started \(Format.moment(bottle.date))"))
                TimelineView(.periodic(from: bottle.date, by: 1)) { time in
                    let seconds = time.date.timeIntervalSince(bottle.date)
                    VStack(alignment: .leading, spacing: 8) {
                        BigNumber(value: Format.clock(seconds), size: 54)
                        if seconds > 3600 {
                            Text(tr("Still feeding? If the bottle was empty earlier, tap “Change times”. Throw away formula left an hour after the feed began.")).font(.app(.footnote)).foregroundStyle(.muted)
                        } else if seconds > 1800 {
                            Text(tr("Most bottles take 15 to 30 minutes. If feeds often take longer, or your baby tires, tell the doctor.")).font(.app(.footnote)).foregroundStyle(.muted)
                        }
                    }
                }
                StepRow(tr("Amount"), text: tr("\(Int(bottle.milliliters ?? 0)) ml"), value: Binding(get: { bottle.milliliters ?? 0 }, set: { var b = bottle; b.milliliters = $0; store.save(b) }), in: 0...400, step: 10)
                Button(tr("The bottle is empty")) { store.finishBottle() }.buttonStyle(PrimaryButtonStyle())
                FlowLayout {
                    Button(tr("Stopped early")) {
                        store.finishBottle()
                        editing = store.data.feedLogs.first { $0.id == bottle.id }
                    }
                    .buttonStyle(QuietButtonStyle())
                    Button(tr("Change times")) { editing = bottle }.buttonStyle(QuietButtonStyle())
                }
            }
        }
    }

    private var ready: some View {
        let last = store.data.feedLogs.filter { $0.bottleTime != nil }.max { $0.date < $1.date }
        return Card {
            VStack(alignment: .leading, spacing: 14) {
                PanelTitle(text: tr("Bottle"), note: store.data.usualBottleMinutes.map { tr("usually \(Int($0.rounded())) min") } ?? "")
                if let last, let ended = last.ended, let time = last.bottleTime {
                    HStack(alignment: .top, spacing: 12) {
                        fact(tr("Started"), Format.moment(last.date))
                        fact(tr("Empty"), Format.moment(ended))
                        fact(tr("Took"), tr("\(Int((time / 60).rounded())) min"))
                    }
                } else {
                    Text(tr("Tap when your baby starts drinking, and again when the bottle is empty.")).font(.app(.subheadline)).foregroundStyle(.muted)
                }
                Button(tr("Start a bottle")) { store.startBottle() }.buttonStyle(QuietButtonStyle())
            }
        }
    }

    private func fact(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.app(.footnote)).foregroundStyle(.muted)
            Text(value).font(.app(.headline))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

struct BabyPlanCard: View {
    @Environment(AppStore.self) private var store
    var baby: Baby
    var open: (() -> Void)?

    var body: some View {
        let steps = BabyTasks.plan(baby, store.data.babyCare.filter(\.isActive))
        let done = steps.filter { store.isTicked($0) }.count
        Card {
            VStack(alignment: .leading, spacing: 16) {
                PanelTitle(text: tr("Today's care"), note: tr("\(done) of \(steps.count)"))
                ForEach(steps) { step in
                    Button { store.toggleTask(step) } label: { TaskRow(task: step, done: store.isTicked(step)) }.buttonStyle(.plain)
                }
                if let open { Button(tr("Open Care"), action: open).buttonStyle(QuietButtonStyle()) }
            }
        }
        .sensoryFeedback(.success, trigger: done)
    }
}

/// What is normal right now, and a way to look ahead.
struct StageCard: View {
    @State private var stage: BabyStage
    private var own: BabyStage

    init(baby: Baby) {
        own = baby.stage()
        _stage = State(initialValue: baby.stage())
    }

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 16) {
                PanelTitle(text: tr("What's normal"), note: stage == own ? tr("now") : "")
                PillPicker(options: BabyStage.allCases.map { ($0, $0.title) }, selection: $stage)
                part(tr("Stool"), stage.stool)
                part(tr("Wet diapers"), [stage.wet])
                part(tr("Feeding"), stage.feeding)
                part(tr("Care"), stage.care)
                Hairline()
                SourceLinks(ids: BabyStage.sources)
            }
        }
    }

    private func part(_ title: String, _ items: [String]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            MonoLabel(text: title)
            BulletList(items: items, symbol: "check", tint: Theme.good)
        }
    }
}
