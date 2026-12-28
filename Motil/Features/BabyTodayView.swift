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
                HStack(spacing: 12) { orbs; stoolTile }
                wetDial(today)
                TilePair { feedTiles(today) }
                streak
                BabyPlanCard(baby: baby, open: openCare)
                StageCard(baby: baby)
            } else {
                TwoColumns {
                    wetDial(today)
                    orbs.frame(maxWidth: .infinity).padding(.vertical, 6)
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
