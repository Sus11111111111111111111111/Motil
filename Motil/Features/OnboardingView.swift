import SwiftUI

struct OnboardingView: View {
    private enum Step: Int, CaseIterable { case welcome, about, conditions, medicines, timer, permissions, plan }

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
    @State private var signInNote: String?
    @State private var isSigningIn = false

    var body: some View {
        VStack(spacing: 0) {
            if step != .welcome {
                HStack(spacing: 14) {
                    Button { move(-1) } label: { Image(systemName: "chevron.left").frame(width: 44, height: 44) }.accessibilityLabel("Back")
                    Bar(progress: Double(step.rawValue) / Double(Step.allCases.count - 1), colors: Spectrum.sky)
                    Color.clear.frame(width: 44, height: 44)
                }
                .padding(.horizontal, 12)
                .readableWidth(640)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 20) { content }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(24)
                    .readableWidth(640)
            }
            .debugAnchor()
            Button(step == .plan ? "Start my plan" : (step == .welcome ? "Get started" : (step == .permissions ? "Make my plan" : "Continue"))) {
                if step == .plan { profile.waterGoal = profile.suggestedWater; store.finishOnboarding(profile: profile, conditionIDs: orderedPicks, medications: medications) } else { addOther(); move(1) }
            }
            .buttonStyle(PrimaryButtonStyle())
            // Sex sets the fiber goal, so it has to be answered.
            .disabled(step == .about && profile.fiberGroup == .unspecified)
            .opacity(step == .about && profile.fiberGroup == .unspecified ? 0.35 : 1)
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
            if step == .welcome && CloudSync.isAvailable { signInRow }
        }
        .onChange(of: store.cloud.status) { _, new in
            // If this account has a plan already, the main screen has taken over by now.
            switch new {
            case .upToDate: signInNote = "You're signed in. There's nothing saved in this account yet, so let's set up Motil."
            case .problem(let text): signInNote = text
            default: break
            }
        }
        .foregroundStyle(Theme.ink)
        .background { Backdrop() }
        #if DEBUG
        .onAppear {
            switch UserDefaults.standard.string(forKey: "screen") {
            case "medicines": picked = ["hemorrhoids"]; pickedMeds = ["povidone"]; step = .medicines
            case "about": profile.age = 12; profile.fiberGroup = .women; step = .about
            case "plan": profile.name = "Sam"; profile.age = 12; profile.fiberGroup = .women; picked = ["fissure-acute", "constipation"]; step = .plan
            default: break
            }
        }
        #endif
    }

    private var signInRow: some View {
        VStack(spacing: 8) {
            if let signInNote { Text(signInNote).font(.app(.footnote)).foregroundStyle(.muted).multilineTextAlignment(.center) }
            if store.cloud.status == .syncing {
                Text("Getting your logs").font(.app(.subheadline)).foregroundStyle(.muted).frame(minHeight: 44)
            } else if !store.cloud.isSignedIn {
                Button("Already use Motil? Sign in with Google") {
                    isSigningIn = true
                    Task {
                        signInNote = await store.cloud.signIn()
                        isSigningIn = false
                    }
                }
                .font(.app(.subheadline, .medium))
                .frame(minHeight: 44)
                .disabled(isSigningIn)
            }
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 8)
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
        case .plan: plan
        }
    }

    private func isShown(_ info: ConditionInfo) -> Bool {
        showAllConditions || info.group != .anorectal || ConditionLibrary.common.contains(info.id) || picked.contains(info.id)
    }

    private func heading(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.app(.largeTitle, .regular)).accessibilityAddTraits(.isHeader)
            Text(detail).foregroundStyle(.muted)
        }
    }

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 20) {
            Image("Gut").resizable().scaledToFit().frame(maxHeight: 360).frame(maxWidth: .infinity).padding(.top, -10).accessibilityHidden(true)
            heading("Know your gut", "Motil tracks what goes in, what comes out, and how it feels, then builds a plan around you.")
            BulletList(items: ["Shorter, easier bathroom visits", "A forecast built from what you eat", "A daily plan while you heal"], symbol: "checkmark", tint: Theme.good)
            Text("For any age. Under 18, use it together with a parent or guardian. Motil gives general information and doesn't replace medical care. In an emergency, call your local emergency number.")
                .font(.app(.footnote)).foregroundStyle(.muted)
        }
    }

    private var about: some View {
        VStack(alignment: .leading, spacing: 20) {
            heading("About you", "Age and sex set your fiber goal.")
            Card {
                VStack(alignment: .leading, spacing: 16) {
                    TextField("First name (optional)", text: $profile.name).textContentType(.givenName).frame(minHeight: 32)
                    Divider()
                    Text("Sex").font(.app(.headline))
                    PillPicker(options: FiberGroup.choices.map { ($0, $0.title) }, selection: $profile.fiberGroup)
                    Divider()
                    Text("Age").font(.app(.headline))
                    Picker("Age", selection: $profile.age) {
                        ForEach(Profile.ages, id: \.self) { Text("\($0)").tag($0) }
                    }
                    .pickerStyle(.wheel)
                    .frame(height: 120)
                }
            }
            if profile.isMinor {
                Card {
                    VStack(alignment: .leading, spacing: 6) {
                        PanelTitle(text: "Do this one together")
                        Text("Ask a parent or guardian to set this up with you. Motil will use goals for your age and tell you to call a doctor sooner than it would an adult.")
                            .font(.app(.subheadline)).foregroundStyle(.muted)
                    }
                }
            }
        }
    }

    /// The plan is built from the answers so far, exactly the way the Care page builds it.
    private var plan: some View {
        let chosen = orderedPicks.map { UserCondition(conditionID: $0, startDate: Date()) }
        let plan = CarePlan.make(profile: profile, conditions: chosen)
        let name = profile.name.trimmingCharacters(in: .whitespaces)
        return VStack(alignment: .leading, spacing: 16) {
            heading(name.isEmpty ? "Your plan is ready" : "\(name), your plan is ready",
                    plan.goals.isEmpty ? "A few daily habits that keep most guts happy." : "Built from what you told us. Small steps, most days.")
            ForEach(Array(plan.goals.enumerated()), id: \.element.id) { index, goal in
                VStack(alignment: .leading, spacing: 10) {
                    Text(goal.name).font(.app(.title2))
                    Text(goal.outlook).font(.app(.subheadline, .semibold))
                    if let focus = goal.focus {
                        Text("First: \(focus.title.lowercased()). \(focus.detail)").font(.app(.subheadline, .medium))
                    } else {
                        Text(goal.note).font(.app(.subheadline, .medium))
                    }
                    if goal.needsClinician { Text("This one needs a clinician. The plan helps in between visits.").font(.app(.subheadline, .medium)) }
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .onWash([Wash.lagoon, .periwinkle, .rose][index % 3], radius: Theme.corner)
            }
            Card {
                VStack(alignment: .leading, spacing: 18) {
                    PanelTitle(text: "Every day", note: "\(plan.steps.count) steps")
                    ForEach(PlanMoment.allCases) { moment in
                        let steps = plan.steps(at: moment)
                        if !steps.isEmpty {
                            VStack(alignment: .leading, spacing: 12) {
                                MonoLabel(text: moment.title)
                                ForEach(steps) { step in
                                    HStack(alignment: .top, spacing: 14) {
                                        Image(systemName: step.symbol).font(.system(size: 14, weight: .medium)).frame(width: 34, height: 34)
                                            .background(Theme.raised, in: Circle())
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(step.title).font(.app(.subheadline, .semibold))
                                            Text(step.detail).font(.app(.footnote)).foregroundStyle(.muted)
                                        }
                                    }
                                    .accessibilityElement(children: .combine)
                                }
                            }
                        }
                    }
                }
            }
            Card {
                VStack(alignment: .leading, spacing: 6) {
                    Text("One step counts").font(.app(.title3))
                    Text("You don't have to do it all. Tick off what you manage, and Motil will cheer you on and keep track of what helps.")
                        .font(.app(.subheadline)).foregroundStyle(.muted)
                }
            }
            if profile.isMinor { ForEach(orderedPicks.filter { ["warts", "sti"].contains($0) }, id: \.self) { MinorNote(conditionID: $0) } }
            PlanNote(minor: plan.forMinor)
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
            Text("Start dates are set to today. You can change them, and add other conditions, in Care.").font(.app(.footnote)).foregroundStyle(.muted)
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
            if profile.isMinor {
                Text("Under 18, check with a doctor or pharmacist before using any medicine, creams included.").font(.app(.footnote, .semibold))
            }
            Text("This only records what you already use. It isn't a suggestion to start anything. Add directions, start dates and reminders in Care.")
                .font(.app(.footnote)).foregroundStyle(.muted)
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
                    Text("Needed for timer alerts while your phone is locked, medicine reminders and your daily check-in.").font(.app(.subheadline)).foregroundStyle(.muted)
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
                        Text("Reads heart rate, sleep, steps, water, fiber and gut symptoms to show what goes with better days. You choose which ones on the next screen.").font(.app(.subheadline)).foregroundStyle(.muted)
                        Button(profile.healthOn ? "Connected" : "Use Apple Health data") {
                            Task {
                                healthProblem = await store.health.requestAccess(everything: true)
                                profile.healthOn = healthProblem == nil
                                profile.healthAll = healthProblem == nil
                            }
                        }
                        .buttonStyle(QuietButtonStyle())
                        .disabled(profile.healthOn)
                        if let healthProblem { Text(healthProblem).font(.app(.subheadline)) }
                    } else {
                        Text(HealthService.signingProblem).font(.app(.subheadline)).foregroundStyle(.muted)
                    }
                }
            }
        }
    }
}
