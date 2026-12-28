import SwiftUI

struct ForecastView: View {
    @Environment(AppStore.self) private var store
    var forecast: StoolForecast

    var body: some View {
        Page {
            Card {
                VStack(spacing: 14) {
                    StoolArt(form: forecast.form, color: forecast.colors.first?.color ?? .brown).frame(height: 130)
                    Text(forecast.headline).font(.app(.title2))
                    ScaleBar(low: forecast.low, high: forecast.high, value: forecast.expected)
                    Text("Confidence: \(forecast.confidence.rawValue.lowercased()). It grows as you log more meals and movements.")
                        .font(.app(.footnote)).foregroundStyle(.muted).multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
            }

            SectionTitle(text: "What's shaping it")
            Card {
                if forecast.drivers.isEmpty {
                    Text("Nothing you logged is pulling it firmer or looser right now, so this is based on your usual.")
                        .font(.app(.subheadline)).foregroundStyle(.muted)
                } else {
                    VStack(spacing: 14) {
                        ForEach(forecast.drivers.prefix(6)) { driver in
                            HStack {
                                Text(driver.text).font(.app(.subheadline))
                                Spacer()
                                Label(driver.effect > 0 ? "Softer" : "Firmer", systemImage: driver.effect > 0 ? "arrow.right" : "arrow.left")
                                    .font(.app(.subheadline)).foregroundStyle(.muted)
                            }
                        }
                    }
                }
            }

            SectionTitle(text: "Color")
            Card {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(forecast.colors) { guess in
                        HStack(spacing: 12) {
                            Circle().fill(guess.color.swatch).frame(width: 28, height: 28)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(guess.color.title) · \(guess.likelihood.rawValue.lowercased())").font(.app(.subheadline, .medium))
                                Text(guess.reason).font(.app(.footnote)).foregroundStyle(.muted)
                            }
                        }
                    }
                    if forecast.colors.contains(where: { $0.color == .red || $0.color == .black }) {
                        Text("Food and medicine can explain red or black, but so can bleeding. If you aren't sure, contact a doctor.")
                            .font(.app(.footnote)).foregroundStyle(Theme.bad)
                    }
                }
            }

            SectionTitle(text: "What may come out whole")
            Card {
                if forecast.residues.isEmpty {
                    Text("Nothing you logged is likely to be visible in the next one.")
                        .font(.app(.subheadline)).foregroundStyle(.muted)
                } else {
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(forecast.residues) { guess in
                            VStack(alignment: .leading, spacing: 3) {
                                Text("\(guess.residue.title) · \(guess.likelihood.rawValue.lowercased())").font(.app(.subheadline, .medium))
                                Text(guess.reason).font(.app(.footnote)).foregroundStyle(.muted)
                                Text(guess.residue.why).font(.app(.footnote)).foregroundStyle(.muted)
                            }
                        }
                    }
                }
            }

            SectionTitle(text: "How this works")
            Card {
                VStack(alignment: .leading, spacing: 14) {
                    Text(transitText).font(.app(.subheadline))
                    Text("The size of each food's effect is a cautious setting in the app, not a clinical measurement. Your own logs count for more over time.")
                        .font(.app(.subheadline)).foregroundStyle(.muted)
                    SourceLinks(ids: ["transit", "bristol", "undigested", "color"])
                }
            }
        }
        .navigationTitle("Forecast")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var transitText: String {
        let hours = Int(forecast.transitHours.rounded())
        return forecast.transitIsPersonal
            ? "Your own food takes about \(hours) hours to come through, based on the foods you spotted."
            : "Food takes about \(hours) hours to come through on average. Log corn or seeds and mark when you see them, and Motil will learn your own time."
    }
}

/// The 1 to 7 scale with the typical range shaded.
struct ScaleBar: View {
    var low: Double
    var high: Double
    var value: Double

    var body: some View {
        VStack(spacing: 6) {
            GeometryReader { geo in
                let x = { (v: Double) -> CGFloat in geo.size.width * CGFloat((v - 1) / 6) }
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.track).frame(height: 8)
                    Capsule().fill(LinearGradient(colors: Spectrum.sea, startPoint: .leading, endPoint: .trailing)).frame(width: max(8, x(high) - x(low)), height: 8).offset(x: x(low))
                    Circle().fill(Theme.accent).frame(width: 18, height: 18)
                        .overlay(Circle().strokeBorder(Theme.card, lineWidth: 2))
                        .offset(x: min(geo.size.width - 18, max(0, x(value) - 9)))
                }
                .frame(maxHeight: .infinity)
            }
            .frame(height: 20)
            HStack {
                Text("Solid")
                Spacer()
                Text("Typical")
                Spacer()
                Text("Liquid")
            }
            .font(.app(.caption))
            .foregroundStyle(.muted)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Expected type \(Int(value.rounded())), range \(Int(low.rounded())) to \(Int(high.rounded()))")
    }
}
