import SwiftUI

struct ResultView: View {
    @Environment(AppStore.self) private var store
    var logID: UUID

    var body: some View {
        NavigationStack {
            Page {
                if let log = store.data.stools.first(where: { $0.id == logID }) {
                    ForEach(AlertEngine.alerts(for: log, data: store.data)) { AlertCard(alert: $0) }
                    if log.passed { summary(log) }
                    StrainCard(log: log)
                    if log.passed, let expected = log.expectedForm { comparison(log, expected) }
                    streak
                }
            }
            .navigationTitle("Logged")
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) {
                Button("Done") { store.flow = nil }
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.horizontal, 24)
                    .padding(.vertical, 10)
                    .background(.bar)
            }
        }
    }

    private func summary(_ log: StoolLog) -> some View {
        Card {
            HStack(spacing: 16) {
                StoolArt(form: log.form, color: log.color).frame(width: 110, height: 80)
                VStack(alignment: .leading, spacing: 4) {
                    Text(log.form.title).font(.headline)
                    Text(log.form.meaning).font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
    }

    private func comparison(_ log: StoolLog, _ expected: Double) -> some View {
        let guess = StoolForm.nearest(to: expected)
        let close = abs(Double(log.form.rawValue) - expected) <= 1
        return Card {
            VStack(alignment: .leading, spacing: 8) {
                Text(close ? "As expected" : "A surprise").font(.headline)
                Text(close
                     ? "Your food pointed to type \(guess.rawValue), and you logged type \(log.form.rawValue)."
                     : "Your food pointed to type \(guess.rawValue), but you logged type \(log.form.rawValue). Stress, sleep, medicine or a bug can all do that.")
                    .font(.subheadline).foregroundStyle(.secondary)
                ForEach(log.residues) { residue in
                    Divider()
                    Text(residue.title).font(.subheadline.weight(.semibold))
                    Text(residue.why).font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
    }

    private var streak: some View {
        let streak = store.streak
        return Card {
            HStack(spacing: 14) {
                Image(systemName: "flame.fill").font(.title2).foregroundStyle(Theme.warn)
                VStack(alignment: .leading, spacing: 2) {
                    Text(streak.current == 1 ? "1-day streak" : "\(streak.current)-day streak").font(.headline)
                    if let next = streak.next {
                        Text("\(next - streak.current) to go until \(next) days").font(.subheadline).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}

struct StrainCard: View {
    @Environment(AppStore.self) private var store
    var log: StoolLog

    var body: some View {
        let estimate = StrainEstimator.estimate(log)
        Card {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("Strain estimate").font(.headline)
                    Spacer()
                    Label(estimate.level.rawValue, systemImage: estimate.level.symbol)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(estimate.level.tint)
                }
                BigNumber(value: "\(estimate.score)", unit: "of 100")
                ForEach(estimate.parts) { part in
                    VStack(spacing: 6) {
                        HStack {
                            Text(part.name)
                            Spacer()
                            Text(part.detail).foregroundStyle(.secondary)
                        }
                        .font(.subheadline)
                        Bar(progress: part.value, tint: Theme.accent)
                    }
                    .accessibilityElement(children: .combine)
                }
                if let note = StrainEstimator.discomfortNote(log) {
                    Text(note).font(.subheadline)
                }
                Text(footnote(estimate)).font(.footnote).foregroundStyle(.secondary)
            }
        }
    }

    private func footnote(_ estimate: StrainEstimate) -> String {
        if estimate.usedHeartRate {
            return "An estimate from how it felt, stool form, time and heart rate. No watch can measure pushing directly."
        }
        if store.data.profile.healthOn && log.duration != nil {
            return "No usable heart rate yet for this session. Apple Watch checks only every few minutes at rest, and readings can arrive late."
        }
        let base = "An estimate from how it felt, stool form and time."
        return HealthService.isAllowedBySigning ? base + " Connect Apple Health in Settings to add heart rate." : base
    }
}
