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

/// A scrolling page on the soft gray canvas, used by every main screen.
struct Page<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.gap) { content }
                .padding(.horizontal, 16)
                .padding(.bottom, 32)
        }
        .background(Theme.canvas.ignoresSafeArea())
    }
}

struct SectionTitle: View {
    var text: String
    var body: some View {
        Text(text)
            .font(.title3.weight(.semibold))
            .padding(.top, 10)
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
                .font(.system(size: size * min(scale, 1.4), weight: .light))
                .monospacedDigit()
            if !unit.isEmpty {
                Text(unit).font(.subheadline).foregroundStyle(.secondary)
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
    var lineWidth: CGFloat = 10
    @ViewBuilder var center: Center

    var body: some View {
        ZStack {
            Circle().stroke(Theme.track, lineWidth: lineWidth)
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
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.track)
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
                    Text(title).foregroundStyle(.secondary)
                }
                .font(.footnote.weight(.medium))
                BigNumber(value: value, unit: unit, size: 32)
                Text(note.isEmpty ? " " : note)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(2, reservesSpace: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Theme.onAccent)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(Theme.accent, in: Capsule())
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

struct QuietButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Theme.accent)
            .padding(.horizontal, 16)
            .frame(minHeight: 44)
            .background(Theme.accent.opacity(0.12), in: Capsule())
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

struct Chip: View {
    var title: String
    var selected: Bool
    var tint: Color = Theme.accent
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if selected { Image(systemName: "checkmark").font(.caption.weight(.bold)) }
                Text(title)
            }
            .font(.subheadline)
            .padding(.horizontal, 14)
            .frame(minHeight: 40)
            .foregroundStyle(selected ? tint : Color.primary)
            .background(selected ? tint.opacity(0.14) : Theme.canvas, in: Capsule())
            .overlay(Capsule().strokeBorder(selected ? tint : Theme.hairline))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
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
                    Label(alert.level.label, systemImage: alert.level.symbol)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(alert.level.tint)
                    Spacer()
                    if let dismiss {
                        Button(action: dismiss) {
                            Image(systemName: "xmark")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .frame(width: 44, height: 32)
                        }
                        .accessibilityLabel("Dismiss")
                    }
                }
                Text(alert.title).font(.headline)
                Text(alert.body).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .overlay(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
            .strokeBorder(alert.level.tint.opacity(0.5)))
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
                                Text(source.title).font(.subheadline).multilineTextAlignment(.leading)
                                Text(source.publisher).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "arrow.up.right").font(.caption).foregroundStyle(.secondary)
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
                    Image(systemName: symbol).font(.footnote).foregroundStyle(tint)
                    Text(item).font(.subheadline)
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
