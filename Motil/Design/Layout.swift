import SwiftUI

/// Which arrangement fits the window. It follows the window's width and not the device, so an iPad in Split View gets the phone layout.
enum LayoutKind {
    case phone, tall, wide

    init(width: CGFloat) {
        self = width >= 1000 ? .wide : (width >= 700 ? .tall : .phone)
    }

    var margin: CGFloat { self == .phone ? 16 : 32 }
}

private struct WindowWidthKey: EnvironmentKey {
    static let defaultValue: CGFloat = 390
}

extension EnvironmentValues {
    var windowWidth: CGFloat {
        get { self[WindowWidthKey.self] }
        set { self[WindowWidthKey.self] = newValue }
    }
    var layout: LayoutKind { LayoutKind(width: windowWidth) }
}

/// Measures the window and passes its width to everything inside, sheets included.
struct WindowReader<Content: View>: View {
    @State private var width: CGFloat = 0
    @ViewBuilder var content: Content

    var body: some View {
        content
            .environment(\.windowWidth, width > 0 ? width : 390)
            .background {
                GeometryReader { geo in
                    Color.clear.onChange(of: geo.size.width, initial: true) { _, new in width = new }
                }
            }
    }
}

/// Two columns side by side on iPad, one after the other on iPhone.
struct TwoColumns<Leading: View, Trailing: View>: View {
    @Environment(\.layout) private var layout
    /// The width of the first column as a share of both.
    var split: CGFloat = 0.5
    @ViewBuilder var leading: Leading
    @ViewBuilder var trailing: Trailing

    var body: some View {
        if layout == .phone {
            leading
            trailing
        } else {
            Columns(shares: [split, 1 - split], spacing: 20) {
                VStack(alignment: .leading, spacing: Theme.gap) { leading }
                VStack(alignment: .leading, spacing: Theme.gap) { trailing }
            }
        }
    }
}

/// Places views in columns whose widths are fixed shares of the space, aligned at the top.
struct Columns: Layout {
    var shares: [CGFloat]
    var spacing: CGFloat = 20

    private func widths(_ total: CGFloat) -> [CGFloat] {
        let free = max(0, total - spacing * CGFloat(shares.count - 1))
        let sum = shares.reduce(0, +)
        return shares.map { free * $0 / sum }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let total = proposal.width ?? 800
        let heights = zip(subviews, widths(total)).map { view, width in view.sizeThatFits(ProposedViewSize(width: width, height: nil)).height }
        return CGSize(width: total, height: heights.max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        for (view, width) in zip(subviews, widths(bounds.width)) {
            view.place(at: CGPoint(x: x, y: bounds.minY), anchor: .topLeading, proposal: ProposedViewSize(width: width, height: nil))
            x += width + spacing
        }
    }
}

extension View {
    /// Keeps lists and forms at a comfortable reading width on a big screen.
    func readableWidth(_ limit: CGFloat = 760) -> some View {
        frame(maxWidth: limit).frame(maxWidth: .infinity)
    }
}
