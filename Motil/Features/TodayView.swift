import SwiftUI

struct TodayView: View {
    @Environment(AppStore.self) private var store
    @State private var showSettings = false
    var openCare: () -> Void
    var openFood: () -> Void

    var body: some View {
        NavigationStack {
            Page {
                ForEach(store.alerts) { alert in
                    AlertCard(alert: alert) { store.dismiss(alert) }
                }
                startCard
                ForecastCard(forecast: store.forecast())
                tiles
                if !store.data.activeConditions.isEmpty || !store.data.activeMedications.isEmpty {
                    CareSummaryCard(open: openCare)
                }
                ScoreCard(score: GutScore.compute(store.data))
                TipCard(tip: Tips.today(store.data))
            }
            .navigationTitle(greeting)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { StreakBadge(streak: store.streak) }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSettings = true } label: { Image(systemName: "person.crop.circle") }
                        .accessibilityLabel("Settings")
                }
            }
            .sheet(isPresented: $showSettings) { SettingsView() }
        }
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        let base = hour < 5 ? "Good night" : (hour < 12 ? "Good morning" : (hour < 18 ? "Good afternoon" : "Good evening"))
        let name = store.data.profile.name.trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? base : "\(base), \(name)"
    }

    private var startCard: some View {
        AuraCard(aura: .teal) {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Heading to the bathroom?").font(.app(.title2, .medium))
                    Text("Start the timer and put your phone down. We'll nudge you at \(store.data.profile.nudgeMinutes) minutes.")
                        .font(.app(.subheadline)).foregroundStyle(.muted)
                }
                Button { store.startSession() } label: { Label("Start timer", systemImage: "play.fill") }
                    .buttonStyle(PrimaryButtonStyle(onAura: true))
                HStack(spacing: 10) {
                    Button("Log without timer") { store.newManualLog() }.buttonStyle(QuietButtonStyle(onAura: true))
                    if !store.streak.loggedToday {
                        Button("Nothing today") { store.checkIn() }.buttonStyle(QuietButtonStyle(onAura: true))
                    }
                }
            }
        }
    }

    private var tiles: some View {
        let data = store.data
        let fiber = data.fiber(on: Date())
        let water = data.waterTotal(on: Date())
        let week = Insights.inRange(data, days: 7).compactMap(\.minutes)
        return LazyVGrid(columns: [GridItem(.flexible(), spacing: Theme.gap), GridItem(.flexible())], spacing: Theme.gap) {
            NavigationLink { HistoryView() } label: { lastTile(data.movements.last) }
            Tile(title: "Toilet time", symbol: "timer", tint: Theme.blue,
                 value: week.mean.map { Format.number($0) } ?? "–", unit: week.isEmpty ? "" : "min",
                 note: week.isEmpty ? "No timed visits this week" : "Average this week")
            Button(action: openFood) {
                Tile(title: "Fiber", symbol: "leaf", tint: Theme.good, value: Format.number(fiber), unit: "g",
                     note: "Goal \(Int(data.profile.fiberGoal)) g")
            }
            Button(action: openFood) {
                Tile(title: "Water", symbol: "drop", tint: Theme.blue, value: Format.number(water / 1000), unit: "L",
                     note: "Goal \(Format.number(data.profile.waterGoal / 1000)) L")
            }
        }
        .buttonStyle(.plain)
    }

    private func lastTile(_ last: StoolLog?) -> some View {
        Tile(title: "Last movement", symbol: "clock", tint: Theme.violet,
             value: last.map { "Type \($0.form.rawValue)" } ?? "–",
             note: last.map { Format.ago($0.date) } ?? "Nothing logged yet")
    }
}

private struct StreakBadge: View {
    var streak: Streak
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: streak.loggedToday ? "flame.fill" : "flame")
                .foregroundStyle(streak.current > 0 ? Theme.warn : Color.secondary)
            Text("\(streak.current)").font(.app(.subheadline, .semibold))
        }
        .padding(.horizontal, 4)
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(streak.current)-day streak. \(streak.loggedToday ? "Logged today." : "Not logged yet today.")")
    }
}

struct ForecastCard: View {
    var forecast: StoolForecast

    var body: some View {
        NavigationLink { ForecastView(forecast: forecast) } label: {
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Your next stool").font(.app(.headline))
                        Spacer()
                        Image(systemName: "chevron.right").font(.app(.footnote)).foregroundStyle(.muted)
                    }
                    HStack(spacing: 16) {
                        StoolArt(form: forecast.form, color: forecast.colors.first?.color ?? .brown)
                            .frame(width: 110, height: 76)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(forecast.headline).font(.app(.title3, .medium))
                            Group {
                                Text("Around type \(forecast.form.rawValue)")
                                Text("\(forecast.confidence.rawValue) confidence")
                            }
                            .font(.app(.subheadline)).foregroundStyle(.muted)
                        }
                    }
                    if !forecast.residues.isEmpty {
                        Text("You may notice " + forecast.residues.prefix(3).map { $0.residue.title.lowercased() }.formatted(.list(type: .and)))
                            .font(.app(.subheadline))
                    }
                }
                .multilineTextAlignment(.leading)
            }
        }
        .buttonStyle(.plain)
    }
}

private struct ScoreCard: View {
    var score: GutScore?

    var body: some View {
        if let score {
            AuraCard(aura: .green) {
                VStack(spacing: 20) {
                    Text("Your week").font(.app(.headline))
                    DotNumber(text: "\(score.total)").frame(height: 72)
                    Text(score.label).font(.app(.headline))
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 20), GridItem(.flexible())], spacing: 16) {
                        ForEach(score.parts) { part in
                            VStack(alignment: .leading, spacing: 6) {
                                Text(part.name).font(.app(.footnote, .medium))
                                Bar(progress: part.value, tint: Theme.lime, track: .white.opacity(0.28))
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Weekly gut summary \(score.total) of 100. \(score.label).")
        } else {
            Card {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Weekly summary").font(.app(.headline))
                    Text("Log \(GutScore.minimumLogs) movements in a week to see your form, time, ease and rhythm in one score.")
                        .font(.app(.subheadline)).foregroundStyle(.muted)
                }
            }
        }
    }
}

struct TipCard: View {
    var tip: Tip
    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                Label("Tip", systemImage: "lightbulb").font(.app(.subheadline, .medium)).foregroundStyle(Theme.violet)
                Text(tip.title).font(.app(.headline))
                Text(tip.body).font(.app(.subheadline)).foregroundStyle(.muted)
                if let source = tip.source.flatMap({ Sources.byID[$0] }), let url = URL(string: source.url) {
                    Link(source.publisher, destination: url).font(.app(.footnote, .medium)).foregroundStyle(Theme.accent).frame(minHeight: 32)
                }
            }
        }
    }
}

private struct CareSummaryCard: View {
    @Environment(AppStore.self) private var store
    var open: () -> Void

    var body: some View {
        let tasks = store.planTasks
        let done = tasks.filter { store.isTicked($0) }.count
        Button(action: open) {
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Your care plan").font(.app(.headline))
                        Spacer()
                        Image(systemName: "chevron.right").font(.app(.footnote)).foregroundStyle(.muted)
                    }
                    if let condition = store.data.activeConditions.first {
                        let status = RecoveryEngine.status(condition, data: store.data)
                        Text(status.headline).font(.app(.title3, .medium))
                        Text(status.message).font(.app(.subheadline)).foregroundStyle(.muted)
                    }
                    if !tasks.isEmpty {
                        Bar(progress: Double(done) / Double(tasks.count), tint: Theme.accent)
                        Text("\(done) of \(tasks.count) daily steps done").font(.app(.footnote)).foregroundStyle(.muted)
                    } else if store.data.activeConditions.isEmpty {
                        Text("Medicines").font(.app(.title3, .medium))
                    }
                }
                .multilineTextAlignment(.leading)
            }
        }
        .buttonStyle(.plain)
    }
}

extension RecoveryStatus {
    var headline: String {
        switch kind {
        case .window(_, _, _, let left):
            if left.upperBound == 0 { return "Expected to settle about now" }
            if left.lowerBound == left.upperBound { return left.lowerBound == 1 ? "1 day to go" : "\(left.lowerBound) days to go" }
            if left.lowerBound == 0 { return left.upperBound == 1 ? "Up to 1 more day" : "Up to \(left.upperBound) more days" }
            return "\(left.lowerBound) to \(left.upperBound) days to go"
        case .overdue: return "Taking longer than usual"
        case .calm(let days, _): return days == 1 ? "1 calm day" : "\(days) calm days"
        case .none: return "Tracking with you"
        }
    }
}
