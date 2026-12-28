import SwiftUI

struct FoodView: View {
    @Environment(AppStore.self) private var store
    @State private var adding = false

    var body: some View {
        let profile = store.data.profile
        let fiber = store.fiberToday
        Page(fills: true) {
            HStack(alignment: .bottom) {
                PageHeader(title: "Food", detail: "What goes in shapes what comes out")
                Spacer(minLength: 8)
                RoundButton(symbol: "plus", label: "Add food") { adding = true }
            }
            TwoColumns {
            DialCard(caption: "Fiber today", note: "\(Int((fiber / profile.fiberGoal * 100).rounded()))%", progress: fiber / profile.fiberGoal,
                     value: Format.number(fiber), unit: "g", low: "0 g", high: "\(Int(profile.fiberGoal)) g",
                     footer: fiber >= profile.fiberGoal ? "Goal reached. Nice work." : "About \(Format.number(profile.fiberGoal - fiber)) g to go\(fromHealth(.fiber))")
            waterCard
            NavigationLink { ForecastView(forecast: store.forecast()) } label: { ForecastCard(forecast: store.forecast()) }.buttonStyle(.plain)
            } trailing: {
                meals
            }
        }
        .sheet(isPresented: $adding) { AddFoodView() }
    }

    private func fromHealth(_ metric: HealthMetric) -> String {
        let value = store.healthToday(metric)
        return value > 0 ? " · \(Format.number(value)) \(metric.unit) from Apple Health" : ""
    }

    private var waterCard: some View {
        let water = store.waterToday
        let goal = store.data.profile.waterGoal
        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Water today").font(.app(.headline))
                    BigNumber(value: Format.number(water / 1000), unit: "L", size: 44)
                    Text("of \(Format.number(goal / 1000)) L goal\(fromHealth(.water))").font(.app(.footnote, .medium)).foregroundStyle(.muted)
                }
                Spacer()
                Contours(progress: water / goal).frame(width: 150, height: 62).padding(.top, 6)
            }
            HStack(spacing: 10) {
                Button("+ 250 ml") { store.addWater(250) }.buttonStyle(QuietButtonStyle(onWash: true))
                Button("+ 500 ml") { store.addWater(500) }.buttonStyle(QuietButtonStyle(onWash: true))
                Spacer(minLength: 0)
                if store.data.waterTotal(on: Date()) > 0 {
                    Button { store.undoWater() } label: { Image(systemName: "arrow.uturn.backward").frame(width: 44, height: 44) }
                        .accessibilityLabel("Undo last water")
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
                    PanelTitle(text: "What did you eat?")
                    Text("Meals from the last three days shape your forecast.").font(.app(.subheadline)).foregroundStyle(.muted)
                    Button("Add food") { adding = true }.buttonStyle(QuietButtonStyle())
                }
            }
        } else {
            let days = Dictionary(grouping: entries) { Calendar.current.startOfDay(for: $0.date) }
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
        if Calendar.current.isDateInToday(day) { return "Today" }
        if Calendar.current.isDateInYesterday(day) { return "Yesterday" }
        return day.formatted(.dateTime.weekday(.wide))
    }
}

private struct FoodRow: View {
    var entry: FoodLog
    var food: Food?
    var delete: () -> Void

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(food?.name ?? "Removed food").font(.app(.subheadline, .medium))
                Text("\(entry.date.formatted(date: .omitted, time: .shortened)) · \(Format.number(entry.servings)) × \(food?.serving ?? "serving")")
                    .font(.app(.footnote)).foregroundStyle(.muted)
            }
            Spacer()
            Text("\(Format.number((food?.fiber ?? 0) * entry.servings)) g").font(.mono(12, medium: true)).foregroundStyle(.muted)
            Menu {
                Button("Delete", systemImage: "trash", role: .destructive, action: delete)
            } label: {
                Image(systemName: "ellipsis").foregroundStyle(.muted).frame(width: 44, height: 44)
            }
            .accessibilityLabel("Options for \(food?.name ?? "food")")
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
        Image(systemName: symbol)
            .font(.system(size: 17, weight: .medium))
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
                    Text("Your next stool").font(.app(.headline))
                    Spacer()
                    ArrowDot()
                }
                HStack(spacing: 16) {
                    StoolArt(form: forecast.form, color: forecast.colors.first?.color ?? .brown).frame(width: 128, height: 76)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(forecast.headline).font(.app(.title3))
                        Text("Around type \(forecast.form.rawValue)").font(.app(.subheadline)).foregroundStyle(.muted)
                        Text("\(forecast.confidence.rawValue) confidence").font(.app(.subheadline)).foregroundStyle(.muted)
                    }
                }
                if !forecast.residues.isEmpty {
                    Text("You may notice " + forecast.residues.prefix(3).map { $0.residue.title.lowercased() }.formatted(.list(type: .and)))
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
        return query.isEmpty ? all : all.filter { $0.name.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section { DatePicker("Eaten at", selection: $date, in: ...Date()) }
                if search.isEmpty && !recents.isEmpty {
                    Section("Recent") { ForEach(recents) { row($0) } }
                }
                ForEach(FoodGroup.allCases.reversed()) { group in
                    let foods = results.filter { $0.group == group }
                    if !foods.isEmpty {
                        Section(group.title) { ForEach(foods) { row($0) } }
                    }
                }
                Section {
                    Button("Create a food") { creating = true }
                } footer: {
                    Text("Fiber values are typical amounts per serving. Labels on packaged food are more exact.")
                }
            }
            .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search foods")
            .appForm()
            .navigationTitle("Add food")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .sheet(isPresented: $creating) { CreateFoodView(name: search) }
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
                    Text(food.name).foregroundStyle(Theme.ink)
                    Text("\(food.serving) · \(Format.number(food.fiber)) g fiber").font(.app(.footnote)).foregroundStyle(.muted)
                }
                Spacer()
                if let count = added[food.id] {
                    Label("\(Int(count)) added", systemImage: "checkmark").font(.app(.footnote, .semibold)).foregroundStyle(Theme.good)
                } else {
                    Image(systemName: "plus.circle").foregroundStyle(Theme.accent)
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
        NavigationStack {
            Form {
                TextField("Name", text: $name)
                Stepper("Fiber: \(Format.number(fiber)) g per serving", value: $fiber, in: 0...40, step: 0.5)
                Picker("Visible pieces", selection: $residue) {
                    Text("None").tag(Residue?.none)
                    ForEach(Residue.allCases) { Text($0.title).tag(Residue?.some($0)) }
                }
                Picker("Can change color to", selection: $color) {
                    Text("No change").tag(StoolColor?.none)
                    ForEach(StoolColor.allCases) { Text($0.title).tag(StoolColor?.some($0)) }
                }
                Section("Contains") {
                    ForEach(FoodTrait.allCases) { trait in
                        Toggle(trait.title, isOn: Binding(
                            get: { traits.contains(trait) },
                            set: { if $0 { traits.insert(trait) } else { traits.remove(trait) } }))
                    }
                }
            }
            .appForm()
            .navigationTitle("New food")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        store.addCustomFood(Food(id: UUID().uuidString, name: name.trimmingCharacters(in: .whitespaces), serving: "1 serving",
                                                 group: .custom, fiber: fiber, color: color, residue: residue,
                                                 traits: FoodTrait.allCases.filter(traits.contains)))
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}
