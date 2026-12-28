import SwiftUI

struct FoodView: View {
    @Environment(AppStore.self) private var store
    @State private var adding = false

    var body: some View {
        NavigationStack {
            Page {
                fiberCard
                waterCard
                ForecastCard(forecast: store.forecast())
                meals
            }
            .navigationTitle("Food")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { adding = true } label: { Image(systemName: "plus") }.accessibilityLabel("Add food")
                }
            }
            .sheet(isPresented: $adding) { AddFoodView() }
        }
    }

    private var fiberCard: some View {
        let fiber = store.data.fiber(on: Date())
        let goal = store.data.profile.fiberGoal
        return AuraCard(aura: .green) {
            HStack(spacing: 20) {
                Ring(progress: fiber / goal, tint: Theme.lime, track: .white.opacity(0.28)) {
                    Image(systemName: "leaf").font(.app(.title2))
                }
                .frame(width: 96, height: 96)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Fiber today").font(.app(.headline))
                    BigNumber(value: Format.number(fiber), unit: "of \(Int(goal)) g")
                    Text(fiber >= goal ? "Goal reached. Nice work." : "About \(Format.number(goal - fiber)) g to go")
                        .font(.app(.subheadline)).foregroundStyle(.secondary)
                }
            }
        }
    }

    private var waterCard: some View {
        let water = store.data.waterTotal(on: Date())
        let goal = store.data.profile.waterGoal
        return Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label { Text("Water") } icon: { Image(systemName: "drop").foregroundStyle(Theme.blue) }.font(.app(.headline))
                    Spacer()
                    Text("\(Format.number(water / 1000)) of \(Format.number(goal / 1000)) L").font(.app(.subheadline)).foregroundStyle(.secondary)
                }
                Bar(progress: water / goal, tint: Theme.blue)
                HStack(spacing: 10) {
                    Button("+ 250 ml") { store.addWater(250) }.buttonStyle(QuietButtonStyle())
                    Button("+ 500 ml") { store.addWater(500) }.buttonStyle(QuietButtonStyle())
                    Spacer()
                    if water > 0 {
                        Button { store.undoWater() } label: { Image(systemName: "arrow.uturn.backward").frame(width: 44, height: 44) }
                            .accessibilityLabel("Undo last water")
                    }
                }
            }
        }
    }

    @ViewBuilder private var meals: some View {
        let entries = store.data.foods.filter { Date().timeIntervalSince($0.date) < 3 * 86400 }.sorted { $0.date > $1.date }
        if entries.isEmpty {
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    Text("What did you eat?").font(.app(.headline))
                    Text("Meals from the last three days shape your forecast.").font(.app(.subheadline)).foregroundStyle(.secondary)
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
                    .font(.app(.footnote)).foregroundStyle(.secondary)
            }
            Spacer()
            Text("\(Format.number((food?.fiber ?? 0) * entry.servings)) g").font(.app(.subheadline)).foregroundStyle(.secondary).monospacedDigit()
            Menu {
                Button("Delete", systemImage: "trash", role: .destructive, action: delete)
            } label: {
                Image(systemName: "ellipsis").foregroundStyle(.secondary).frame(width: 36, height: 36)
            }
            .accessibilityLabel("Options for \(food?.name ?? "food")")
        }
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
                    Text(food.name).foregroundStyle(Color.primary)
                    Text("\(food.serving) · \(Format.number(food.fiber)) g fiber").font(.app(.footnote)).foregroundStyle(.secondary)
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
