import SwiftUI

// The measuring instruments of the design. Each one draws the person's own numbers.

/// A half dial with a dotted outer ring. The dark arc runs from zero to the reading.
struct Dial: View {
    var progress: Double
    var value: String
    var unit: String
    var low: String
    var high: String

    var body: some View {
        ZStack(alignment: .bottom) {
            Canvas { context, size in
                let s = size.width / 232
                let center = CGPoint(x: 116 * s, y: 100 * s)
                func at(_ fraction: Double, _ radius: CGFloat) -> CGPoint {
                    let angle: Double = Double.pi * (1 + fraction)
                    let reach: CGFloat = radius * s
                    return CGPoint(x: center.x + CGFloat(cos(angle)) * reach, y: center.y + CGFloat(sin(angle)) * reach)
                }
                func arc(_ from: Double, _ to: Double, _ radius: CGFloat) -> Path {
                    var path = Path()
                    path.addArc(center: center, radius: radius * s, startAngle: Angle.degrees(180 + 180 * from), endAngle: Angle.degrees(180 + 180 * to), clockwise: false)
                    return path
                }
                func dot(_ point: CGPoint, _ radius: CGFloat, _ color: Color) {
                    context.fill(circle(point.x, point.y, radius * s), with: .color(color))
                }
                for i in 0...36 { dot(at(Double(i) / 36, 96), 1.1, Theme.ink.opacity(0.2)) }
                context.stroke(arc(0, 1, 86), with: .color(Theme.ink.opacity(0.16)), lineWidth: 1.4 * s)
                let end = min(1, max(0.02, progress))
                context.stroke(arc(0, end, 86), with: .color(Theme.ink), style: StrokeStyle(lineWidth: 2.8 * s, lineCap: .round))
                dot(at(0, 86), 2.6, Theme.ink)
                var tick = Path()
                tick.move(to: at(end, 86))
                tick.addLine(to: at(end, 101))
                context.stroke(tick, with: .color(Theme.ink), style: StrokeStyle(lineWidth: 1.4 * s, lineCap: .round))
                dot(at(end, 86), 5.2, Theme.ink)
            }
            BigNumber(value: value, unit: unit, size: 46).spoken().padding(.horizontal, 60)
        }
        .aspectRatio(232 / 112, contentMode: .fit)
        .overlay(alignment: .bottomLeading) { Text(low).font(.mono(11)).foregroundStyle(.muted).offset(y: 18) }
        .overlay(alignment: .bottomTrailing) { Text(high).font(.mono(11)).foregroundStyle(.muted).offset(y: 18) }
        .scaleDirection() // The needle runs left to right in every language, so its ends must too.
        .padding(.bottom, 18)
    }
}

/// The pale instrument card that holds a dial.
struct DialCard: View {
    var caption: String
    var note: String
    var progress: Double
    var value: String
    var unit: String
    var low: String
    var high: String
    var footer: String

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                MonoLabel(text: caption)
                Spacer()
                Text(note).font(.mono(12, medium: true))
            }
            Dial(progress: progress, value: value, unit: unit, low: low, high: high).frame(maxWidth: 260)
            Text(footer).font(.app(.footnote)).foregroundStyle(.muted).multilineTextAlignment(.center)
        }
        .padding(22)
        .frame(maxWidth: .infinity)
        .background {
            let shape = RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
            shape.fill(LinearGradient(stops: [
                Gradient.Stop(color: Color(hex: 0xE6F4FB), location: 0),
                Gradient.Stop(color: Color(hex: 0xF6F7FC), location: 0.45),
                Gradient.Stop(color: .white, location: 0.83),
            ], startPoint: .top, endPoint: .bottom))
            .overlay(shape.strokeBorder(Theme.hairline, lineWidth: 1))
            .compositingGroup()
            .shadow(color: Theme.ink.opacity(0.05), radius: 9, y: 5)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(caption): \(value) \(unit). \(footer)")
    }
}

/// A tile from the design: title, a line drawing, a numeral and a small caption.
struct ReadingTile<Art: View>: View {
    var title: String
    var wash: Wash?
    var value: String
    var unit: String = ""
    var tag: String = ""
    var caption: String
    var opens = false
    @ViewBuilder var art: Art

    var body: some View {
        let content = VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 6) {
                Text(title)
                    .font(.app(.subheadline, .medium))
                    .foregroundStyle(wash == nil ? Theme.muted : Color.white)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                if opens { ArrowDot() }
            }
            .frame(minHeight: 34, alignment: .top)
            art
                .frame(height: 68)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .accessibilityHidden(true)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                BigNumber(value: value, unit: unit, size: 32)
                if !tag.isEmpty {
                    Text(tag)
                        .font(.mono(10.5, medium: true))
                        .lineLimit(1)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(wash == nil ? Theme.raised : Color.white.opacity(0.26), in: Capsule())
                }
            }
            Text(caption)
                .font(.app(.caption, .medium))
                .foregroundStyle(.muted)
                .lineLimit(3)
                .multilineTextAlignment(.leading)
                .padding(.top, 2)
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 190, maxHeight: .infinity, alignment: .topLeading)

        Group {
            if let wash { content.onWash(wash) } else { content.panel(26, fill: Theme.tile) }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// Two tiles side by side at the same height, or stacked when the text is very large.
struct TilePair<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @ViewBuilder var content: Content

    var body: some View {
        if typeSize.isAccessibilitySize {
            VStack(spacing: 12) { content }
        } else {
            HStack(alignment: .top, spacing: 12) { content }.fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Line drawings for tiles (drawn on the design's 169 x 68 board)

private extension View {
    func board() -> some View { aspectRatio(169 / 68, contentMode: .fit) }
}

private func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> Path {
    Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
}

/// One heartbeat-like spike per visit. Taller means longer, and the longest gets a ring.
struct SpikeTrace: View {
    var values: [Double]

    var body: some View {
        Canvas { context, size in
            let s = size.width / 169
            context.scaleBy(x: s, y: s)
            for x in stride(from: CGFloat(14), to: 156, by: 7) { context.fill(circle(x, 62, 0.9), with: .color(.white.opacity(0.45))) }
            let base: CGFloat = 45
            guard !values.isEmpty else {
                var flat = Path()
                flat.move(to: CGPoint(x: 13, y: base))
                flat.addLine(to: CGPoint(x: 156, y: base))
                context.stroke(flat, with: .color(.white.opacity(0.8)), lineWidth: 1.4)
                return
            }
            let top = max(values.max() ?? 1, 0.1)
            let step = 143 / CGFloat(values.count)
            let k = min(1, step / 34)
            var line = Path()
            line.move(to: CGPoint(x: 13, y: base))
            var peaks: [CGPoint] = []
            for (i, value) in values.enumerated() {
                let x = 13 + step * (CGFloat(i) + 0.5)
                let height = 6 + 28 * CGFloat(value / top)
                line.addLine(to: CGPoint(x: x - 11 * k, y: base))
                line.addQuadCurve(to: CGPoint(x: x - 5 * k, y: base), control: CGPoint(x: x - 8 * k, y: base - 7))
                line.addLine(to: CGPoint(x: x - 2.6 * k, y: base + 3))
                line.addLine(to: CGPoint(x: x, y: base - height))
                line.addLine(to: CGPoint(x: x + 2.6 * k, y: base + 7))
                line.addLine(to: CGPoint(x: x + 4.6 * k, y: base))
                line.addQuadCurve(to: CGPoint(x: x + 13 * k, y: base), control: CGPoint(x: x + 9 * k, y: base - 9))
                peaks.append(CGPoint(x: x, y: base - height - 3))
            }
            line.addLine(to: CGPoint(x: 156, y: base))
            context.stroke(line, with: .color(.white.opacity(0.95)), style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
            let tallest = values.firstIndex(of: values.max() ?? 0) ?? 0
            for (i, p) in peaks.enumerated() {
                if i == tallest {
                    context.fill(circle(p.x, p.y, 6.5), with: .color(.white.opacity(0.2)))
                    context.stroke(circle(p.x, p.y, 6.5), with: .color(.white.opacity(0.7)), lineWidth: 0.9)
                }
                context.fill(circle(p.x, p.y, i == tallest ? 2.4 : 1.6), with: .color(.white.opacity(i == tallest ? 1 : 0.85)))
            }
        }
        .scaleDirection()
        .board()
    }
}

/// Rings that stack up as the goal gets closer.
struct Coils: View {
    var progress: Double

    var body: some View {
        Canvas { context, size in
            let s = size.width / 169
            context.scaleBy(x: s, y: s)
            let count = 17
            let lit = Int((min(1, max(0, progress)) * Double(count)).rounded())
            for i in 0..<count {
                let rect = CGRect(x: 18 + CGFloat(i) * 5.6, y: 9, width: 36, height: 50)
                let on = i < lit
                let strength = on ? 0.3 + 0.65 * Double(i + 1) / Double(max(1, lit)) : 0.13
                context.stroke(Path(roundedRect: rect, cornerRadius: 18, style: .continuous), with: .color(.white.opacity(strength)), lineWidth: on && i == lit - 1 ? 1.7 : 0.9)
            }
        }
        .scaleDirection()
        .board()
    }
}

/// Nested outlines that brighten from the middle outwards, like a glass filling up.
struct Contours: View {
    var progress: Double

    var body: some View {
        Canvas { context, size in
            let s = size.width / 169
            context.scaleBy(x: s, y: s)
            let count = 13
            let lit = Int((min(1, max(0, progress)) * Double(count)).rounded())
            for i in 0..<count {
                let inset = CGFloat(i) * 2.25
                let rect = CGRect(x: 26 + inset * 2.2, y: 5 + inset, width: 117 - inset * 3.1, height: 58 - inset * 2)
                let on = count - i <= lit
                context.stroke(Path(roundedRect: rect, cornerRadius: min(20, rect.height / 2), style: .continuous),
                               with: .color(.white.opacity(on ? 0.92 : 0.24)), lineWidth: on ? 1.2 : 0.85)
            }
        }
        .scaleDirection()
        .board()
    }
}

/// The last visits as points inside a ring. Dark points were in the typical range, and coral marks the newest one that wasn't.
struct VisitMap: View {
    var typical: [Bool]

    private static let spots: [CGPoint] = [(59, 15), (81, 15), (49, 25), (59, 25), (70, 25), (81, 25), (91, 25), (45, 36), (57, 36), (70, 36), (83, 36), (95, 36),
                                           (49, 47), (59, 47), (70, 47), (81, 47), (91, 47), (61, 57), (79, 57)].map { CGPoint(x: $0.0, y: $0.1) }

    var body: some View {
        Canvas { context, size in
            let s = size.height / 68
            context.translateBy(x: size.width / 2 - 70 * s, y: 0)
            context.scaleBy(x: s, y: s)
            context.stroke(circle(70, 35, 32), with: .color(Theme.ink.opacity(0.16)), lineWidth: 0.9)
            context.stroke(circle(70, 35, 29), with: .color(Theme.ink.opacity(0.3)), lineWidth: 0.9)
            let shown = Array(typical.suffix(Self.spots.count))
            let odd = shown.lastIndex(of: false)
            for (i, spot) in Self.spots.enumerated() {
                guard i < shown.count else {
                    context.fill(circle(spot.x, spot.y, 1.5), with: .color(Theme.ink.opacity(0.14)))
                    continue
                }
                if i == odd {
                    context.fill(circle(spot.x, spot.y, 6), with: .color(Theme.coral.opacity(0.24)))
                    context.stroke(circle(spot.x, spot.y, 6), with: .color(Theme.coral), lineWidth: 0.9)
                }
                context.fill(circle(spot.x, spot.y, 2.2), with: .color(shown[i] ? Theme.ink.opacity(0.75) : Theme.coral))
            }
        }
        .scaleDirection()
    }
}

/// The colon in outline, over a slider from zero to the person's limit.
struct LimitSlider: View {
    var progress: Double

    var body: some View {
        Canvas { context, size in
            let s = size.width / 169
            context.scaleBy(x: s, y: s)
            var gut = Path()
            gut.move(to: CGPoint(x: 66, y: 34))
            gut.addCurve(to: CGPoint(x: 66, y: 12), control1: CGPoint(x: 61, y: 27), control2: CGPoint(x: 61, y: 18))
            gut.addCurve(to: CGPoint(x: 104, y: 12), control1: CGPoint(x: 75, y: 1), control2: CGPoint(x: 95, y: 14))
            gut.addCurve(to: CGPoint(x: 100, y: 35), control1: CGPoint(x: 110, y: 19), control2: CGPoint(x: 108, y: 32))
            gut.addCurve(to: CGPoint(x: 85, y: 47), control1: CGPoint(x: 90, y: 38), control2: CGPoint(x: 85, y: 39))
            context.stroke(gut, with: .color(.white.opacity(0.95)), style: StrokeStyle(lineWidth: 10, lineCap: .round, lineJoin: .round))
            context.stroke(gut, with: .color(Color(hex: 0xD98A74)), style: StrokeStyle(lineWidth: 7, lineCap: .round, lineJoin: .round))
            var inner = Path()
            inner.move(to: CGPoint(x: 76, y: 22))
            inner.addCurve(to: CGPoint(x: 94, y: 22), control1: CGPoint(x: 80, y: 14), control2: CGPoint(x: 89, y: 30))
            inner.move(to: CGPoint(x: 77, y: 30))
            inner.addCurve(to: CGPoint(x: 92, y: 30), control1: CGPoint(x: 81, y: 24), control2: CGPoint(x: 87, y: 36))
            context.stroke(inner, with: .color(.white.opacity(0.9)), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
            let track = CGRect(x: 14, y: 59, width: 141, height: 4)
            context.fill(Path(roundedRect: track, cornerRadius: 2), with: .color(.white.opacity(0.34)))
            let x = 14 + 141 * CGFloat(min(1, max(0.03, progress)))
            context.fill(Path(roundedRect: CGRect(x: 14, y: 59, width: x - 14, height: 4), cornerRadius: 2), with: .color(.white))
            context.fill(circle(x, 61, 6), with: .color(.white.opacity(0.35)))
            context.fill(circle(x, 61, 3.6), with: .color(.white))
        }
        .scaleDirection()
        .board()
    }
}

/// Midnight to midnight on fine graph paper, with a spike at each hour the person usually goes.
struct DayTrace: View {
    var hours: [Int: Int]

    var body: some View {
        Canvas { context, size in
            let s = size.width / 169
            context.scaleBy(x: s, y: s)
            for (i, x) in stride(from: CGFloat(4), through: 165, by: 7).enumerated() {
                var line = Path()
                line.move(to: CGPoint(x: x, y: 2))
                line.addLine(to: CGPoint(x: x, y: 66))
                context.stroke(line, with: .color(Theme.ink.opacity(i % 5 == 0 ? 0.08 : 0.04)), lineWidth: 0.6)
            }
            for (i, y) in stride(from: CGFloat(3), through: 66, by: 7).enumerated() {
                var line = Path()
                line.move(to: CGPoint(x: 4, y: y))
                line.addLine(to: CGPoint(x: 165, y: y))
                context.stroke(line, with: .color(Theme.ink.opacity(i % 5 == 0 ? 0.08 : 0.04)), lineWidth: 0.6)
            }
            let base: CGFloat = 50
            let top = max(1, hours.values.max() ?? 1)
            let peakHour = hours.filter { $0.value == top }.map(\.key).min()
            var trace = Path()
            trace.move(to: CGPoint(x: 4, y: base))
            for hour in hours.keys.sorted() {
                let x = 4 + 161 * (CGFloat(hour) + 0.5) / 24
                let h = 34 * CGFloat(hours[hour] ?? 0) / CGFloat(top)
                trace.addLine(to: CGPoint(x: x - 2.8, y: base))
                trace.addLine(to: CGPoint(x: x - 1.4, y: base + 2))
                trace.addLine(to: CGPoint(x: x, y: base - h))
                trace.addLine(to: CGPoint(x: x + 1.5, y: base + 6))
                trace.addLine(to: CGPoint(x: x + 2.9, y: base))
            }
            trace.addLine(to: CGPoint(x: 165, y: base))
            context.stroke(trace, with: .color(Color(hex: 0x12444F)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
            if let peakHour, !hours.isEmpty {
                let x = 4 + 161 * (CGFloat(peakHour) + 0.5) / 24
                context.fill(circle(x, base - 41, 3), with: .color(Color(hex: 0x22B07D)))
            }
        }
        .scaleDirection()
        .board()
    }
}

/// Noise that settles into a calm wave, over one capsule per recent visit. Bright capsules were easy.
struct EaseTrace: View {
    var easy: [Bool]

    var body: some View {
        Canvas { context, size in
            let s = size.width / 169
            context.scaleBy(x: s, y: s)
            var noise = Path()
            noise.move(to: CGPoint(x: 13, y: 26))
            for i in 1...24 {
                let swing: CGFloat = [7, -9, 4, -12, 11, -5, 13, -8][i % 8]
                noise.addLine(to: CGPoint(x: 13 + CGFloat(i) * 2, y: 26 + swing * (1 - CGFloat(i) / 34)))
            }
            noise.addLine(to: CGPoint(x: 64, y: 26))
            context.stroke(noise, with: .color(.white.opacity(0.65)), style: StrokeStyle(lineWidth: 1, lineJoin: .round))
            var wave = Path()
            wave.move(to: CGPoint(x: 66, y: 26))
            for x in stride(from: CGFloat(66), through: 154, by: 2) {
                wave.addLine(to: CGPoint(x: x, y: 26 + 11 * sin((x - 66) / 88 * .pi * 3)))
            }
            context.stroke(wave, with: .color(.white), style: StrokeStyle(lineWidth: 1.9, lineCap: .round, lineJoin: .round))
            context.fill(circle(65, 26, 5.5), with: .color(.white.opacity(0.3)))
            context.stroke(circle(65, 26, 5.5), with: .color(.white.opacity(0.9)), lineWidth: 1)
            context.fill(circle(154, 26 + 11 * sin(CGFloat.pi * 3), 2.6), with: .color(.white))
            let shown = Array(easy.suffix(16))
            for i in 0..<16 {
                let known = i < shown.count
                let bright = known && shown[i]
                let height: CGFloat = known ? (bright ? 13 : 7) : 4
                let rect = CGRect(x: 14 + CGFloat(i) * 9, y: 57 - height / 2, width: 5, height: height)
                context.fill(Path(roundedRect: rect, cornerRadius: 2.5), with: .color(.white.opacity(bright ? 0.95 : 0.4)))
            }
        }
        .scaleDirection()
        .board()
    }
}

/// The dark recording panel: two labelled traces with a frosted lens over the moment that stands out.
struct TraceStrip: View {
    var topName: String
    var bottomName: String
    /// Values from 0 to 1, oldest first.
    var top: [Double]
    var bottom: [Double]
    var focus: Int?

    private func points(_ values: [Double], y: CGFloat, height: CGFloat, size: CGSize) -> [CGPoint] {
        let left: CGFloat = 62, right = size.width - 18
        guard values.count > 1 else { return [CGPoint(x: left, y: y), CGPoint(x: right, y: y)] }
        return values.enumerated().map { i, v in
            CGPoint(x: left + (right - left) * CGFloat(i) / CGFloat(values.count - 1), y: y - height * CGFloat(min(1, max(0, v))))
        }
    }

    private func curve(_ points: [CGPoint]) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: first)
        for (a, b) in zip(points, points.dropFirst()) {
            let mid = (a.x + b.x) / 2
            path.addCurve(to: b, control1: CGPoint(x: mid, y: a.y), control2: CGPoint(x: mid, y: b.y))
        }
        return path
    }

    var body: some View {
        Canvas { context, size in
            for i in 0..<9 {
                let d = CGFloat(i)
                let rect = CGRect(x: 14 + d * 15, y: 9 + d * 5, width: size.width - 30 - d * 25, height: size.height - 18 - d * 10)
                guard rect.width > 20, rect.height > 12 else { break }
                context.stroke(Path(roundedRect: rect, cornerRadius: min(36, rect.height / 2), style: .continuous), with: .color(.white.opacity(0.15 - Double(i) * 0.011)), lineWidth: 0.8)
            }
            let upper = points(top, y: size.height * 0.45, height: size.height * 0.32, size: size)
            let lower = points(bottom, y: size.height * 0.88, height: size.height * 0.32, size: size)
            if let focus, upper.indices.contains(focus) {
                let x = upper[focus].x
                let lens = CGRect(x: min(size.width - 50, max(56, x - 20)), y: 8, width: 40, height: size.height - 16)
                let shape = Path(roundedRect: lens, cornerRadius: 13, style: .continuous)
                context.fill(shape, with: .color(.white.opacity(0.13)))
                context.stroke(shape, with: .color(.white.opacity(0.6)), lineWidth: 0.9)
            }
            for (list, color) in [(upper, Color.white), (lower, Color(hex: 0xD6FFF1))] {
                let path = curve(list)
                var glow = context
                glow.addFilter(.blur(radius: 3))
                glow.stroke(path, with: .color(color.opacity(0.5)), lineWidth: 4)
                context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: 1.9, lineCap: .round, lineJoin: .round))
            }
            if let focus, upper.indices.contains(focus) {
                let p = upper[focus]
                context.fill(circle(p.x, p.y, 5), with: .color(Color(hex: 0xFFDAB9)))
                context.stroke(circle(p.x, p.y, 5), with: .color(.white), lineWidth: 1.6)
            }
        }
        .scaleDirection()
        .overlay(alignment: .leading) {
            VStack(alignment: .leading) {
                Text(topName).frame(maxHeight: .infinity)
                Text(bottomName).frame(maxHeight: .infinity)
            }
            .font(.mono(11, medium: true))
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .padding(.leading, 12)
        }
        .scaleDirection()
        .frame(height: 136)
        .background(Color(hex: 0x102226).opacity(0.24), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(.white.opacity(0.28), lineWidth: 1))
        .accessibilityHidden(true)
    }
}

/// The dark slate card around a strip.
struct StripCard<Content: View>: View {
    var title: String
    var tag: String
    var footer: String
    var link: String = ""
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.app(.headline)).multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                if !tag.isEmpty {
                    Text(tag)
                        .font(.mono(11, medium: true))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(.white.opacity(0.22), in: Capsule())
                        .overlay(Capsule().strokeBorder(.white.opacity(0.4), lineWidth: 1))
                }
            }
            content
            HStack(alignment: .firstTextBaseline) {
                Text(footer).font(.app(.footnote, .medium)).multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                if !link.isEmpty { Text(link + (Language.isArabic ? " ←" : " →")).font(.mono(11, medium: true)).lineLimit(1) }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .onWash(.slate, radius: Theme.corner)
        .contentShape(Rectangle())
    }
}

/// A round button from the design's four-circle cluster.
struct Orb: View {
    var title: String
    var detail: String
    var symbol: String
    var dark = false
    var size: CGFloat = 78

    var body: some View {
        VStack(spacing: 2) {
            Icon(symbol, size: dark ? 19 : 17).frame(height: 20)
            Text(title).font(.app(.footnote, .medium)).lineLimit(1).minimumScaleFactor(0.7)
            if !detail.isEmpty {
                Text(detail).font(.app(.caption2)).foregroundStyle(dark ? Theme.mint : Theme.muted).lineLimit(1).minimumScaleFactor(0.7)
            }
        }
        .foregroundStyle(dark ? Color.white : Theme.ink)
        .padding(6)
        .frame(width: size, height: size)
        .background { Circle().fill(dark ? Theme.ink : Color.white.opacity(0.97)).shadow(color: Theme.ink.opacity(dark ? 0.24 : 0.07), radius: dark ? 11 : 8, y: dark ? 9 : 5) }
        .overlay(Circle().strokeBorder(Theme.hairline, lineWidth: dark ? 0 : 1))
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .contentShape(Circle())
        .accessibilityElement(children: .combine)
    }
}
