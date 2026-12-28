import SwiftUI

struct Card<Content: View>: View {
    var padding: CGFloat = 18
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
    }
}

/// A card with a color wash. Use at most one or two per screen.
struct AuraCard<Content: View>: View {
    var aura: Aura
    var padding: CGFloat = 22
    @ViewBuilder var content: Content
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        content
            .foregroundStyle(aura.ink)
            .environment(\.washInk, aura.ink)
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                aura.gradient
                    .overlay(Color.black.opacity(scheme == .dark && aura != .amber ? 0.22 : 0))
                    .clipShape(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
            }
    }
}

/// A scrolling page on the soft gray canvas, used by every main screen.
struct Page<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.gap) { content }
                .padding(.horizontal, 16)
                .padding(.bottom, 32)
                .foregroundStyle(Theme.ink)
        }
        #if DEBUG
        .defaultScrollAnchor(UserDefaults.standard.bool(forKey: "bottom") ? .bottom : .top)
        #endif
        .background(Theme.canvas.ignoresSafeArea())
    }
}

struct SectionTitle: View {
    var text: String
    var body: some View {
        Text(text)
            .font(.app(.title2))
            .tracking(-0.3)
            .padding(.top, 14)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Large, light numerals with a small unit.
struct BigNumber: View {
    var value: String
    var unit: String = ""
    var size: CGFloat = 40

    @ScaledMetric(relativeTo: .largeTitle) private var scale: CGFloat = 1

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(value)
                .font(.custom(Typeface.name(.light), fixedSize: size * min(scale, 1.4)))
                .tracking(-0.5)
            if !unit.isEmpty {
                Text(unit).font(.app(.subheadline)).foregroundStyle(.muted)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .accessibilityElement(children: .combine)
    }
}

struct Ring<Center: View>: View {
    var progress: Double
    var tint: Color
    var track: Color = Theme.track
    var lineWidth: CGFloat = 10
    @ViewBuilder var center: Center

    var body: some View {
        ZStack {
            Circle().stroke(track, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(1, max(0, progress)))
                .stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                // Only the ring moves. Animating the center makes changing digits ghost.
                .animation(.easeOut(duration: 0.5), value: progress)
            center
        }
        .padding(lineWidth / 2)
    }
}

struct Bar: View {
    var progress: Double
    var tint: Color
    var track: Color = Theme.track
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(track)
                Capsule().fill(tint).frame(width: geo.size.width * min(1, max(0, progress)))
            }
        }
        .frame(height: 6)
        .accessibilityHidden(true)
    }
}

struct Tile: View {
    var title: String
    var symbol: String
    var tint: Color
    var value: String
    var unit: String = ""
    var note: String = ""

    var body: some View {
        Card(padding: 16) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: symbol).foregroundStyle(tint)
                    Text(title).lineLimit(1).minimumScaleFactor(0.8)
                }
                .font(.app(.subheadline, .medium))
                BigNumber(value: value, unit: unit, size: 32)
                Text(note.isEmpty ? " " : note)
                    .font(.app(.footnote))
                    .foregroundStyle(.muted)
                    .lineLimit(2, reservesSpace: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    /// White with dark text, for use on a color wash.
    var onAura = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.app(.headline))
            .foregroundStyle(onAura ? Theme.onLime : Theme.onAction)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(onAura ? Color.white : Theme.action, in: Capsule())
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

struct QuietButtonStyle: ButtonStyle {
    var onAura = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.app(.subheadline, .medium))
            .foregroundStyle(onAura ? Color.white : Theme.ink)
            .padding(.horizontal, 18)
            .frame(minHeight: 44)
            .background(onAura ? Color.white.opacity(0.16) : Theme.raised, in: Capsule())
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// A small status pill.
struct Badge: View {
    enum Tone { case lime, warn, bad }
    var text: String
    var symbol: String
    var tone: Tone

    private var colors: (text: Color, fill: Color) {
        switch tone {
        case .lime: return (Theme.onLime, Theme.lime)
        case .warn: return (Theme.warn, Theme.warnFill)
        case .bad: return (Theme.bad, Theme.badFill)
        }
    }

    var body: some View {
        Label(text, systemImage: symbol)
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
            HStack(spacing: 5) {
                if selected { Image(systemName: "checkmark").font(.app(.caption, .semibold)) }
                Text(title)
            }
            .font(.app(.subheadline, .medium))
            .padding(.horizontal, 16)
            .frame(minHeight: 42)
            .foregroundStyle(selected ? (alarming ? Theme.bad : Theme.onLime) : Theme.ink)
            .background(selected ? (alarming ? Theme.badFill : Theme.lime) : Theme.raised, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

extension View {
    /// Puts system lists and forms on the same canvas, in the same type.
    func appForm() -> some View {
        scrollContentBackground(.hidden)
            .background(Theme.canvas.ignoresSafeArea())
            .font(.app(.body))
            .tint(Theme.accent)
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
                            Image(systemName: "xmark")
                                .font(.app(.footnote, .semibold))
                                .foregroundStyle(.muted)
                                .frame(width: 44, height: 32)
                        }
                        .accessibilityLabel("Dismiss")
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
                            Image(systemName: "arrow.up.right").font(.app(.caption)).foregroundStyle(.muted)
                        }
                        .foregroundStyle(Color.primary)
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
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Image(systemName: symbol).font(.app(.footnote)).foregroundStyle(tint)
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
        value.formatted(.number.precision(.fractionLength(0...1)))
    }

    static func ago(_ date: Date, now: Date = Date()) -> String {
        if now.timeIntervalSince(date) < 60 { return "just now" }
        return date.formatted(.relative(presentation: .named))
    }
}
