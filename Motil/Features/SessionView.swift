import SwiftUI

struct SessionView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.colorScheme) private var scheme
    @State private var confirmCancel = false

    var body: some View {
        let profile = store.data.profile
        let start = store.data.activeSession?.start ?? Date()
        ZStack {
            TimelineView(.periodic(from: start, by: 1)) { timeline in
                let elapsed = max(0, timeline.date.timeIntervalSince(start))
                SessionFace(elapsed: elapsed, nudge: profile.nudgeMinutes, limit: profile.limitMinutes, dimmed: scheme == .dark)
            }
            VStack {
                HStack {
                    Button("Cancel") { confirmCancel = true }.buttonStyle(QuietButtonStyle(onAura: true))
                    Spacer()
                }
                Spacer()
                Button("I'm done") { store.finishSession() }
                    .buttonStyle(PrimaryButtonStyle(onAura: true))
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
    /// Darkens the wash in dark mode, for visits at night.
    var dimmed: Bool

    private enum Stage { case calm, wrapUp, over }
    private var stage: Stage {
        if elapsed >= Double(limit * 60) { return .over }
        return elapsed >= Double(nudge * 60) ? .wrapUp : .calm
    }

    private var aura: Aura {
        switch stage {
        case .calm: return .teal
        case .wrapUp: return .ember
        case .over: return .pink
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
            Ring(progress: elapsed / Double(max(1, limit) * 60), tint: Theme.lime, track: .white.opacity(0.22), lineWidth: 8) {
                VStack(spacing: 16) {
                    DotNumber(text: Format.clock(elapsed)).frame(maxWidth: 190, maxHeight: 66)
                    Text("of \(limit) min").font(.app(.headline))
                }
                .padding(24)
            }
            .frame(maxWidth: 280, maxHeight: 280)
            VStack(spacing: 8) {
                Text(title).font(.app(.title2, .medium))
                Text(message)
                    .font(.app(.body))
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 32)
            .frame(minHeight: 110, alignment: .top)
        }
        .foregroundStyle(.white)
        .padding(.bottom, 60)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            aura.gradient
                .overlay(Color.black.opacity(dimmed ? 0.45 : 0))
                .ignoresSafeArea()
                .animation(.easeInOut(duration: 0.8), value: stage)
        }
        .sensoryFeedback(.warning, trigger: stage)
        .accessibilityElement(children: .combine)
    }
}
