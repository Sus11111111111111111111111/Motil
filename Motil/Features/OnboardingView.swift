import SwiftUI

struct OnboardingView: View {
    private enum Step: Int, CaseIterable { case welcome, about, conditions, medicines, timer, permissions }

    @Environment(AppStore.self) private var store
    @State private var step = Step.welcome
    @State private var profile = Profile()
    @State private var picked: Set<String> = []
    @State private var notificationsOn = false
    @State private var showAllConditions = false
    @State private var pickedMeds: Set<String> = []
    @State private var otherMeds: [String] = []
    @State private var newMed = ""
    @State private var healthProblem: String?

    var body: some View {
        VStack(spacing: 0) {
            if step != .welcome {
                HStack(spacing: 14) {
                    Button { move(-1) } label: { Image(systemName: "chevron.left").frame(width: 44, height: 44) }.accessibilityLabel("Back")
                    Bar(progress: Double(step.rawValue) / Double(Step.allCases.count - 1), tint: Theme.accent)
                    Color.clear.frame(width: 44, height: 44)
                }
                .padding(.horizontal, 12)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 20) { content }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(24)
            }
            Button(step == .permissions ? "Finish" : (step == .welcome ? "Get started" : "Continue")) {
                if step == .permissions { store.finishOnboarding(profile: profile, conditionIDs: orderedPicks, medications: medications) } else { addOther(); move(1) }
            }
            .buttonStyle(PrimaryButtonStyle())
            .padding(24)
        }
        .foregroundStyle(Theme.ink, Theme.muted)
        .background(Theme.canvas.ignoresSafeArea())
        #if DEBUG
        .onAppear {
            if UserDefaults.standard.string(forKey: "screen") == "medicines" { picked = ["hemorrhoids"]; pickedMeds = ["povidone"]; step = .medicines }
        }
        #endif
    }

    private var orderedPicks: [String] { ConditionLibrary.all.map(\.id).filter(picked.contains) }

    private var medications: [UserMedication] {
        MedicationLibrary.all.filter { pickedMeds.contains($0.id) }.map { UserMedication(medicationID: $0.id, name: $0.name, startDate: Date()) }
            + otherMeds.map { UserMedication(medicationID: "other", name: $0, startDate: Date()) }
    }

    /// Keeps a name that was typed but not added yet.
    private func addOther() {
        let name = newMed.trimmingCharacters(in: .whitespaces)
        if !name.isEmpty && !otherMeds.contains(name) { otherMeds.append(name) }
        newMed = ""
    }

    private func move(_ by: Int) {
        withAnimation { step = Step(rawValue: step.rawValue + by) ?? step }
    }

    @ViewBuilder private var content: some View {
        switch step {
        case .welcome: welcome
        case .about: about
        case .conditions: conditions
        case .medicines: medicines
        case .timer: timer
        case .permissions: permissions
        }
    }

    private func isShown(_ info: ConditionInfo) -> Bool {
        showAllConditions || info.group != .anorectal || ConditionLibrary.common.contains(info.id) || picked.contains(info.id)
    }

    private func heading(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.app(.largeTitle, .regular)).accessibilityAddTraits(.isHeader)
            Text(detail).foregroundStyle(.secondary)
        }
    }

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 28) {
            AuraCard(aura: .amber, padding: 36) { StoolArt(form: .smooth).frame(height: 170) }.padding(.top, 16)
            heading("Know your gut", "Motil tracks what goes in, what comes out, and how it feels, so you can spot what helps.")
            BulletList(items: ["Shorter, easier bathroom visits", "A forecast built from what you eat", "Support while you heal"], symbol: "checkmark", tint: Theme.accent)
            Text("Motil gives general information for adults. It doesn't diagnose or replace medical care. In an emergency, call your local emergency number.")
                .font(.app(.footnote)).foregroundStyle(.secondary)
        }
    }

    private var about: some View {
        VStack(alignment: .leading, spacing: 20) {
            heading("About you", "Age and sex set your fiber goal.")
            Card {
                VStack(spacing: 16) {
                    TextField("First name (optional)", text: $profile.name).textContentType(.givenName).frame(minHeight: 32)
                    Divider()
                    Stepper("Age: \(profile.age)", value: $profile.age, in: 18...110)
                    Divider()
                    Picker("Sex", selection: $profile.fiberGroup) {
                        ForEach(FiberGroup.allCases) { Text($0.title).tag($0) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    private var conditions: some View {
        VStack(alignment: .leading, spacing: 20) {
            heading("Dealing with anything?", "Pick what a clinician has told you, or what you're treating now. You'll get a plan for each. Skip this if none fit.")
            ForEach(ConditionInfo.Group.allCases) { group in
                Text(group.rawValue).font(.app(.headline))
                FlowLayout {
                    ForEach(ConditionLibrary.all.filter { $0.group == group && isShown($0) }) { info in
                        Chip(title: info.name, selected: picked.contains(info.id)) {
                            if picked.contains(info.id) { picked.remove(info.id) } else { picked.insert(info.id) }
                        }
                    }
                    if group == .anorectal && !showAllConditions {
                        Chip(title: "Show all", selected: false) { showAllConditions = true }
                    }
                }
            }
            Text("Start dates are set to today. You can change them, and add other conditions, in Care.").font(.app(.footnote)).foregroundStyle(.secondary)
        }
    }

    private var medicines: some View {
        let suggested = Set(orderedPicks.flatMap(MedicationLibrary.common(for:)))
        return VStack(alignment: .leading, spacing: 20) {
            heading("Using any medicine?", "Include creams, ointments, antiseptics like Betadine, tablets and supplements. Skip this if you use none.")
            if !suggested.isEmpty { medicineGroup("Often used for what you picked") { suggested.contains($0.id) } }
            medicineGroup("Creams and antiseptics") { MedicationLibrary.topical.contains($0.id) && !suggested.contains($0.id) }
            medicineGroup("Medicines you take") { !MedicationLibrary.topical.contains($0.id) && !suggested.contains($0.id) }
            Text("Something else").font(.app(.headline))
            Card {
                HStack {
                    TextField("Name on the label", text: $newMed).submitLabel(.done).onSubmit(addOther).frame(minHeight: 44)
                    Button("Add", action: addOther).disabled(newMed.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            FlowLayout {
                ForEach(otherMeds, id: \.self) { name in
                    Chip(title: name, selected: true) { otherMeds.removeAll { $0 == name } }
                }
            }
            Text("This only records what you already use. It isn't a suggestion to start anything. Add directions, start dates and reminders in Care.")
                .font(.app(.footnote)).foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private func medicineGroup(_ title: String, _ include: (MedicationInfo) -> Bool) -> some View {
        let list = MedicationLibrary.all.filter(include)
        if !list.isEmpty {
            Text(title).font(.app(.headline))
            FlowLayout {
                ForEach(list) { info in
                    Chip(title: info.name, selected: pickedMeds.contains(info.id)) {
                        if pickedMeds.contains(info.id) { pickedMeds.remove(info.id) } else { pickedMeds.insert(info.id) }
                    }
                }
            }
        }
    }

    private var timer: some View {
        VStack(alignment: .leading, spacing: 20) {
            heading("Keep it short", "Sitting for a long time puts pressure on the veins around the anus. Surgeons suggest about 5 minutes, and no more than 10.")
            Card { VStack(spacing: 16) { TimeLimitSteppers(nudge: $profile.nudgeMinutes, limit: $profile.limitMinutes) } }
        }
    }

    private var permissions: some View {
        VStack(alignment: .leading, spacing: 20) {
            heading("Two helpful extras", "Both are optional, and you can change them later.")
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    Label("Notifications", systemImage: "bell.fill").font(.app(.headline))
                    Text("Needed for timer alerts while your phone is locked, medicine reminders and your daily check-in.").font(.app(.subheadline)).foregroundStyle(.secondary)
                    Button(notificationsOn ? "Allowed" : "Allow notifications") {
                        Task { notificationsOn = await store.notifications.requestPermission() }
                    }
                    .buttonStyle(QuietButtonStyle())
                    .disabled(notificationsOn)
                }
            }
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    Label("Apple Health", systemImage: "heart.fill").font(.app(.headline))
                    if HealthService.isAllowedBySigning {
                        Text("Reads heart rate to refine your strain estimate. Works best with an Apple Watch.").font(.app(.subheadline)).foregroundStyle(.secondary)
                        Button(profile.healthOn ? "Connected" : "Connect") {
                            Task {
                                healthProblem = await store.health.requestAccess()
                                profile.healthOn = healthProblem == nil
                            }
                        }
                        .buttonStyle(QuietButtonStyle())
                        .disabled(profile.healthOn)
                        if let healthProblem { Text(healthProblem).font(.app(.subheadline)) }
                    } else {
                        Text(HealthService.signingProblem).font(.app(.subheadline)).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}
