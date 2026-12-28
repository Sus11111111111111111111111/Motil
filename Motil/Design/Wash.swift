import SwiftUI

/// The mesh-gradient surfaces of the design: a three-stop gradient, a few blurred color clouds, a little film grain
/// and a soft light along the top edge. Every number comes from the design file, on the size it was drawn at.
struct Wash {
    struct Cloud {
        var color: UInt32
        var opacity: Double
        var frame: CGRect
        var blur: CGFloat = 20
    }

    var size: CGSize
    var stops: [(color: UInt32, at: CGFloat)]
    var clouds: [Cloud]

    private static let tile = CGSize(width: 170, height: 187)
    private static func cloud(_ color: UInt32, _ opacity: Double, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, blur: CGFloat = 20) -> Cloud {
        Cloud(color: color, opacity: opacity, frame: CGRect(x: x, y: y, width: w, height: h), blur: blur)
    }

    static let rose = Wash(size: tile, stops: [(0xB45572, 0), (0xD27E9B, 0.45), (0xC78FAB, 0.86)], clouds: [
        cloud(0xE8A7BE, 0.78, -14, 6, 168, 138), cloud(0xD8C8DC, 0.70, 86, 104, 126, 108), cloud(0xAD526E, 0.52, -28, -36, 136, 106)])
    static let periwinkle = Wash(size: tile, stops: [(0x5F7DC0, 0), (0x83ACDD, 0.47), (0x9DB4E0, 0.86)], clouds: [
        cloud(0xB8DCF5, 0.82, 44, 76, 158, 134), cloud(0xE6E6FA, 0.60, -20, 106, 140, 116), cloud(0x5C79BE, 0.58, -26, -32, 148, 122)])
    static let aqua = Wash(size: tile, stops: [(0x4C9DC0, 0), (0x62C1C8, 0.47), (0x77CFB8, 0.86)], clouds: [
        cloud(0xB4F7E6, 0.78, 42, 86, 160, 136), cloud(0x8CE3E5, 0.70, -20, 22, 158, 132), cloud(0x4997BC, 0.56, -26, -34, 148, 120)])
    static let coral = Wash(size: tile, stops: [(0x8A5B4E, 0), (0xDC8871, 0.43), (0xEBA98C, 0.86)], clouds: [
        cloud(0x7B5044, 0.56, -25, -41, 150, 112), cloud(0xE88F77, 0.84, 7, 21, 160, 132), cloud(0xFFDAB9, 0.78, 55, 101, 152, 128)])
    static let lagoon = Wash(size: tile, stops: [(0x5C7DBD, 0), (0x66A9C8, 0.45), (0x8CD3B6, 0.86)], clouds: [
        cloud(0xB8EDD4, 0.80, 53, 95, 158, 134), cloud(0x85C8DD, 0.72, -21, 15, 158, 132), cloud(0x5C7CBE, 0.56, -25, -35, 148, 118)])
    static let slate = Wash(size: CGSize(width: 404, height: 256), stops: [(0x2F4F4F, 0), (0x6D858C, 0.49), (0xA3B2C0, 0.88)], clouds: [
        cloud(0x2F4F4F, 0.82, -41, -45, 240, 170), cloud(0xA9A9A9, 0.45, 9, 95, 210, 150), cloud(0xE6E6FA, 0.50, 245, 115, 200, 160),
        cloud(0xE2725B, 0.88, 115, 55, 184, 146), cloud(0xFFDAB9, 0.45, 149, 81, 116, 96, blur: 16)])
}

struct WashSurface: View {
    var wash: Wash
    var radius: CGFloat = 28

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        WashFill(wash: wash)
            .clipShape(shape)
            .overlay {
                // The light that catches the top edge.
                shape.stroke(Color.white.opacity(0.55), lineWidth: 3)
                    .blur(radius: 1.6)
                    .offset(y: 1.4)
                    .clipShape(shape)
            }
            .accessibilityHidden(true)
    }
}

/// The wash without its rounded shape, for full screens.
struct WashFill: View {
    var wash: Wash

    var body: some View {
        GeometryReader { geo in
            let x = geo.size.width / wash.size.width
            let y = geo.size.height / wash.size.height
            let blur = min(3, max(1, min(x, y)))
            ZStack(alignment: .topLeading) {
                LinearGradient(stops: wash.stops.map { Gradient.Stop(color: Color(hex: $0.color), location: $0.at) },
                               startPoint: UnitPoint(x: 0.40, y: 0), endPoint: UnitPoint(x: 0.60, y: 1))
                ForEach(wash.clouds.indices, id: \.self) { index in
                    let cloud = wash.clouds[index]
                    let color = Color(hex: cloud.color)
                    Ellipse()
                        .fill(EllipticalGradient(stops: [
                            Gradient.Stop(color: color.opacity(cloud.opacity), location: 0),
                            Gradient.Stop(color: color.opacity(cloud.opacity * 0.42), location: 0.55),
                            Gradient.Stop(color: color.opacity(0), location: 1),
                        ], center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5))
                        .frame(width: cloud.frame.width * x, height: cloud.frame.height * y)
                        .blur(radius: cloud.blur * blur * 0.7)
                        .offset(x: cloud.frame.minX * x, y: cloud.frame.minY * y)
                }
                Grain().opacity(0.42)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
    }
}

struct Grain: View {
    var body: some View {
        Image("Grain").resizable(resizingMode: .tile).accessibilityHidden(true)
    }
}

/// The pale studio backdrop with etched contour lines.
struct Backdrop: View {
    var body: some View {
        ZStack(alignment: .topTrailing) {
            LinearGradient(colors: [Color(hex: 0xE6EAF2), Color(hex: 0xF2F3F7), Color(hex: 0xECEFF5)], startPoint: .topLeading, endPoint: .bottomTrailing)
            ZStack {
                ForEach(0..<6, id: \.self) { index in
                    let size = 520 - CGFloat(index) * 52
                    RoundedRectangle(cornerRadius: size * 0.35, style: .continuous)
                        .strokeBorder(index == 2 ? Theme.coral.opacity(0.16) : Theme.ink.opacity(0.045 - Double(index) * 0.004), lineWidth: 0.85)
                        .frame(width: size, height: size)
                }
            }
            .offset(x: 190, y: 40)
            Grain().opacity(0.16)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}
