import SwiftUI

struct FoodView: View {
    @Environment(AppStore.self) private var store
    @State private var adding = false

    var body: some View {
        let profile = store.data.profile
        let fiber = store.fiberToday
        Page(fills: true) {
            HStack(alignment: .bottom) {
                PageHeader(title: tr("Food"), detail: tr("What goes in shapes what comes out"))
                Spacer(minLength: 8)
                RoundButton(symbol: "plus", label: tr("Add food")) { adding = true }
            }
            TwoColumns {
            DialCard(caption: tr("Fiber today"), note: "\(Int((fiber / profile.fiberGoal * 100).rounded()))%", progress: fiber / profile.fiberGoal,
                     value: Format.number(fiber), unit: tr("g"), low: tr("0 g"), high: tr("\(Int(profile.fiberGoal)) g"),
                     footer: fiber >= profile.fiberGoal ? tr("Goal reached. Nice work.") : tr("About \(Format.number(profile.fiberGoal - fiber)) g to go\(fromHealth(.fiber))"))
            NavigationLink { JourneyView() } label: { JourneyLink() }.buttonStyle(.plain)
            waterCard
            NavigationLink { ForecastView(forecast: store.forecast()) } label: { ForecastCard(forecast: store.forecast()) }.buttonStyle(.plain)
            } trailing: {
                meals
            }
        }
        .sheet(isPresented: $adding) { AddFoodView().panelSheet() }
    }

    private func fromHealth(_ metric: HealthMetric) -> String {
        let value = store.healthToday(metric)
        return value > 0 ? tr(" · \(Format.number(value)) \(metric.unit) from Apple Health") : ""
    }

    private var waterCard: some View {
        let water = store.waterToday
        let goal = store.data.profile.waterGoal
        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(tr("Water today")).font(.app(.headline))
                    BigNumber(value: Format.number(water / 1000), unit: tr("L"), size: 44)
                    Text(tr("of \(Format.number(goal / 1000)) L goal\(fromHealth(.water))")).font(.app(.footnote, .medium)).foregroundStyle(.muted)
                }
                Spacer()
                Contours(progress: water / goal).frame(width: 150, height: 62).padding(.top, 6)
            }
            HStack(spacing: 10) {
                Button(tr("+ 250 ml")) { store.addWater(250) }.buttonStyle(QuietButtonStyle(onWash: true))
                Button(tr("+ 500 ml")) { store.addWater(500) }.buttonStyle(QuietButtonStyle(onWash: true))
                Spacer(minLength: 0)
                if store.data.waterTotal(on: Date()) > 0 {
                    Button { store.undoWater() } label: { Icon("undo-2", size: 18).frame(width: 44, height: 44) }.buttonStyle(.plain)
                        .accessibilityLabel(tr("Undo last water"))
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .onWash(.aqua, radius: Theme.corner)
        .sensoryFeedback(.success, trigger: store.data.water.count)
    }

    @ViewBuilder private var meals: some View {
        let entries = store.data.foods.filter { Date().timeIntervalSince($0.date) < 3 * 86400 }.sorted { $0.date > $1.date }
        if entries.isEmpty {
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    PanelTitle(text: tr("What did you eat?"))
                    Text(tr("Meals from the last three days shape your forecast.")).font(.app(.subheadline)).foregroundStyle(.muted)
                    Button(tr("Add food")) { adding = true }.buttonStyle(QuietButtonStyle())
                }
            }
        } else {
            let days = Dictionary(grouping: entries) { Calendar.app.startOfDay(for: $0.date) }
            ForEach(days.keys.sorted(by: >), id: \.self) { day in
                SectionTitle(text: title(for: day))
                Card {
                    VStack(spacing: 12) {
                        ForEach(days[day] ?? []) { entry in
                            FoodRow(entry: entry, food: store.data.food(entry.foodID)) { store.deleteFood(entry.id) }
                        }
                    }
                }
            }
        }
    }

    private func title(for day: Date) -> String {
        if Calendar.app.isDateInToday(day) { return tr("Today") }
        if Calendar.app.isDateInYesterday(day) { return tr("Yesterday") }
        return day.formatted(Language.dates.weekday(.wide))
    }
}

private struct FoodRow: View {
    var entry: FoodLog
    var food: Food?
    var delete: () -> Void
    @State private var isAsking = false

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(food?.name ?? tr("Removed food")).font(.app(.subheadline, .medium))
                Text("\(entry.date.shown(date: .omitted, time: .shortened)) · \(Format.number(entry.servings)) × \(food?.serving ?? tr("serving"))")
                    .font(.app(.footnote)).foregroundStyle(.muted)
                WatchNote(food: food)
            }
            Spacer()
            Text(tr("\(Format.number((food?.fiber ?? 0) * entry.servings)) g")).font(.mono(12, medium: true)).foregroundStyle(.muted)
            if isAsking {
                Button(tr("Delete"), action: delete).buttonStyle(QuietButtonStyle())
            }
            Button { withAnimation(.easeOut(duration: 0.2)) { isAsking.toggle() } } label: {
                Icon(isAsking ? "x" : "ellipsis", size: 18).foregroundStyle(.muted).frame(width: 40, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isAsking ? tr("Keep \(food?.name ?? tr("food"))") : tr("Options for \(food?.name ?? tr("food"))"))
        }
    }
}

/// A round dark button for the main action of a page.
struct RoundButton: View {
    var symbol: String
    var label: String
    var action: () -> Void

    var body: some View {
        Button(action: action) { RoundSymbol(symbol: symbol) }
            .buttonStyle(.plain)
            .accessibilityLabel(label)
    }
}

struct RoundSymbol: View {
    var symbol: String
    var body: some View {
        Icon(symbol, size: 20)
            .foregroundStyle(.white)
            .frame(width: 48, height: 48)
            .background(Theme.ink, in: Circle())
            .shadow(color: Theme.ink.opacity(0.2), radius: 9, y: 6)
    }
}

struct ForecastCard: View {
    var forecast: StoolForecast

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(tr("Your next stool")).font(.app(.headline))
                    Spacer()
                    ArrowDot()
                }
                HStack(spacing: 16) {
                    StoolArt(form: forecast.form, color: forecast.colors.first?.color ?? .brown).frame(width: 128, height: 76)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(forecast.headline).font(.app(.title3))
                        Text(tr("Around type \(forecast.form.rawValue)")).font(.app(.subheadline)).foregroundStyle(.muted)
                        Text(tr("\(forecast.confidence.title) confidence")).font(.app(.subheadline)).foregroundStyle(.muted)
                    }
                }
                if !forecast.residues.isEmpty {
                    Text(tr("You may notice ") + forecast.residues.prefix(3).map { $0.residue.title.lowercased() }.formatted(.list(type: .and).locale(Language.locale)))
                        .font(.app(.subheadline))
                }
            }
            .multilineTextAlignment(.leading)
        }
        .accessibilityElement(children: .combine)
    }
}

struct AddFoodView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    @State private var date = Date()
    @State private var creating = false
    @State private var added: [String: Double] = [:]

    private var results: [Food] {
        let all = store.data.customFoods + FoodLibrary.all
        let query = search.trimmingCharacters(in: .whitespaces)
        return query.isEmpty ? all : all.filter { Search.matches($0.name, query) }
    }

    var body: some View {
        Page {
            InputField(tr("Search foods"), text: $search, icon: "search")
            Card { DateRow(tr("Eaten at"), date: $date, parts: .both, to: Date()) }
            LazyVStack(alignment: .leading, spacing: Theme.gap) {
                if search.isEmpty && !recents.isEmpty { group(tr("Recent"), recents) }
                ForEach(FoodGroup.allCases.reversed()) { item in
                    let foods = results.filter { $0.group == item }
                    if !foods.isEmpty { group(item.title, foods) }
                }
            }
            RowGroup(note: tr("Fiber values are typical amounts per serving. Labels on packaged food are more exact.")) {
                ActionRow(tr("Create a food"), icon: "pencil-line") { creating = true }
            }
        }
        .screen(tr("Add food"), trailing: BarAction(title: tr("Done")) { dismiss() }, hasBack: false)
        .sheet(isPresented: $creating) { CreateFoodView(name: search).panelSheet() }
    }

    private func group(_ title: String, _ foods: [Food]) -> some View {
        RowGroup(title) {
            ForEach(foods) { food in
                if food.id != foods.first?.id { Hairline() }
                row(food)
            }
        }
    }

    private var recents: [Food] {
        var seen = Set<String>()
        return store.data.foods.sorted { $0.date > $1.date }
            .filter { seen.insert($0.foodID).inserted }
            .prefix(6).compactMap { store.data.food($0.foodID) }
    }

    private func row(_ food: Food) -> some View {
        Button {
            store.addFood(food, servings: 1, date: date)
            added[food.id, default: 0] += 1
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(food.name).foregroundStyle(Theme.ink).multilineTextAlignment(.leading)
                    Text(tr("\(food.serving) · \(Format.number(food.fiber)) g fiber")).font(.app(.footnote)).foregroundStyle(.muted)
                    WatchNote(food: food)
                }
                Spacer()
                if let count = added[food.id] {
                    IconText(tr("\(Int(count)) added"), icon: "check", size: 14).font(.app(.footnote, .semibold)).foregroundStyle(Theme.good)
                } else {
                    Icon("plus", size: 18).foregroundStyle(Theme.accent)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.success, trigger: added[food.id])
    }
}

struct CreateFoodView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var name: String
    @State private var fiber = 0.0
    @State private var residue: Residue?
    @State private var color: StoolColor?
    @State private var traits: Set<FoodTrait> = []

    var body: some View {
        Page {
            InputField(tr("Name"), text: $name)
            RowGroup {
                StepRow(tr("Fiber per serving"), text: tr("\(Format.number(fiber)) g"), value: $fiber, in: 0...40, step: 0.5)
                Hairline()
                ChoiceRow(tr("Visible pieces"), options: [(nil, tr("None"))] + Residue.allCases.map { (Optional($0), $0.title) }, selection: $residue)
                Hairline()
                ChoiceRow(tr("Can change color to"), options: [(nil, tr("No change"))] + StoolColor.allCases.map { (Optional($0), $0.title) }, selection: $color)
            }
            RowGroup(tr("Contains")) {
                FlowLayout {
                    ForEach(FoodTrait.allCases) { trait in
                        Chip(title: trait.title, selected: traits.contains(trait)) {
                            if traits.contains(trait) { traits.remove(trait) } else { traits.insert(trait) }
                        }
                    }
                }
            }
        }
        .screen(tr("New food"), trailing: BarAction(title: tr("Save"), isEnabled: !name.trimmingCharacters(in: .whitespaces).isEmpty, action: save), closes: true)
    }

    private func save() {
        store.addCustomFood(Food(id: UUID().uuidString, name: name.trimmingCharacters(in: .whitespaces), serving: tr("1 serving"),
                                 group: .custom, fiber: fiber, color: color, residue: residue,
                                 traits: FoodTrait.allCases.filter(traits.contains)))
        dismiss()
    }
}
