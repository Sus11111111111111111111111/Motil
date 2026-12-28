import SwiftUI
import UIKit

extension Color {
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255,
                           green: CGFloat((hex >> 8) & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        })
    }
}

enum Theme {
    static let canvas = Color(light: 0xECEEF0, dark: 0x0E0F12)
    static let card = Color(light: 0xF7F8F9, dark: 0x1A1C20)
    /// Buttons and fields that sit on a card.
    static let raised = Color(light: 0xFFFFFF, dark: 0x2A2D33)
    static let track = Color(light: 0xDFE3E7, dark: 0x32363D)

    static let ink = Color(light: 0x1A1D21, dark: 0xF4F5F6)
    static let muted = Color(light: 0x656C78, dark: 0xA2A8B2)
    /// The near-black pill of the main action, and the text on it.
    static let action = Color(light: 0x16181C, dark: 0xF4F5F6)
    static let onAction = Color(light: 0xFFFFFF, dark: 0x16181C)

    /// The highlight. Always a fill with `onLime` text on it, never a text color.
    static let lime = Color(light: 0xDCF72B, dark: 0xDCF72B)
    static let onLime = Color(light: 0x1A1D21, dark: 0x1A1D21)

    /// The typical range behind a chart.
    static let band = Color(light: 0xEEF5BE, dark: 0x333A22)

    static let accent = Color(light: 0x23802E, dark: 0x6FD35F)
    static let blue = Color(light: 0x2F6FDE, dark: 0x6C9DF5)
    static let violet = Color(light: 0x7A56D8, dark: 0xA48BF0)

    // Status colors. Always paired with an icon or a label.
    static let good = accent
    static let warn = Color(light: 0xA8520F, dark: 0xF2AE49)
    static let bad = Color(light: 0xC4233F, dark: 0xFF7D8E)
    static let warnFill = Color(light: 0xFCEBD9, dark: 0x42331F)
    static let badFill = Color(light: 0xFDE3E7, dark: 0x45232B)

    static let corner: CGFloat = 30
    static let gap: CGFloat = 14
}

/// Quieter text. Gray on plain cards, and a tint of the text color on a color wash.
struct MutedStyle: ShapeStyle {
    func resolve(in environment: EnvironmentValues) -> Color {
        environment.washInk?.opacity(0.88) ?? Theme.muted
    }
}

extension ShapeStyle where Self == MutedStyle {
    static var muted: MutedStyle { MutedStyle() }
}

private struct WashInkKey: EnvironmentKey {
    static let defaultValue: Color? = nil
}

extension EnvironmentValues {
    var washInk: Color? {
        get { self[WashInkKey.self] }
        set { self[WashInkKey.self] = newValue }
    }
}

/// The soft color washes behind the most important card of a screen.
/// The design's own stops are paler. These are deepened so the text on them stays readable.
enum Aura {
    case teal, green, ember, pink, amber

    private var stops: [Gradient.Stop] {
        func stop(_ hex: UInt32, _ at: CGFloat) -> Gradient.Stop { .init(color: Color(light: hex, dark: hex), location: at) }
        switch self {
        case .teal: return [stop(0x8FB3C4, 0), stop(0x4A8494, 0.32), stop(0x2F6570, 0.85)]
        case .green: return [stop(0xE5B882, 0), stop(0x9DA962, 0.14), stop(0x5D9D48, 0.28), stop(0x479540, 0.42), stop(0x23802E, 0.8), stop(0x3A7F50, 1)]
        case .ember: return [stop(0xC08A72, 0), stop(0xC4623A, 0.22), stop(0xB4552B, 0.45), stop(0x5C758A, 0.85), stop(0x4F687D, 1)]
        case .pink: return [stop(0xE88AAA, 0), stop(0xD6477B, 0.22), stop(0xC92862, 0.55), stop(0xB51F55, 1)]
        case .amber: return [stop(0xC7CCCC, 0), stop(0xD6A66B, 0.38), stop(0xDBB829, 0.85)]
        }
    }

    /// The palest stop sits in the top trailing corner, away from the text.
    var gradient: LinearGradient { LinearGradient(stops: stops, startPoint: .topTrailing, endPoint: .bottomLeading) }

    var ink: Color { self == .amber ? Theme.onLime : .white }
}

extension StoolColor {
    var swatch: Color {
        switch self {
        case .brown: return Color(light: 0x8A5A34, dark: 0x9C6A41)
        case .darkBrown: return Color(light: 0x5A3820, dark: 0x6B452A)
        case .green: return Color(light: 0x5E7A32, dark: 0x6F8D3E)
        case .yellow: return Color(light: 0xD3A62B, dark: 0xD9AF3C)
        case .orange: return Color(light: 0xC8702A, dark: 0xD37E39)
        case .red: return Color(light: 0xA83232, dark: 0xBC4343)
        case .black: return Color(light: 0x24201E, dark: 0x3A3532)
        case .pale: return Color(light: 0xD5C9B1, dark: 0xDCD1BB)
        }
    }
}

extension StrainEstimate.Level {
    var tone: Badge.Tone {
        switch self {
        case .low: return .lime
        case .moderate: return .warn
        case .high: return .bad
        }
    }
    var symbol: String {
        switch self {
        case .low: return "checkmark.circle.fill"
        case .moderate: return "exclamationmark.circle.fill"
        case .high: return "exclamationmark.triangle.fill"
        }
    }
}

extension HealthAlert.Level {
    var tone: Badge.Tone {
        switch self {
        case .advice: return .warn
        case .urgent, .emergency: return .bad
        }
    }
    var symbol: String {
        switch self {
        case .advice: return "info.circle.fill"
        case .urgent: return "phone.circle.fill"
        case .emergency: return "exclamationmark.octagon.fill"
        }
    }
    var label: String {
        switch self {
        case .advice: return "Good to know"
        case .urgent: return "Contact a doctor"
        case .emergency: return "Emergency"
        }
    }
}
