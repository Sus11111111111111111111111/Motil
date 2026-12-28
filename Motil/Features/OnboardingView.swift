import SwiftUI

struct OnboardingView: View {
    private enum Step: Int, CaseIterable { case welcome, baby, about, conditions, medicines, timer, permissions, plan }

    @Environment(AppStore.self) private var store
    @State private var step = Step.welcome
    @State private var profile = Profile()
    @State private var baby = Baby(birthDate: Date())
    @State private var forBaby = false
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
                    Button { move(-1) } label: { Icon("chevron-left", size: 20).frame(width: 44, height: 44) }.buttonStyle(.plain).accessibilityLabel(tr("Back"))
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
            Button(step == .baby ? tr("Start") : step == .plan ? tr("Start my plan") : (step == .welcome ? tr("Get started") : (step == .permissions ? tr("Make my plan") : tr("Continue")))) {
                if step == .baby { store.save(baby) } else if step == .plan { profile.waterGoal = profile.suggestedWater; store.finishOnboarding(profile: profile, conditionIDs: orderedPicks, medications: medications) } else { addOther(); move(1) }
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
            case .upToDate: signInNote = tr("You're signed in. There's nothing saved in this account yet, so let's set up Motil.")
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
            case "babypage": forBaby = true; baby = Baby(birthDate: Day.adding(-9, to: Date())); step = .baby
            case "about": profile.age = 12; profile.fiberGroup = .women; step = .about
            case "plan": profile.name = tr("Sam"); profile.age = 12; profile.fiberGroup = .women; picked = ["fissure-acute", "constipation"]; step = .plan
            default: break
            }
        }
        #endif
    }

    private var signInRow: some View {
        VStack(spacing: 8) {
            if let signInNote { Text(signInNote).font(.app(.footnote)).foregroundStyle(.muted).multilineTextAlignment(.center) }
            if store.cloud.status == .syncing {
                Text(tr("Getting your logs")).font(.app(.subheadline)).foregroundStyle(.muted).frame(minHeight: 44)
            } else if !store.cloud.isSignedIn {
                Button(tr("Already use Motil? Sign in with Google")) {
                    isSigningIn = true
                    Task {
                        signInNote = await store.cloud.signIn()
                        isSigningIn = false
                    }
                }
                .buttonStyle(QuietButtonStyle())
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
        withAnimation {
            var next = step.rawValue + by
            // The baby's page is the whole setup for a baby, and nobody else sees it.
            if next == Step.baby.rawValue && !forBaby { next += by }
            step = Step(rawValue: next) ?? step
        }
    }

    @ViewBuilder private var content: some View {
        switch step {
        case .welcome: welcome
        case .baby: babyPage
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
            heading(tr("Know your gut"), tr("Motil tracks what goes in, what comes out, and how it feels, then builds a plan around you."))
            LanguagePicker()
            if store.data.baby == nil {
                Text(tr("Who is it for?")).font(.app(.headline))
                PillPicker(options: [(false, tr("Me, or a child of 3 or older")), (true, tr("A baby, 2 or under"))], selection: $forBaby)
            } else {
                Button(tr("Back to your baby")) { store.show(baby: true) }.buttonStyle(QuietButtonStyle())
            }
            BulletList(items: [tr("Shorter, easier bathroom visits"), tr("A forecast built from what you eat"), tr("A daily plan while you heal")], symbol: "check", tint: Theme.good)
            Text(tr("For any age. Under 18, use it together with a parent or guardian. Motil gives general information and doesn't replace medical care. In an emergency, call your local emergency number."))
                .font(.app(.footnote)).foregroundStyle(.muted)
        }
    }

    private var babyPage: some View {
        VStack(alignment: .leading, spacing: 20) {
            heading(tr("Your baby"), tr("The birth date sets what's normal, what helps and when to call a doctor."))
            BabyFields(baby: $baby)
            Text(tr("Motil can't examine your baby. If you're worried, call your child's doctor.")).font(.app(.footnote)).foregroundStyle(.muted)
        }
    }

    private var about: some View {
        VStack(alignment: .leading, spacing: 20) {
            heading(tr("About you"), tr("Age and sex set your fiber goal."))
            Card {
                VStack(alignment: .leading, spacing: 16) {
                    InputField(tr("First name (optional)"), text: $profile.name).textContentType(.givenName)
                    Text(tr("Sex")).font(.app(.headline))
                    PillPicker(options: FiberGroup.choices.map { ($0, $0.title) }, selection: $profile.fiberGroup)
                    Hairline()
                    Text(tr("Age")).font(.app(.headline))
                    Ruler(title: tr("Age"), value: $profile.age, range: Profile.ages)
                }
            }
            if profile.isMinor {
                Card {
                    VStack(alignment: .leading, spacing: 6) {
                        PanelTitle(text: tr("Do this one together"))
                        Text(tr("Ask a parent or guardian to set this up with you. Motil will use goals for your age and tell you to call a doctor sooner than it would an adult."))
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
            heading(name.isEmpty ? tr("Your plan is ready") : tr("\(name), your plan is ready"),
                    plan.goals.isEmpty ? tr("A few daily habits that keep most guts happy.") : tr("Built from what you told us. Small steps, most days."))
            ForEach(Array(plan.goals.enumerated()), id: \.element.id) { index, goal in
                VStack(alignment: .leading, spacing: 10) {
                    Text(goal.name).font(.app(.title2))
                    Text(goal.outlook).font(.app(.subheadline, .semibold))
                    if let focus = goal.focus {
                        Text(tr("First: \(focus.title.lowercased()). \(focus.detail)")).font(.app(.subheadline, .medium))
                    } else {
                        Text(goal.note).font(.app(.subheadline, .medium))
                    }
                    if goal.needsClinician { Text(tr("This one needs a clinician. The plan helps in between visits.")).font(.app(.subheadline, .medium)) }
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .onWash([Wash.lagoon, .periwinkle, .rose][index % 3], radius: Theme.corner)
            }
            Card {
                VStack(alignment: .leading, spacing: 18) {
                    PanelTitle(text: tr("Every day"), note: tr("\(plan.steps.count) steps"))
                    ForEach(PlanMoment.allCases) { moment in
                        let steps = plan.steps(at: moment)
                        if !steps.isEmpty {
                            VStack(alignment: .leading, spacing: 12) {
                                MonoLabel(text: moment.title)
                                ForEach(steps) { step in
                                    HStack(alignment: .top, spacing: 14) {
                                        Icon(step.symbol, size: 17).frame(width: 34, height: 34)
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
                    Text(tr("One step counts")).font(.app(.title3))
                    Text(tr("You don't have to do it all. Tick off what you manage, and Motil will cheer you on and keep track of what helps."))
                        .font(.app(.subheadline)).foregroundStyle(.muted)
                }
            }
            if profile.isMinor { ForEach(orderedPicks.filter { ["warts", "sti"].contains($0) }, id: \.self) { MinorNote(conditionID: $0) } }
            PlanNote(minor: plan.forMinor)
        }
    }

    private var conditions: some View {
        VStack(alignment: .leading, spacing: 20) {
            heading(tr("Dealing with anything?"), tr("Pick what a clinician has told you, or what you're treating now. You'll get a plan for each. Skip this if none fit."))
            ForEach(ConditionInfo.Group.allCases) { group in
                Text(group.title).font(.app(.headline))
                FlowLayout {
                    ForEach(ConditionLibrary.all.filter { $0.group == group && isShown($0) }) { info in
                        Chip(title: info.name, selected: picked.contains(info.id)) {
                            if picked.contains(info.id) { picked.remove(info.id) } else { picked.insert(info.id) }
                        }
                    }
                    if group == .anorectal && !showAllConditions {
                        Chip(title: tr("Show all"), selected: false) { showAllConditions = true }
                    }
                }
            }
            Text(tr("Start dates are set to today. You can change them, and add other conditions, in Care.")).font(.app(.footnote)).foregroundStyle(.muted)
        }
    }

    private var medicines: some View {
        let suggested = Set(orderedPicks.flatMap(MedicationLibrary.common(for:)))
        return VStack(alignment: .leading, spacing: 20) {
            heading(tr("Using any medicine?"), tr("Include creams, ointments, antiseptics like Betadine, tablets and supplements. Skip this if you use none."))
            if !suggested.isEmpty { medicineGroup(tr("Often used for what you picked")) { suggested.contains($0.id) } }
            medicineGroup(tr("Creams and antiseptics")) { MedicationLibrary.topical.contains($0.id) && !suggested.contains($0.id) }
            medicineGroup(tr("Medicines you take")) { !MedicationLibrary.topical.contains($0.id) && !suggested.contains($0.id) }
            Text(tr("Something else")).font(.app(.headline))
            Card {
                HStack(spacing: 10) {
                    InputField(tr("Name on the label"), text: $newMed).submitLabel(.done).onSubmit(addOther)
                    Button(tr("Add"), action: addOther).buttonStyle(QuietButtonStyle()).disabled(newMed.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            FlowLayout {
                ForEach(otherMeds, id: \.self) { name in
                    Chip(title: name, selected: true) { otherMeds.removeAll { $0 == name } }
                }
            }
            if profile.isMinor {
                Text(tr("Under 18, check with a doctor or pharmacist before using any medicine, creams included.")).font(.app(.footnote, .semibold))
            }
            Text(tr("This only records what you already use. It isn't a suggestion to start anything. Add directions, start dates and reminders in Care."))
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
            heading(tr("Keep it short"), tr("Sitting for a long time puts pressure on the veins around the anus. Surgeons suggest about 5 minutes, and no more than 10."))
            Card { VStack(spacing: 16) { TimeLimitSteppers(nudge: $profile.nudgeMinutes, limit: $profile.limitMinutes) } }
        }
    }

    private var permissions: some View {
        VStack(alignment: .leading, spacing: 20) {
            heading(tr("Two helpful extras"), tr("Both are optional, and you can change them later."))
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    IconText(tr("Notifications"), icon: "bell", size: 19).font(.app(.headline))
                    Text(tr("Needed for timer alerts while your phone is locked, medicine reminders and your daily check-in.")).font(.app(.subheadline)).foregroundStyle(.muted)
                    Button(notificationsOn ? tr("Allowed") : tr("Allow notifications")) {
                        Task { notificationsOn = await store.notifications.requestPermission() }
                    }
                    .buttonStyle(QuietButtonStyle())
                    .disabled(notificationsOn)
                }
            }
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    IconText(tr("Apple Health"), icon: "heart", size: 19).font(.app(.headline))
                    if HealthService.isAllowedBySigning {
                        Text(tr("Reads heart rate, sleep, steps, water, fiber and gut symptoms to show what goes with better days. You choose which ones on the next screen.")).font(.app(.subheadline)).foregroundStyle(.muted)
                        Button(profile.healthOn ? tr("Connected") : tr("Use Apple Health data")) {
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
