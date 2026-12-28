import SwiftUI

/// A white panel, the basic surface of the design.
struct Card<Content: View>: View {
    var padding: CGFloat = 22
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .panel()
    }
}

extension View {
    func panel(_ radius: CGFloat = Theme.corner, fill: Color = Theme.card.opacity(0.96)) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        // The shadow sits on the surface alone, or every chip and letter inside would cast one too.
        return background { shape.fill(fill).shadow(color: Theme.ink.opacity(0.05), radius: 9, y: 5) }
            .overlay(shape.strokeBorder(Theme.hairline, lineWidth: 1))
    }

    /// White text on one of the color washes, with a trace of shadow so small print stays readable.
    func onWash(_ wash: Wash, radius: CGFloat = 28) -> some View {
        foregroundStyle(Color.white)
            .environment(\.washInk, .white)
            .shadow(color: Theme.ink.opacity(0.28), radius: 2.5, y: 0.5)
            .background {
                WashSurface(wash: wash, radius: radius)
                    .compositingGroup()
                    .shadow(color: Theme.ink.opacity(0.12), radius: 10, y: 6)
            }
    }
}

/// A scrolling page on the studio backdrop, used by every main screen.
struct Page<Content: View>: View {
    @Environment(\.layout) private var layout
    /// Pages made of columns use the whole window. Single-column pages stay at a readable width.
    var fills = false
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.gap) { content }
                .frame(maxWidth: layout == .phone ? .infinity : (fills ? 1400 : 760))
                .frame(maxWidth: .infinity)
                .padding(.horizontal, layout.margin)
                .padding(.bottom, 40)
                .foregroundStyle(Theme.ink)
        }
        .debugAnchor()
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .background { Backdrop() }
    }
}

extension View {
    /// Lets the screenshot script open a page part of the way down. Does nothing in the real app.
    @ViewBuilder func debugAnchor() -> some View {
        #if DEBUG
        defaultScrollAnchor(UnitPoint(x: 0.5, y: UserDefaults.standard.double(forKey: "scroll")))
        #else
        self
        #endif
    }
}

struct PageHeader: View {
    var title: String
    var detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ViewThatFits(in: .horizontal) {
                Text(title).font(.app(.largeTitle)).tracking(Typeface.tracking(-0.8)).lineLimit(1)
                Text(title).font(.custom(Typeface.outfit(.regular), size: 34, relativeTo: .largeTitle)).tracking(Typeface.tracking(-0.8)).lineLimit(1)
                Text(title).font(.app(.title)).tracking(Typeface.tracking(-0.5))
            }
            .accessibilityAddTraits(.isHeader)
            Text(detail).font(.app(.footnote)).foregroundStyle(.muted)
        }
        .padding(.top, 10)
        .padding(.horizontal, 6)
    }
}

struct SectionTitle: View {
    var text: String
    var body: some View {
        Text(text)
            .font(.app(.title2))
            .tracking(Typeface.tracking(-0.3))
            .padding(.top, 14)
            .padding(.horizontal, 6)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A numeral in ink with its unit or decimals in a lighter gray.
struct BigNumber: View {
    var value: String
    var unit: String = ""
    var size: CGFloat = 40
    @Environment(\.washInk) private var washInk

    var body: some View {
        (Text(value).font(.numeral(size))
            + Text(unit.isEmpty ? "" : " " + unit).font(.numeral(size * 0.7, light: true)).foregroundColor(washInk?.opacity(0.9) ?? Theme.faint))
            .tracking(Typeface.tracking(-size * 0.02))
            .lineLimit(1)
            .minimumScaleFactor(0.5)
    }
}

struct Bar: View {
    var progress: Double
    var colors: [Color] = [Theme.sky, Theme.mint]
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.track)
                Capsule()
                    .fill(LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing))
                    .frame(width: progress <= 0 ? 0 : max(7, geo.size.width * min(1, progress)))
            }
        }
        .frame(height: 7)
        .accessibilityHidden(true)
    }
}

/// The bar colors of the design, in its own order.
enum Spectrum {
    static let sky = [Color(hex: 0x87CEEB), Color(hex: 0x0077BE)]
    static let hot = [Color(hex: 0xE2725B), Color(hex: 0xC71585)]
    static let sea = [Color(hex: 0x00CED1), Color(hex: 0x7FFFD4)]
    static let deep = [Color(hex: 0x213F95), Color(hex: 0xA1E1BC)]
    static let gray = [Color(hex: 0xA9A9A9), Color(hex: 0xE6E6FA)]
    static let all = [sky, sea, deep, gray]
}

/// One line of the spectral card: name, bar, value. A flagged row turns coral.
struct SpectrumRow: View {
    var name: String
    var progress: Double
    var value: String
    var colors: [Color]
    var flagged = false

    var body: some View {
        HStack(spacing: 12) {
            Text(name)
                .font(.app(.footnote, flagged ? .semibold : .regular))
                .foregroundStyle(flagged ? Color(hex: 0xBF4A32) : Theme.muted)
                .frame(minWidth: 84, alignment: .leading)
            Bar(progress: progress, colors: flagged ? Spectrum.hot : colors)
            Text(value)
                .font(.mono(12, medium: true))
                .foregroundStyle(flagged ? Color(hex: 0xBF4A32) : Theme.ink)
                .frame(minWidth: 40, alignment: .trailing)
        }
        .accessibilityElement(children: .combine)
    }
}

struct PanelTitle: View {
    var text: String
    var note: String = ""

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(text).font(.app(.headline)).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            if !note.isEmpty { Text(note).font(.mono(11)).foregroundStyle(.muted) }
        }
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    /// Full width on a phone, but never a giant bar across an iPad.
    static let widest: CGFloat = 480
    /// White with dark text, for use on a color wash.
    var onWash = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.app(.headline))
            .foregroundStyle(onWash ? Theme.ink : Color.white)
            .frame(maxWidth: Self.widest, minHeight: 56)
            .background { Capsule().fill(onWash ? Color.white : Theme.ink).shadow(color: Theme.ink.opacity(0.18), radius: 12, y: 8) }
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

struct QuietButtonStyle: ButtonStyle {
    var onWash = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.app(.subheadline, .medium))
            .foregroundStyle(onWash ? Color.white : Theme.ink)
            .padding(.horizontal, 18)
            .frame(minHeight: 44)
            .background(onWash ? Color.white.opacity(0.22) : Theme.raised, in: Capsule())
            .overlay(Capsule().strokeBorder(onWash ? Color.white.opacity(0.4) : Theme.hairline, lineWidth: 1))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// The small round arrow in the corner of anything that opens.
struct ArrowDot: View {
    var size: CGFloat = 30
    @Environment(\.washInk) private var washInk

    var body: some View {
        ArrowGlyph()
            .stroke(washInk ?? Theme.ink, style: StrokeStyle(lineWidth: 1.2, lineCap: .round, lineJoin: .round))
            .frame(width: 12, height: 12)
            .frame(width: size, height: size)
            .background(washInk == nil ? Theme.raised : Color.white.opacity(0.24), in: Circle())
            .overlay(Circle().strokeBorder(washInk == nil ? Theme.hairline : Color.white.opacity(0.38), lineWidth: 1))
            .accessibilityHidden(true)
    }
}

struct ArrowGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        let s = rect.width / 12
        var path = Path()
        path.move(to: CGPoint(x: 3 * s, y: 9 * s))
        path.addLine(to: CGPoint(x: 9 * s, y: 3 * s))
        path.move(to: CGPoint(x: 9 * s, y: 7.6 * s))
        path.addLine(to: CGPoint(x: 9 * s, y: 3 * s))
        path.addLine(to: CGPoint(x: 4.4 * s, y: 3 * s))
        return path
    }
}

/// A white capsule with a colored dot, for a live reading.
struct StatusPill: View {
    var text: String
    var dot: Color = Theme.coral

    var body: some View {
        HStack(spacing: 8) {
            Circle().fill(dot).frame(width: 7, height: 7)
            Text(text).font(.mono(12)).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Color.white.opacity(0.94), in: Capsule())
        .overlay(Capsule().strokeBorder(dot.opacity(0.3), lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}

/// A small status pill.
struct Badge: View {
    enum Tone { case good, warn, bad }
    var text: String
    var symbol: String
    var tone: Tone

    private var colors: (text: Color, fill: Color) {
        switch tone {
        case .good: return (Theme.good, Theme.goodFill)
        case .warn: return (Theme.warn, Theme.warnFill)
        case .bad: return (Theme.bad, Theme.badFill)
        }
    }

    var body: some View {
        IconText(text, icon: symbol, size: 14)
            .font(.app(.footnote, .semibold))
            .foregroundStyle(colors.text)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(colors.fill, in: Capsule())
    }
}

struct Chip: View {
    var title: String
    var selected: Bool
    /// Marks an answer that needs attention, such as blood.
    var alarming = false
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.app(.subheadline, selected ? .semibold : .medium))
                .padding(.horizontal, 16)
                .frame(minHeight: 44)
                .foregroundStyle(selected ? Color.white : Theme.ink)
                .background(selected ? (alarming ? Theme.bad : Theme.ink) : Theme.raised, in: Capsule())
                .overlay(Capsule().strokeBorder(Theme.hairline, lineWidth: selected ? 0 : 1))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// A row of capsules where one is chosen, in place of the system segmented control.
struct PillPicker<Value: Hashable>: View {
    var options: [(value: Value, title: String)]
    @Binding var selection: Value

    var body: some View {
        FlowLayout(spacing: 8) {
            ForEach(options, id: \.value) { option in
                let on = option.value == selection
                Button { withAnimation(.easeOut(duration: 0.2)) { selection = option.value } } label: {
                    Text(option.title)
                        .font(.app(.footnote, on ? .semibold : .medium))
                        .foregroundStyle(on ? Color.white : Theme.muted)
                        .padding(.horizontal, 16)
                        .frame(minHeight: 38)
                        .background(on ? Theme.ink : Theme.raised, in: Capsule())
                        .padding(.vertical, 3)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
    }
}

/// Wraps chips onto as many lines as needed.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let rows = arrange(subviews, width: width)
        let height = rows.last.map { $0.y + $0.height } ?? 0
        let used = rows.map(\.width).max() ?? 0
        return CGSize(width: width.isFinite ? width : used, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for row in arrange(subviews, width: bounds.width) {
            for item in row.items {
                subviews[item.index].place(at: CGPoint(x: bounds.minX + item.x, y: bounds.minY + row.y),
                                           anchor: .topLeading, proposal: ProposedViewSize(item.size))
            }
        }
    }

    private struct Item { var index: Int; var x: CGFloat; var size: CGSize }
    private struct Row { var y: CGFloat; var height: CGFloat = 0; var width: CGFloat = 0; var items: [Item] = [] }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> [Row] {
        var rows: [Row] = [Row(y: 0)]
        for index in subviews.indices {
            var size = subviews[index].sizeThatFits(.unspecified)
            size.width = min(size.width, width)
            var row = rows[rows.count - 1]
            var x = row.items.isEmpty ? 0 : row.width + spacing
            if x + size.width > width && !row.items.isEmpty {
                row = Row(y: row.y + row.height + spacing)
                rows.append(row)
                x = 0
            }
            row.items.append(Item(index: index, x: x, size: size))
            row.width = x + size.width
            row.height = max(row.height, size.height)
            rows[rows.count - 1] = row
        }
        return rows
    }
}

struct AlertCard: View {
    var alert: HealthAlert
    var dismiss: (() -> Void)?

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Badge(text: alert.level.label, symbol: alert.level.symbol, tone: alert.level.tone)
                    Spacer()
                    if let dismiss {
                        Button(action: dismiss) {
                            Icon("x", size: 16)
                                .foregroundStyle(.muted)
                                .frame(width: 44, height: 32)
                        }
                        .accessibilityLabel(tr("Dismiss"))
                    }
                }
                Text(alert.title).font(.app(.headline))
                Text(alert.body).font(.app(.subheadline)).foregroundStyle(.muted)
            }
        }
    }
}

struct SourceLinks: View {
    var ids: [String]
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(ids.compactMap { Sources.byID[$0] }) { source in
                if let url = URL(string: source.url) {
                    Link(destination: url) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(source.title).font(.app(.subheadline)).multilineTextAlignment(.leading)
                                Text(source.publisher).font(.app(.caption)).foregroundStyle(.muted)
                            }
                            Spacer()
                            Icon("arrow-up-right", size: 14, turns: true).foregroundStyle(.muted)
                        }
                        .foregroundStyle(Theme.ink)
                    }
                }
            }
        }
    }
}

struct BulletList: View {
    var items: [String]
    var symbol: String
    var tint: Color
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(items, id: \.self) { item in
                HStack(alignment: .top, spacing: 10) {
                    Icon(symbol, size: 15).foregroundStyle(tint).padding(.top, 3)
                    Text(item).font(.app(.subheadline))
                }
            }
        }
    }
}

enum Format {
    static func clock(_ seconds: TimeInterval) -> String {
        let s = max(0, Int(seconds))
        let h = s / 3600, m = (s % 3600) / 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s % 60) : String(format: "%d:%02d", m, s % 60)
    }

    static func number(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...1)).locale(Language.locale))
    }

    /// "8:05 AM" today, with the weekday on other days.
    static func moment(_ date: Date, now: Date = Date()) -> String {
        let time = date.shown(date: .omitted, time: .shortened)
        return Calendar.app.isDate(date, inSameDayAs: now) ? time : "\(date.formatted(Language.dates.weekday(.abbreviated))) \(time)"
    }

    /// How long until something, rounded because it's an estimate.
    static func about(_ date: Date, now: Date = Date()) -> String {
        let minutes = max(0, date.timeIntervalSince(now) / 60)
        if minutes < 8 { return tr("in a few minutes") }
        if minutes < 55 { return tr("in about \(Int((minutes / 5).rounded()) * 5) min") }
        let hours = Int((minutes / 60).rounded())
        return hours == 1 ? tr("in about 1 hour") : tr("in about \(hours) hours")
    }

    static func ago(_ date: Date, now: Date = Date()) -> String {
        if now.timeIntervalSince(date) < 60 { return tr("just now") }
        return date.formatted(.relative(presentation: .named).locale(Language.locale))
    }
}
