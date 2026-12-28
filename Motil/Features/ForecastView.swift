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
                    Text(tr("Confidence: \(forecast.confidence.title.lowercased()). It grows as you log more meals and movements."))
                        .font(.app(.footnote)).foregroundStyle(.muted).multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
            }

            SectionTitle(text: tr("What's shaping it"))
            Card {
                if forecast.drivers.isEmpty {
                    Text(tr("Nothing you logged is pulling it firmer or looser right now, so this is based on your usual."))
                        .font(.app(.subheadline)).foregroundStyle(.muted)
                } else {
                    VStack(spacing: 14) {
                        ForEach(forecast.drivers.prefix(6)) { driver in
                            HStack {
                                Text(driver.text).font(.app(.subheadline))
                                Spacer()
                                IconText(driver.effect > 0 ? tr("Softer") : tr("Firmer"), icon: driver.effect > 0 ? "arrow-right" : "arrow-left", size: 14)
                                    .font(.app(.subheadline)).foregroundStyle(.muted)
                            }
                        }
                    }
                }
            }

            SectionTitle(text: tr("Color"))
            Card {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(forecast.colors) { guess in
                        HStack(spacing: 12) {
                            Circle().fill(guess.color.swatch).frame(width: 28, height: 28)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(guess.color.title) · \(guess.likelihood.title.lowercased())").font(.app(.subheadline, .medium))
                                Text(guess.reason).font(.app(.footnote)).foregroundStyle(.muted)
                            }
                        }
                    }
                    if forecast.colors.contains(where: { $0.color == .red || $0.color == .black }) {
                        Text(tr("Food and medicine can explain red or black, but so can bleeding. If you aren't sure, contact a doctor."))
                            .font(.app(.footnote)).foregroundStyle(Theme.bad)
                    }
                }
            }

            SectionTitle(text: tr("What may come out whole"))
            Card {
                if forecast.residues.isEmpty {
                    Text(tr("Nothing you logged is likely to be visible in the next one."))
                        .font(.app(.subheadline)).foregroundStyle(.muted)
                } else {
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(forecast.residues) { guess in
                            VStack(alignment: .leading, spacing: 3) {
                                Text("\(guess.residue.title) · \(guess.likelihood.title.lowercased())").font(.app(.subheadline, .medium))
                                Text(guess.reason).font(.app(.footnote)).foregroundStyle(.muted)
                                Text(guess.residue.why).font(.app(.footnote)).foregroundStyle(.muted)
                            }
                        }
                    }
                }
            }

            SectionTitle(text: tr("How this works"))
            Card {
                VStack(alignment: .leading, spacing: 14) {
                    Text(transitText).font(.app(.subheadline))
                    Text(tr("The size of each food's effect is a cautious setting in the app, not a clinical measurement. Your own logs count for more over time."))
                        .font(.app(.subheadline)).foregroundStyle(.muted)
                    SourceLinks(ids: ["transit", "bristol", "undigested", "color"])
                }
            }
        }
        .screen(tr("Forecast"))
    }

    private var transitText: String {
        let hours = Int(forecast.transitHours.rounded())
        return forecast.transitIsPersonal
            ? tr("Your own food takes about \(hours) hours to come through, based on the foods you spotted.")
            : tr("Food takes about \(hours) hours to come through on average. Log corn or seeds and mark when you see them, and Motil will learn your own time.")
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
                Text(tr("Solid"))
                Spacer()
                Text(tr("Typical"))
                Spacer()
                Text(tr("Liquid"))
            }
            .font(.app(.caption))
            .foregroundStyle(.muted)
        }
        .scaleDirection()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(tr("Expected type \(Int(value.rounded())), range \(Int(low.rounded())) to \(Int(high.rounded()))"))
    }
}
