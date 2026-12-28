import SwiftUI
import UIKit

/// Urbanist, the typeface of the design. It scales with the person's text size setting.
enum Typeface {
    static func name(_ weight: Font.Weight) -> String {
        switch weight {
        case .ultraLight, .thin, .light: return "Urbanist-Light"
        case .medium: return "Urbanist-Medium"
        case .semibold, .bold, .heavy, .black: return "Urbanist-SemiBold"
        default: return "Urbanist-Regular"
        }
    }

    /// Slightly above Apple's sizes, because Urbanist's letters are smaller.
    static func size(_ style: Font.TextStyle) -> CGFloat {
        switch style {
        case .largeTitle: return 36
        case .title: return 30
        case .title2: return 24
        case .title3: return 21
        case .headline: return 18
        case .callout: return 17
        case .subheadline: return 16
        case .footnote: return 14
        case .caption: return 13
        case .caption2: return 12
        default: return 18
        }
    }

    /// Titles, segmented controls and tabs are drawn by UIKit, so they need the font set here.
    @MainActor static func applyToSystemBars() {
        func font(_ weight: Font.Weight, _ size: CGFloat, _ style: UIFont.TextStyle) -> UIFont {
            let base = UIFont(name: name(weight), size: size) ?? .systemFont(ofSize: size)
            return UIFontMetrics(forTextStyle: style).scaledFont(for: base, maximumPointSize: size * 1.4)
        }
        UINavigationBar.appearance().largeTitleTextAttributes = [.font: font(.regular, 36, .largeTitle)]
        UINavigationBar.appearance().titleTextAttributes = [.font: font(.medium, 19, .headline)]
        UISegmentedControl.appearance().setTitleTextAttributes([.font: font(.medium, 15, .subheadline)], for: .normal)
        UITabBarItem.appearance().setTitleTextAttributes([.font: UIFont(name: name(.medium), size: 11) ?? .systemFont(ofSize: 11)], for: .normal)
    }
}

extension Font {
    static func app(_ style: Font.TextStyle, _ weight: Font.Weight? = nil) -> Font {
        .custom(Typeface.name(weight ?? (style == .headline ? .medium : .regular)), size: Typeface.size(style), relativeTo: style)
    }
}

/// Numerals made of dots. Kept for the two numbers that matter most: the running timer and the weekly score.
struct DotNumber: View {
    var text: String

    private static let glyphs: [Character: [String]] = [
        "0": [".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
        "1": ["..#..", ".##..", "..#..", "..#..", "..#..", "..#..", ".###."],
        "2": [".###.", "#...#", "....#", "...#.", "..#..", ".#...", "#####"],
        "3": [".###.", "#...#", "....#", "..##.", "....#", "#...#", ".###."],
        "4": ["#...#", "#...#", "#...#", "#####", "....#", "....#", "....#"],
        "5": ["#####", "#....", "####.", "....#", "....#", "#...#", ".###."],
        "6": [".###.", "#....", "#....", "####.", "#...#", "#...#", ".###."],
        "7": ["#####", "....#", "...#.", "...#.", "..#..", "..#..", "..#.."],
        "8": [".###.", "#...#", "#...#", ".###.", "#...#", "#...#", ".###."],
        "9": [".###.", "#...#", "#...#", ".####", "....#", "....#", ".###."],
        ":": [".", ".", "#", ".", "#", ".", "."],
    ]

    private var shapes: [[String]] { text.compactMap { Self.glyphs[$0] } }
    private var columns: Int { shapes.reduce(0) { $0 + ($1.first?.count ?? 0) } + max(0, shapes.count - 1) * 2 }

    var body: some View {
        let shapes = shapes
        let columns = max(1, columns)
        Canvas { context, size in
            let step = min(size.width / CGFloat(columns), size.height / 7)
            let dot = step * 0.8
            var x = (size.width - step * CGFloat(columns)) / 2
            let y = (size.height - step * 7) / 2
            for shape in shapes {
                for (row, line) in shape.enumerated() {
                    for (column, cell) in line.enumerated() where cell == "#" {
                        let rect = CGRect(x: x + CGFloat(column) * step + (step - dot) / 2,
                                          y: y + CGFloat(row) * step + (step - dot) / 2, width: dot, height: dot)
                        context.fill(Path(ellipseIn: rect), with: .foreground)
                    }
                }
                x += CGFloat((shape.first?.count ?? 0) + 2) * step
            }
        }
        .aspectRatio(CGFloat(columns) / 7, contentMode: .fit)
        .accessibilityElement()
        .accessibilityLabel(text)
    }
}
