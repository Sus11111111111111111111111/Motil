import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255, opacity: 1)
    }
}

/// Colors and shapes, taken from the design file. It is a light design, so the app always uses the light appearance.
enum Theme {
    static let canvas = Color(hex: 0xEFF1F6)
    static let card = Color(hex: 0xFFFFFF)
    /// Tiles inside a white panel.
    static let tile = Color(hex: 0xF8F9FC)
    /// Buttons and fields that sit on a panel.
    static let raised = Color(hex: 0xF3F4F8)
    static let track = Color(hex: 0xE9ECF2)
    static let hairline = Color(hex: 0x171A21).opacity(0.06)

    static let ink = Color(hex: 0x171A21)
    static let muted = Color(hex: 0x666F7E)
    /// For units and minor labels.
    static let faint = Color(hex: 0x828A9A)

    static let coral = Color(hex: 0xE67B62)
    static let sky = Color(hex: 0x35A4C8)
    static let mint = Color(hex: 0x8BE2C9)

    static let accent = ink
    static let blue = Color(hex: 0x1F7FA3)
    static let violet = Color(hex: 0x6F63B8)

    // Status colors. Always paired with an icon or a label.
    static let good = Color(hex: 0x1A8059)
    static let warn = Color(hex: 0xA8520F)
    static let bad = Color(hex: 0xC2412D)
    static let goodFill = Color(hex: 0xE1F4EB)
    static let warnFill = Color(hex: 0xFCEBD9)
    static let badFill = Color(hex: 0xFDE8E2)
    /// The typical range behind a chart.
    static let band = Color(hex: 0xE3F5F0)

    static let corner: CGFloat = 30
    static let gap: CGFloat = 14
}

/// Quieter text. Gray on panels, and a tint of white on a color wash.
struct MutedStyle: ShapeStyle {
    func resolve(in environment: EnvironmentValues) -> Color {
        environment.washInk?.opacity(0.92) ?? Theme.muted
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

extension StoolColor {
    var swatch: Color {
        switch self {
        case .brown: return Color(hex: 0x8A5A34)
        case .darkBrown: return Color(hex: 0x5A3820)
        case .green: return Color(hex: 0x5E7A32)
        case .yellow: return Color(hex: 0xD3A62B)
        case .orange: return Color(hex: 0xC8702A)
        case .red: return Color(hex: 0xA83232)
        case .black: return Color(hex: 0x24201E)
        case .pale: return Color(hex: 0xD5C9B1)
        }
    }
}

extension StrainEstimate.Level {
    var tone: Badge.Tone {
        switch self {
        case .low: return .good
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
