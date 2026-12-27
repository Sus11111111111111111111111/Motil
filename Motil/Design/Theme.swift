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
    static let canvas = Color(light: 0xF3F5F7, dark: 0x0B0D10)
    static let card = Color(light: 0xFFFFFF, dark: 0x171A1F)
    static let track = Color(light: 0xE7EBEF, dark: 0x272C33)
    static let hairline = Color(light: 0xE3E7EB, dark: 0x2A2F36)

    static let accent = Color(light: 0x0B7A75, dark: 0x3CC2B8)
    static let onAccent = Color(light: 0xFFFFFF, dark: 0x06201E)
    static let blue = Color(light: 0x2F6FDE, dark: 0x6C9DF5)
    static let violet = Color(light: 0x7A56D8, dark: 0xA48BF0)

    // Status colors. Always paired with an icon or a label.
    static let good = Color(light: 0x1B8A5A, dark: 0x45C98C)
    static let warn = Color(light: 0xB86A00, dark: 0xF2AE49)
    static let bad = Color(light: 0xC9333A, dark: 0xFF7A7D)

    static let corner: CGFloat = 22
    static let gap: CGFloat = 14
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
    var tint: Color {
        switch self {
        case .low: return Theme.good
        case .moderate: return Theme.warn
        case .high: return Theme.bad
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
    var tint: Color {
        switch self {
        case .advice: return Theme.warn
        case .urgent, .emergency: return Theme.bad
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
