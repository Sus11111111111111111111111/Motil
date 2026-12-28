import SwiftUI

struct OnboardingView: View {
    private enum Step: Int, CaseIterable { case welcome, baby, about, conditions, medicines, timer, permissions }

    @Environment(AppStore.self) private var store
    @State private var step = Step.welcome
    @State private var profile = Profile()
    @State private var baby = Baby(birthDate: Date())
    @State private var forBaby = false
    @State private var notificationsOn = false
    @State private var picked: Set<String> = []
    @State private var pickedMeds: Set<String> = []
    @State private var otherMeds: [String] = []
    @State private var newMed = ""
    @State private var healthProblem: String?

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
            Button(step == .baby || step == .permissions ? tr("Start") : (step == .welcome ? tr("Get started") : tr("Continue"))) {
                if step == .baby { store.save(baby) } else if step == .permissions { profile.waterGoal = profile.suggestedWater; store.finishOnboarding(profile: profile, conditionIDs: picked, medications: medications) } else { addOther(); move(1) }
            }
            .buttonStyle(PrimaryButtonStyle())
            // Sex sets the fiber goal, and a baby needs a guardian's agreement.
            .disabled(isStuck)
            .opacity(isStuck ? 0.35 : 1)
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
        }
        .foregroundStyle(Theme.ink)
        .background { Backdrop() }
        #if DEBUG
        .onAppear {
            switch UserDefaults.standard.string(forKey: "screen") {
            case "medicines": pickedMeds = ["povidone"]; step = .medicines
            case "babypage": forBaby = true; baby = Baby(birthDate: Day.adding(-9, to: Date())); step = .baby
            case "conditions": picked = ["lactose"]; step = .conditions
            case "about": profile.age = 12; profile.fiberGroup = .women; step = .about
            default: break
            }
        }
        #endif
    }

    private var isStuck: Bool {
        step == .about && profile.fiberGroup == .unspecified || step == .baby && baby.guardianAgreed == nil
    }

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
        }
    }

    private func heading(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.app(.largeTitle, .regular)).accessibilityAddTraits(.isHeader)
            Text(detail).foregroundStyle(.muted)
        }
    }

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 20) {
            GutPicture(figure: forBaby ? .baby : .adult, showsLabel: false).frame(maxHeight: 360).frame(maxWidth: .infinity).padding(.top, -10)
            heading(tr("Know your gut"), tr("Motil tracks what goes in, what comes out, and how it feels, and shows you the pattern."))
            LanguagePicker()
            if store.data.baby == nil {
                Text(tr("Who is it for?")).font(.app(.headline))
                PillPicker(options: [(false, tr("Me, or a child of 3 or older")), (true, tr("A baby, 2 or under"))], selection: $forBaby)
            } else {
                Button(tr("Back to your baby")) { store.show(baby: true) }.buttonStyle(QuietButtonStyle())
            }
            BulletList(items: [tr("Shorter, easier bathroom visits"), tr("A forecast built from what you eat"), tr("Reminders for the medicines you use")], symbol: "check", tint: Theme.good)
            Text(tr("For any age. Under 18, use it together with a parent or guardian. Motil gives general information and doesn't replace medical care. In an emergency, call your local emergency number."))
                .font(.app(.footnote)).foregroundStyle(.muted)
        }
    }

    private var babyPage: some View {
        VStack(alignment: .leading, spacing: 20) {
            heading(tr("Your baby"), tr("The birth date sets what's normal, what helps and when to call a doctor."))
            BabyFields(baby: $baby)
            GuardianCheck(baby: $baby)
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

    private var conditions: some View {
        VStack(alignment: .leading, spacing: 20) {
            heading(tr("Has a doctor told you about any of these?"), tr("Motil uses your answer to keep the right guides close, mark foods to watch and predict your stool. Skip this if none fit."))
            ConditionChips(list: ConditionLibrary.all(minor: profile.isMinor), common: ConditionLibrary.common, isOn: picked.contains) { id, isOn in
                if isOn { picked.insert(id) } else { picked.remove(id) }
            }
            Text(tr("Pick only what a doctor has told you. Motil doesn't decide what anyone has.")).font(.app(.footnote)).foregroundStyle(.muted)
        }
    }

    private var medicines: some View {
        VStack(alignment: .leading, spacing: 20) {
            heading(tr("Using any medicine?"), tr("Include creams, ointments, antiseptics like Betadine, tablets and supplements. Skip this if you use none."))
            medicineGroup(tr("Creams and antiseptics")) { MedicationLibrary.topical.contains($0.id) }
            medicineGroup(tr("Medicines you take")) { !MedicationLibrary.topical.contains($0.id) }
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
