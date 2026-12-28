import SwiftUI

/// A soft clay model of each Bristol type, tinted with the chosen color. Kept clean and simple on purpose.
struct StoolArt: View {
    var form: StoolForm
    var color: StoolColor = .brown

    var body: some View {
        Image("Stool\(form.rawValue)")
            .resizable()
            .scaledToFit()
            .colorMultiply(color.clay)
            .shadow(color: Theme.ink.opacity(0.14), radius: 10, y: 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityElement()
            .accessibilityLabel("\(tr("Type \(form.rawValue)")), \(form.title), \(color.title)")
    }
}

extension StoolColor {
    /// A gentler version of the color, for the clay models. The color picker shows the true one.
    var clay: Color {
        switch self {
        case .brown: return Color(hex: 0xDDB08C)
        case .darkBrown: return Color(hex: 0xAE8468)
        case .green: return Color(hex: 0xAFC287)
        case .yellow: return Color(hex: 0xEFD58C)
        case .orange: return Color(hex: 0xEFB07A)
        case .red: return Color(hex: 0xD98679)
        case .black: return Color(hex: 0x6A6970)
        case .pale: return Color(hex: 0xF0E8DA)
        }
    }
}
