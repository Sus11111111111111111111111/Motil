import SwiftUI

struct SessionView: View {
    @Environment(AppStore.self) private var store
    @State private var confirmCancel = false

    var body: some View {
        let profile = store.data.profile
        let start = store.data.activeSession?.start ?? Date()
        ZStack {
            Color.black.ignoresSafeArea()
            TimelineView(.periodic(from: start, by: 1)) { timeline in
                let elapsed = max(0, timeline.date.timeIntervalSince(start))
                SessionFace(elapsed: elapsed, nudge: profile.nudgeMinutes, limit: profile.limitMinutes)
            }
            VStack {
                HStack {
                    Button("Cancel") { confirmCancel = true }
                        .foregroundStyle(.white.opacity(0.7))
                        .frame(minHeight: 44)
                    Spacer()
                }
                Spacer()
                Button("I'm done") { store.finishSession() }
                    .buttonStyle(PrimaryButtonStyle())
            }
            .padding(24)
        }
        .environment(\.colorScheme, .dark)
        .confirmationDialog("Cancel this session?", isPresented: $confirmCancel, titleVisibility: .visible) {
            Button("Cancel session", role: .destructive) { store.cancelSession() }
            Button("Keep going", role: .cancel) {}
        } message: {
            Text("Nothing will be saved.")
        }
    }
}

private struct SessionFace: View {
    var elapsed: TimeInterval
    var nudge: Int
    var limit: Int

    private enum Stage { case calm, wrapUp, over }
    private var stage: Stage {
        if elapsed >= Double(limit * 60) { return .over }
        return elapsed >= Double(nudge * 60) ? .wrapUp : .calm
    }

    private var tint: Color {
        switch stage {
        case .calm: return Theme.accent
        case .wrapUp: return Theme.warn
        case .over: return Theme.bad
        }
    }

    private var title: String {
        switch stage {
        case .calm: return "Relax and breathe"
        case .wrapUp: return "Start wrapping up"
        case .over: return "Time to get up"
        }
    }

    private var message: String {
        switch stage {
        case .calm: return "Feet flat or raised. Lean forward a little. No need to push."
        case .wrapUp: return "If nothing is happening, stand up and try again later."
        case .over: return "Long sits put pressure on the veins around the anus. You can always come back."
        }
    }

    var body: some View {
        VStack(spacing: 36) {
            Ring(progress: elapsed / Double(max(1, limit) * 60), tint: tint, lineWidth: 12) {
                VStack(spacing: 4) {
                    Text(Format.clock(elapsed))
                        .font(.system(size: 64, weight: .thin))
                        .monospacedDigit()
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                    Text("of \(limit) min").font(.subheadline).foregroundStyle(.secondary)
                }
                .padding(24)
            }
            .frame(maxWidth: 270, maxHeight: 270)
            VStack(spacing: 8) {
                Text(title).font(.title2.weight(.semibold))
                Text(message)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 32)
            .frame(minHeight: 110, alignment: .top)
        }
        .foregroundStyle(.white)
        .padding(.bottom, 60)
        .sensoryFeedback(.warning, trigger: stage)
        .accessibilityElement(children: .combine)
    }
}
