import SwiftUI

/// The three typefaces of the design: Outfit for titles and numbers, Manrope for reading, Geist Mono for small labels.
/// Arabic is set in IBM Plex Sans Arabic throughout, because none of the three has Arabic letters.
/// All of them scale with the person's text size setting.
enum Typeface {
    static func arabic(_ weight: Font.Weight) -> String {
        switch weight {
        case .ultraLight, .thin, .light: return "IBMPlexSansArabic-Light"
        case .medium: return "IBMPlexSansArabic-Medium"
        case .semibold, .bold, .heavy, .black: return "IBMPlexSansArabic-SemiBold"
        default: return "IBMPlexSansArabic-Regular"
        }
    }

    /// Arabic letters join up, so they can't be spaced out or squeezed.
    static func tracking(_ value: CGFloat) -> CGFloat { Language.isArabic ? 0 : value }

    static func outfit(_ weight: Font.Weight) -> String {
        if Language.isArabic { return arabic(weight) }
        switch weight {
        case .ultraLight, .thin, .light: return "Outfit-Light"
        case .medium, .semibold, .bold, .heavy, .black: return "Outfit-Medium"
        default: return "Outfit-Regular"
        }
    }

    static func manrope(_ weight: Font.Weight) -> String {
        if Language.isArabic { return arabic(weight) }
        switch weight {
        case .medium: return "Manrope-Medium"
        case .semibold, .bold, .heavy, .black: return "Manrope-SemiBold"
        default: return "Manrope-Regular"
        }
    }

    static func size(_ style: Font.TextStyle) -> CGFloat {
        switch style {
        case .largeTitle: return 40
        case .title: return 30
        case .title2: return 24
        case .title3: return 21
        case .headline: return 18
        case .callout, .subheadline: return 15
        case .footnote: return 13
        case .caption: return 12
        case .caption2: return 11
        default: return 16
        }
    }

    static func isDisplay(_ style: Font.TextStyle) -> Bool {
        switch style {
        case .largeTitle, .title, .title2, .title3, .headline: return true
        default: return false
        }
    }
}

extension Font {
    static func app(_ style: Font.TextStyle, _ weight: Font.Weight? = nil) -> Font {
        if Typeface.isDisplay(style) {
            return .custom(Typeface.outfit(weight ?? (style == .headline ? .medium : .regular)), size: Typeface.size(style), relativeTo: style)
        }
        return .custom(Typeface.manrope(weight ?? .regular), size: Typeface.size(style), relativeTo: style)
    }

    /// Small technical labels.
    static func mono(_ size: CGFloat = 11, medium: Bool = false) -> Font {
        .custom(Language.isArabic ? Typeface.arabic(medium ? .medium : .regular) : (medium ? "GeistMono-Medium" : "GeistMono-Regular"), size: size, relativeTo: .caption2)
    }

    /// Numerals. Sizes come straight from the design.
    static func numeral(_ size: CGFloat, light: Bool = false) -> Font {
        .custom(Typeface.outfit(light ? .light : .regular), size: size, relativeTo: .title)
    }
}

/// A small spaced-out label in capitals.
struct MonoLabel: View {
    var text: String
    var color: Color = Theme.muted

    var body: some View {
        Text(text.uppercased())
            .font(.mono(11))
            .tracking(Typeface.tracking(1))
            .foregroundStyle(color)
            .accessibilityLabel(text)
    }
}
