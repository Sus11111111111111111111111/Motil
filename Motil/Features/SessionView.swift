import SwiftUI

struct SessionView: View {
    @Environment(AppStore.self) private var store
    @State private var confirmCancel = false

    var body: some View {
        let profile = store.data.profile
        let start = store.data.activeSession?.start ?? Date()
        ZStack {
            TimelineView(.periodic(from: start, by: 1)) { timeline in
                let elapsed = max(0, timeline.date.timeIntervalSince(start))
                SessionFace(elapsed: elapsed, nudge: profile.nudgeMinutes, limit: profile.limitMinutes)
            }
            VStack {
                HStack {
                    Button(tr("Cancel")) { confirmCancel = true }.buttonStyle(QuietButtonStyle(onWash: true))
                    Spacer()
                }
                Spacer()
                Button(tr("I'm done")) { store.finishSession() }
                    .buttonStyle(PrimaryButtonStyle(onWash: true))
            }
            .padding(24)
        }
        .dialog(tr("Cancel this session?"), isPresented: $confirmCancel, message: tr("Nothing will be saved."), cancel: tr("Keep going"), actions: [
            DialogAction(title: tr("Cancel session"), destructive: true) { store.cancelSession() },
        ])
    }
}

private struct SessionFace: View {
    var elapsed: TimeInterval
    var nudge: Int
    var limit: Int
    @Environment(\.layout) private var layout

    private enum Stage { case calm, wrapUp, over }
    private var stage: Stage {
        if elapsed >= Double(limit * 60) { return .over }
        return elapsed >= Double(nudge * 60) ? .wrapUp : .calm
    }

    /// How much of the coral glow has risen. It says "time is passing" without a single number.
    private var heat: Double { min(1, elapsed / Double(max(1, limit) * 60)) }

    private var title: String {
        switch stage {
        case .calm: return tr("Relax and breathe")
        case .wrapUp: return tr("Start wrapping up")
        case .over: return tr("Time to get up")
        }
    }

    private var message: String {
        switch stage {
        case .calm: return tr("Feet flat or raised. Lean forward a little. No need to push.")
        case .wrapUp: return tr("If nothing is happening, stand up and try again later.")
        case .over: return tr("Long sits put pressure on the veins around the anus. You can always come back.")
        }
    }

    var body: some View {
        VStack(spacing: 34) {
            SessionDial(progress: heat, nudge: Double(nudge) / Double(max(1, limit)), time: Format.clock(elapsed), limit: limit)
                .frame(maxWidth: layout == .phone ? 310 : 440, maxHeight: layout == .phone ? 310 : 440)
            VStack(spacing: 8) {
                Text(title).font(.app(.title))
                Text(message).font(.app(.body)).multilineTextAlignment(.center)
            }
            .padding(.horizontal, 32)
            .frame(minHeight: 120, alignment: .top)
        }
        .foregroundStyle(.white)
        .padding(.bottom, 40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            GeometryReader { geo in
                ZStack {
                    LinearGradient(colors: [Color(hex: 0x1D3236), Color(hex: 0x2F4A4E), Color(hex: 0x46606A)], startPoint: .top, endPoint: .bottom)
                    Ellipse()
                        .fill(EllipticalGradient(colors: [Color(hex: 0xE2725B).opacity(0.9), Color(hex: 0xE2725B).opacity(0.35), Color(hex: 0xE2725B).opacity(0)],
                                                 center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5))
                        .frame(width: geo.size.width * (1.1 + heat * 1.3), height: geo.size.height * (0.35 + heat * 0.95))
                        .position(x: geo.size.width / 2, y: geo.size.height * (1.02 - heat * 0.42))
                        .opacity(0.35 + heat * 0.65)
                    ForEach(0..<9, id: \.self) { i in
                        RoundedRectangle(cornerRadius: 90, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.10 - Double(i) * 0.009), lineWidth: 0.8)
                            .padding(.horizontal, CGFloat(i) * geo.size.width * 0.042 - 30)
                            .padding(.vertical, CGFloat(i) * 34)
                    }
                    Grain().opacity(0.5)
                }
            }
            .ignoresSafeArea()
        }
        .sensoryFeedback(.warning, trigger: stage)
        .accessibilityElement(children: .combine)
    }
}

/// A full-circle version of the dial, with a dotted ring and a mark where the first nudge comes.
private struct SessionDial: View {
    var progress: Double
    var nudge: Double
    var time: String
    var limit: Int
    @Environment(\.layout) private var layout

    var body: some View {
        ZStack {
            Canvas { context, size in
                let c = CGPoint(x: size.width / 2, y: size.height / 2)
                let r = min(size.width, size.height) / 2
                func at(_ fraction: Double, _ radius: CGFloat) -> CGPoint {
                    let a = fraction * 2 * Double.pi - Double.pi / 2
                    return CGPoint(x: c.x + CGFloat(cos(a)) * radius, y: c.y + CGFloat(sin(a)) * radius)
                }
                func dot(_ p: CGPoint, _ radius: CGFloat, _ opacity: Double) {
                    context.fill(Path(ellipseIn: CGRect(x: p.x - radius, y: p.y - radius, width: radius * 2, height: radius * 2)), with: .color(.white.opacity(opacity)))
                }
                for i in 0..<72 { dot(at(Double(i) / 72, r - 3), 1.2, 0.42) }
                context.stroke(Path(ellipseIn: CGRect(x: c.x - r + 18, y: c.y - r + 18, width: (r - 18) * 2, height: (r - 18) * 2)), with: .color(.white.opacity(0.3)), lineWidth: 1.2)
                var arc = Path()
                arc.addArc(center: c, radius: r - 18, startAngle: Angle.degrees(-90), endAngle: Angle.degrees(-90 + 360 * max(0.002, progress)), clockwise: false)
                context.stroke(arc, with: .color(.white), style: StrokeStyle(lineWidth: 3.6, lineCap: .round))
                var tick = Path()
                tick.move(to: at(nudge, r - 26))
                tick.addLine(to: at(nudge, r - 8))
                context.stroke(tick, with: .color(Color(hex: 0xFFDAB9)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                dot(at(progress, r - 18), 12, 0.22)
                dot(at(progress, r - 18), 6.5, 1)
            }
            VStack(spacing: 4) {
                Text(tr("ON THE TOILET")).font(.mono(11)).tracking(Typeface.tracking(1.2))
                Text(time).font(.numeral(layout == .phone ? 76 : 108)).monospacedDigit().tracking(Typeface.tracking(-2)).lineLimit(1).minimumScaleFactor(0.5)
                Text(tr("of \(limit) min")).font(.mono(12, medium: true))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5)
                    .background(.white.opacity(0.2), in: Capsule())
            }
            .padding(.horizontal, 44)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}
