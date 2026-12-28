import SwiftUI
import UIKit

/// The rendered gut, moving, with food shown where it should be by now. The food keeps moving for as long as the picture is on screen.
struct GutPicture: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    enum Figure: String {
        case adult, baby
        var map: GutMap { self == .adult ? .adult : .baby }
    }

    var figure: Figure
    var journeys: [Journey] = []
    /// The meal whose route and nutrients are shown.
    var chosen: Journey?
    var showsLabel = true
    /// Add one to play the whole way once.
    var plays = 0
    static let wholeWay = 14.0
    @State private var replay: Replay?

    var body: some View {
        GutLoop(figure: figure)
            .overlay {
                if reduceMotion {
                    TimelineView(.periodic(from: .now, by: 10)) { time in scene(at: time.date, beat: nil) }
                } else {
                    TimelineView(.animation(minimumInterval: 1 / 30, paused: chosen == nil)) { time in
                        scene(at: time.date, beat: time.date.timeIntervalSinceReferenceDate)
                    }
                }
            }
            .aspectRatio(GutMap.width / GutMap.height, contentMode: .fit)
            .scaleDirection()
            .onAppear { arrive() }
            .onChange(of: chosen?.id) { _, _ in arrive() }
            .onChange(of: plays) { _, _ in
                if let chosen, !reduceMotion { replay = Replay(start: .now, to: Double(chosen.stops.count), seconds: Self.wholeWay) }
            }
    }

    /// The food travels from the mouth to where it is now, then carries on at its real pace.
    private func arrive() {
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "sample") { return } // So screenshots show the food where it belongs.
        #endif
        guard let chosen, !reduceMotion else { replay = nil; return }
        let way = chosen.way(at: .now)
        replay = Replay(start: .now, to: way, seconds: 1 + way * 0.35)
    }

    private func scene(at now: Date, beat: Double?) -> some View {
        let way = replay?.way(at: now)
        let place = chosen.map { journey in way.map(journey.place(way:)) ?? journey.place(at: now) }
        return ZStack {
            GutLight(map: figure.map, places: way == nil ? places(at: now) : [], meal: chosen?.meal, place: place, beat: beat)
            if showsLabel, let place { label(for: place) }
        }
    }

    private func places(at date: Date) -> [Journey.Place] {
        journeys.filter { $0.id != chosen?.id }.map { $0.place(at: date) }.filter { !$0.isOut }
    }

    private func label(for place: Journey.Place) -> some View {
        let spot = figure.map.point(in: place.part, at: place.progress)
        return GeometryReader { geo in
            let scale = geo.size.width / GutMap.width
            // The label sits on the side with more room and never leaves the picture.
            let left = spot.x > GutMap.width / 2
            GutPin(text: place.part.label, tint: Theme.ink)
                .spoken()
                .position(x: (left ? 500 : 100) * scale, y: max(24, spot.y * scale - 34))
        }
        .accessibilityHidden(true)
    }
}

/// A small label over the picture.
struct GutPin: View {
    var text: String
    var tint: Color

    var body: some View {
        Text(Language.isArabic ? text : text.uppercased())
            .font(.mono(10.5, medium: true))
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .lineLimit(1)
            .fixedSize()
            .foregroundStyle(tint)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Color.white.opacity(0.95), in: Capsule())
            .overlay(Capsule().strokeBorder(tint.opacity(0.2), lineWidth: 1))
            .shadow(color: Theme.ink.opacity(0.08), radius: 6, y: 3)
    }
}

/// Plays the rendered frames, blending each into the next. With Reduce Motion on it stays still.
private struct GutLoop: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var phase
    var figure: GutPicture.Figure
    @State private var below: UIImage?
    @State private var above: UIImage?
    @State private var blend = 0.0

    /// The glass body behind the organs. It doesn't move, so it's one picture.
    private static let bodies: [GutPicture.Figure: UIImage] = [.adult: body(.adult), .baby: body(.baby)].compactMapValues { $0 }
    private static func body(_ figure: GutPicture.Figure) -> UIImage? {
        Bundle.main.url(forResource: "gut-\(figure.rawValue)-body", withExtension: "webp").flatMap { UIImage(contentsOfFile: $0.path) }
    }

    var body: some View {
        ZStack {
            if let body = Self.bodies[figure] { Image(uiImage: body).resizable().scaledToFit() }
            if let below { Image(uiImage: below).resizable().scaledToFit() }
            if let above { Image(uiImage: above).resizable().scaledToFit().opacity(blend) }
        }
        .accessibilityHidden(true)
        .task(id: "\(figure.rawValue)-\(reduceMotion)-\(phase == .active)") { await play() }
    }

    private func play() async {
        if below == nil { below = await GutFrames.shared.frame(figure, 0) }
        guard !reduceMotion, phase == .active else { return }
        var index = 1
        while !Task.isCancelled {
            guard let next = await GutFrames.shared.frame(figure, index % GutFrames.count) else { return }
            above = next
            blend = 0
            withAnimation(.linear(duration: GutFrames.pace)) { blend = 1 }
            try? await Task.sleep(for: .seconds(GutFrames.pace))
            if Task.isCancelled { return }
            below = next
            index += 1
        }
    }
}

/// Reads frames off the main thread and keeps the recent ones, as long as the device has memory to spare.
actor GutFrames {
    static let shared = GutFrames()
    static let count = 24
    static let pace = 0.17
    private let ready = NSCache<NSString, UIImage>()

    init() { ready.totalCostLimit = 130_000_000 }

    func frame(_ figure: GutPicture.Figure, _ index: Int) async -> UIImage? {
        let name = String(format: "gut-%@-%02d", figure.rawValue, index)
        if let image = ready.object(forKey: name as NSString) { return image }
        guard let url = Bundle.main.url(forResource: name, withExtension: "webp"), let file = UIImage(contentsOfFile: url.path) else { return nil }
        let image = await file.byPreparingForDisplay() ?? file
        ready.setObject(image, forKey: name as NSString, cost: Int(image.size.width * image.size.height * image.scale * image.scale * 4))
        return image
    }
}

/// Light inside the part that is busy, the food itself, and dotted roads for the nutrients leaving it.
private struct GutLight: View {
    var map: GutMap
    var places: [Journey.Place]
    var meal: Meal?
    var place: Journey.Place?
    /// Seconds, to move things by. Nil keeps everything still.
    var beat: Double?

    private static let glow = Color(hex: 0xFFE27A)
    private static let blood = Color(hex: 0x2F6BFF)
    private static let lymph = Color(hex: 0x1FA97A)

    var body: some View {
        let beat = beat ?? 0.35
        Canvas { context, size in
            let scale = size.width / GutMap.width
            func at(_ p: GutMap.Point) -> CGPoint { CGPoint(x: p.x * scale, y: p.y * scale) }

            for place in places { dot(&context, at(map.point(in: place.part, at: place.progress)), 5 * scale + 2, Theme.ink.opacity(0.55)) }
            guard let meal, let place, !place.isOut else { return }
            let line = (map.parts[place.part] ?? []).map(at)
            guard line.count > 1 else { return }
            let width = (place.part == .stomach ? 62.0 : place.part.isColon ? 40 : 26) * scale
            var road = Path()
            road.move(to: line[0])
            line.dropFirst().forEach { road.addLine(to: $0) }

            // Light from inside, soft at the edges.
            var inside = context
            inside.blendMode = .plusLighter
            inside.addFilter(.blur(radius: 9 * scale))
            inside.stroke(road, with: .color(Self.glow.opacity(0.34 + 0.10 * sin(beat * 2.2))), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))

            // The squeezing nudges it back and forth a little on its way.
            let food = at(map.point(in: place.part, at: place.progress + 0.008 * sin(beat * 1.7)))

            // What it has already passed in this part.
            var behind = Path()
            behind.move(to: line[0])
            line.prefix(Int(place.progress * Double(line.count - 1)) + 1).dropFirst().forEach { behind.addLine(to: $0) }
            behind.addLine(to: food)
            context.stroke(behind, with: .color(.white.opacity(0.6)), style: StrokeStyle(lineWidth: 3 * scale, lineCap: .round, lineJoin: .round))

            // Beads carried forward by the squeezing.
            let beads = max(3, line.count / 5)
            for i in 0..<beads {
                let t = ((Double(i) + beat * 0.22).truncatingRemainder(dividingBy: Double(beads))) / Double(beads)
                let p = at(map.point(in: place.part, at: t)), r = 2.6 * scale
                context.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)), with: .color(.white.opacity(0.9 * sin(.pi * t))))
            }

            for route in routes(meal, place.part) { self.route(&context, route, from: food, scale: scale, beat: beat) }

            var halo = context
            halo.addFilter(.blur(radius: 8 * scale))
            let h = (24 + 3 * sin(beat * 2.2)) * scale
            halo.fill(Path(ellipseIn: CGRect(x: food.x - h, y: food.y - h, width: h * 2, height: h * 2)), with: .color(Self.glow.opacity(0.8)))
            dot(&context, food, 11 * scale, Theme.ink)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func dot(_ context: inout GraphicsContext, _ p: CGPoint, _ r: CGFloat, _ color: Color) {
        let ring = r * 1.38
        context.fill(Path(ellipseIn: CGRect(x: p.x - ring, y: p.y - ring, width: ring * 2, height: ring * 2)), with: .color(.white))
        context.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)), with: .color(color))
    }

    private func routes(_ meal: Meal, _ part: GutPart) -> [Nutrient.Route] {
        var out: [Nutrient.Route] = []
        for nutrient in meal.nutrients { if case .moving(let route) = nutrient.phase(in: part), !out.contains(route) { out.append(route) } }
        return out
    }

    /// Dots travelling along a curve: to the liver, or up and out of the picture into the blood.
    private func route(_ context: inout GraphicsContext, _ route: Nutrient.Route, from food: CGPoint, scale: CGFloat, beat: Double) {
        let end: CGPoint, bend: CGFloat, color: Color
        switch route {
        case .liver: end = CGPoint(x: map.liver.x * scale, y: map.liver.y * scale); bend = -50; color = Self.blood
        case .lymph: end = CGPoint(x: 452 * scale, y: 26 * scale); bend = 70; color = Self.lymph
        case .blood: end = CGPoint(x: 268 * scale, y: 26 * scale); bend = -20; color = Self.blood
        }
        let middle = CGPoint(x: (food.x + end.x) / 2 + bend * scale, y: (food.y + end.y) / 2)
        let count = 16
        for i in 0..<count {
            let t = ((Double(i) + beat * 1.6).truncatingRemainder(dividingBy: Double(count))) / Double(count)
            let a = (1 - t) * (1 - t), b = 2 * t * (1 - t), c = t * t
            let p = CGPoint(x: a * food.x + b * middle.x + c * end.x, y: a * food.y + b * middle.y + c * end.y)
            let r = 3.4 * scale, fade = min(1, min(t, 1 - t) * 7)
            context.fill(Path(ellipseIn: CGRect(x: p.x - r * 1.5, y: p.y - r * 1.5, width: r * 3, height: r * 3)), with: .color(.white.opacity(0.85 * fade)))
            context.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)), with: .color(color.opacity(fade)))
        }
        if route == .liver { dot(&context, end, 6 * scale, color) }
    }
}
