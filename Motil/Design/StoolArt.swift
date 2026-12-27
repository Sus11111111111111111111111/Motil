import SwiftUI

/// A clean, abstract drawing for each Bristol type, tinted with the chosen color.
struct StoolArt: View {
    var form: StoolForm
    var color: StoolColor = .brown

    var body: some View {
        Canvas { context, size in
            // Drawn on a 200 x 120 board, scaled to fit.
            let scale = min(size.width / 200, size.height / 120)
            context.translateBy(x: (size.width - 200 * scale) / 2, y: (size.height - 120 * scale) / 2)
            context.scaleBy(x: scale, y: scale)
            draw(in: &context)
        }
        .accessibilityElement()
        .accessibilityLabel("Type \(form.rawValue), \(form.title), \(color.title)")
    }

    private func draw(in context: inout GraphicsContext) {
        let fill = GraphicsContext.Shading.color(color.swatch)
        let shine = GraphicsContext.Shading.color(.white.opacity(0.16))
        let shade = GraphicsContext.Shading.color(.black.opacity(0.22))

        func blob(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, glossy: Bool = true) {
            context.fill(Path(ellipseIn: CGRect(x: x - w / 2, y: y - h / 2, width: w, height: h)), with: fill)
            if glossy {
                context.fill(Path(ellipseIn: CGRect(x: x - w * 0.28, y: y - h * 0.34, width: w * 0.34, height: h * 0.22)), with: shine)
            }
        }
        func log(_ rect: CGRect) {
            context.fill(Path(roundedRect: rect, cornerRadius: rect.height / 2), with: fill)
        }

        switch form {
        case .hardLumps:
            blob(52, 46, 30, 28); blob(94, 36, 26, 25); blob(138, 48, 32, 30)
            blob(70, 82, 28, 26); blob(112, 78, 34, 31); blob(154, 86, 24, 23)
        case .lumpy:
            for (x, r) in [(48, 38), (72, 46), (98, 42), (124, 48), (150, 38)] as [(CGFloat, CGFloat)] { blob(x, 60, r, r) }
        case .cracked:
            log(CGRect(x: 30, y: 40, width: 140, height: 40))
            for x in [58, 84, 110, 136] as [CGFloat] {
                var crack = Path()
                crack.move(to: CGPoint(x: x, y: 42))
                crack.addLine(to: CGPoint(x: x + 5, y: 52))
                crack.addLine(to: CGPoint(x: x - 1, y: 62))
                context.stroke(crack, with: shade, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
            }
        case .smooth:
            var curve = Path()
            curve.move(to: CGPoint(x: 38, y: 74))
            curve.addCurve(to: CGPoint(x: 162, y: 48), control1: CGPoint(x: 80, y: 20), control2: CGPoint(x: 116, y: 104))
            context.stroke(curve, with: fill, style: StrokeStyle(lineWidth: 34, lineCap: .round))
            var light = Path()
            light.move(to: CGPoint(x: 44, y: 62))
            light.addCurve(to: CGPoint(x: 156, y: 41), control1: CGPoint(x: 82, y: 18), control2: CGPoint(x: 114, y: 92))
            context.stroke(light, with: shine, style: StrokeStyle(lineWidth: 5, lineCap: .round))
        case .softBlobs:
            blob(58, 48, 52, 36); blob(118, 40, 46, 32); blob(88, 82, 54, 36); blob(148, 78, 44, 32)
        case .mushy:
            for (x, y, w, h) in [(58, 58, 50, 30), (82, 46, 44, 28), (108, 62, 58, 34), (138, 50, 42, 28), (90, 78, 52, 26), (134, 76, 46, 24), (60, 78, 34, 20)] as [(CGFloat, CGFloat, CGFloat, CGFloat)] {
                blob(x, y, w, h, glossy: false)
            }
            for (x, y) in [(34, 70), (164, 62), (120, 34), (156, 92)] as [(CGFloat, CGFloat)] { blob(x, y, 9, 7, glossy: false) }
        case .liquid:
            context.opacity = 0.55
            blob(100, 64, 164, 66, glossy: false)
            context.opacity = 0.9
            blob(100, 64, 120, 42, glossy: false)
            context.opacity = 1
            context.fill(Path(ellipseIn: CGRect(x: 66, y: 50, width: 40, height: 9)), with: shine)
            blob(30, 34, 10, 9); blob(168, 32, 12, 11)
        }
    }
}
