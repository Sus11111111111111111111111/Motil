import SwiftUI

/// Counts every second since the meal, and down to the next part.
struct LiveLine: View {
    var journey: Journey

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { time in
            let since = Format.clock(time.date.timeIntervalSince(journey.meal.date))
            Group {
                if let next = journey.next(after: time.date) {
                    Text(tr("\(since) on its way, next part in about \(Format.clock(next.date.timeIntervalSince(time.date)))"))
                } else {
                    Text(tr("\(since) on its way"))
                }
            }
            .font(.app(.footnote))
            .monospacedDigit()
            .foregroundStyle(.muted)
        }
    }
}

/// Opens the journey, and says where the last meal or feed is.
struct JourneyLink: View {
    @Environment(AppStore.self) private var store
    var baby = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { time in
            let last = Digestion.journeys(store.data, baby: baby, now: time.date).first
            Card {
                HStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(baby ? tr("Where the milk is") : tr("Where your food is")).font(.app(.headline))
                        if let last {
                            let place = last.place(at: time.date)
                            Text(last.meal.title).font(.app(.subheadline)).foregroundStyle(.muted)
                            StatusPill(text: place.isWaiting ? tr("Ready to come out") : place.part.title, dot: Color(hex: 0xF2B53A)).padding(.top, 4)
                            LiveLine(journey: last).padding(.top, 2)
                        } else {
                            Text(baby ? tr("Log a feed to follow it through the body") : tr("Log food to see where it is")).font(.app(.subheadline)).foregroundStyle(.muted)
                        }
                    }
                    Spacer(minLength: 0)
                    ArrowDot()
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
        }
    }
}

/// Where each meal is in the body, what is happening to it, and where its nutrients are going.
struct JourneyView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var baby = false
    @State private var picked: UUID?
    @State private var plays = 0

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { time in
            let journeys = Digestion.journeys(store.data, baby: baby, now: time.date)
            let chosen = journeys.first { $0.id == picked } ?? journeys.first
            Page(fills: true) {
                TwoColumns {
                    GutPicture(figure: baby ? .baby : .adult, journeys: journeys, chosen: chosen, plays: plays)
                        .frame(maxWidth: 520)
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(chosen.map { "\($0.meal.title). \($0.place(at: time.date).part.title)" } ?? tr("Nothing logged yet"))
                    if chosen != nil {
                        if !reduceMotion { Button(tr("Play the whole way")) { plays += 1 }.buttonStyle(QuietButtonStyle()).frame(maxWidth: .infinity) }
                        legend
                    }
                } trailing: {
                    if let chosen {
                        meals(journeys, chosen)
                        nowCard(chosen, time.date)
                        nutrients(chosen, time.date)
                        timeline(chosen, time.date)
                    } else {
                        Card {
                            VStack(alignment: .leading, spacing: 8) {
                                PanelTitle(text: baby ? tr("No feed on its way right now") : tr("No food on its way right now"))
                                Text(baby ? tr("Log a feed, and you'll see where it is and what the body is doing with it.") : tr("Log what you eat, and you'll see where it is and what your body is doing with it."))
                                    .font(.app(.subheadline)).foregroundStyle(.muted)
                            }
                        }
                    }
                    RowGroup(tr("How this works")) {
                        Text(baby ? tr("An estimate from the time of the feed, your baby's age and the milk. The numbers come from small studies, and babies differ a lot. The app can't see inside the body.")
                             : tr("An estimate from the time you ate, typical passage times, typical lengths and your own logs. Real food moves in fits and starts, and people differ a lot. The app can't see inside your body."))
                            .font(.app(.subheadline))
                        SourceLinks(ids: baby ? Digestion.babySources : Digestion.sources)
                    }
                }
            }
        }
        .screen(baby ? tr("Where the milk is") : tr("Where your food is"))
    }

    private var legend: some View {
        FlowLayout {
            StatusPill(text: tr("Food now"), dot: Theme.ink)
            StatusPill(text: tr("Through the blood"), dot: Color(hex: 0x2F6BFF))
            StatusPill(text: tr("Fat, through the lymph"), dot: Color(hex: 0x1FA97A))
        }
    }

    @ViewBuilder private func meals(_ journeys: [Journey], _ chosen: Journey) -> some View {
        if journeys.count > 1 {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(journeys.prefix(12)) { journey in
                        Button { picked = journey.id } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(journey.meal.names.first ?? "").font(.app(.subheadline, .medium)).lineLimit(1)
                                Text(Format.moment(journey.meal.date)).font(.app(.caption)).opacity(0.7).lineLimit(1)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .foregroundStyle(journey.id == chosen.id ? Color.white : Theme.ink)
                            .background(journey.id == chosen.id ? Theme.ink : Color.white, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(journey.id == chosen.id ? .isSelected : [])
                    }
                }
            }
        }
    }

    private func nowCard(_ journey: Journey, _ now: Date) -> some View {
        let place = journey.place(at: now)
        return Card {
            VStack(alignment: .leading, spacing: 14) {
                PanelTitle(text: journey.meal.title, note: Format.moment(journey.meal.date))
                Text(place.isWaiting ? tr("Ready to come out") : place.part.title).font(.app(.title2))
                Text(Digestion.happening(place, to: journey.meal.kind)).font(.app(.subheadline)).foregroundStyle(.muted)
                live(journey)
            }
        }
    }

    /// Changes every second, at the pace the food really moves.
    private func live(_ journey: Journey) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { time in
            let now = time.date, speed = journey.speed(at: now)
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(Format.clock(now.timeIntervalSince(journey.meal.date))).font(.app(.largeTitle, .regular)).monospacedDigit()
                    Text(tr("on its way")).font(.app(.subheadline)).foregroundStyle(.muted)
                }
                Bar(progress: min(1, journey.hours(at: now) / max(journey.total, 0.1)))
                if !baby {
                    // To a tenth of a millimeter, so the movement shows. The note below says it's an estimate.
                    ValueRow(tr("Distance so far"), tr("about \(Self.fine(journey.distance(at: now), digits: 2)) of \(Int(GutPart.wholeLength)) cm"))
                    Hairline()
                    ValueRow(tr("Speed right now"), speed > 0 ? tr("about \(Self.fine(speed, digits: speed < 1 ? 2 : 1)) cm a minute")
                             : journey.place(at: now).isWaiting ? tr("Waiting") : tr("Being mixed in place"))
                }
                if let next = journey.next(after: now) {
                    if !baby { Hairline() }
                    ValueRow(tr("Next: \(next.part.title)"), tr("in about \(Format.clock(next.date.timeIntervalSince(now)))"))
                }
            }
            .monospacedDigit()
        }
    }

    private static func fine(_ value: Double, digits: Int) -> String {
        value.formatted(.number.precision(.fractionLength(digits)).locale(Language.locale))
    }

    private func nutrients(_ journey: Journey, _ now: Date) -> some View {
        let part = journey.place(at: now).part
        return RowGroup(tr("Where the nutrients are going")) {
            ForEach(journey.meal.nutrients) { nutrient in
                if nutrient != journey.meal.nutrients.first { Hairline() }
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Circle().fill(color(nutrient.phase(in: part))).frame(width: 8, height: 8).offset(y: -1)
                        Text(nutrient.title).font(.app(.subheadline, .medium))
                        Spacer(minLength: 8)
                        Text(nutrient.heading(in: part)).font(.app(.footnote, .medium)).foregroundStyle(.muted).multilineTextAlignment(.trailing)
                    }
                    Text(nutrient.detail(in: part)).font(.app(.footnote)).foregroundStyle(.muted).padding(.leading, 18)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func color(_ phase: Nutrient.Phase) -> Color {
        switch phase {
        case .later: return Theme.track
        case .preparing: return Color(hex: 0xF2B53A)
        case .moving(.lymph): return Color(hex: 0x1FA97A)
        case .moving: return Color(hex: 0x2F6BFF)
        case .absorbed: return Theme.ink.opacity(0.35)
        case .staying: return Color(hex: 0xC27A88)
        }
    }

    private func timeline(_ journey: Journey, _ now: Date) -> some View {
        let place = journey.place(at: now)
        return RowGroup(tr("The whole way"), note: tr("Times are typical, not exact.")) {
            ForEach(journey.stops.filter { $0.part != .gullet }) { stop in
                let isNow = stop.part == place.part && !place.isWaiting, isPast = stop.part.order < place.part.order || place.isWaiting
                HStack(spacing: 12) {
                    ZStack {
                        Circle().fill(isNow ? Theme.ink : (isPast ? Theme.ink.opacity(0.12) : Theme.track)).frame(width: 24, height: 24)
                        if isPast { Icon("check", size: 12) } else if isNow { Circle().fill(Color(hex: 0xFFE27A)).frame(width: 8, height: 8) }
                    }
                    Text(stop.part.title).font(.app(.subheadline, isNow ? .medium : .regular)).foregroundStyle(isPast ? AnyShapeStyle(.muted) : AnyShapeStyle(Theme.ink))
                    Spacer(minLength: 8)
                    Text(isNow ? tr("now") : Format.moment(journey.date(of: stop))).font(.mono(11.5)).foregroundStyle(.muted)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}
