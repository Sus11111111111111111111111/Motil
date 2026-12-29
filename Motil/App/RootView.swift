import SwiftUI

struct RootView: View {
    enum Tab: String, CaseIterable, Identifiable {
        case today, food, trends, care
        var id: String { rawValue }
        func title(baby: Bool) -> String {
            switch self {
            case .today: return tr("Today")
            case .food: return baby ? tr("Feeding") : tr("Food")
            case .trends: return tr("Trends")
            case .care: return tr("Care")
            }
        }
    }

    @Environment(AppStore.self) private var store
    @State private var tab = RootView.initialTab
    @State private var showSettings = false

    var body: some View {
        #if DEBUG
        switch UserDefaults.standard.string(forKey: "screen") {
        case "medicines", "welcome", "about", "conditions", "babypage": OnboardingView()
        case "settings": SettingsView()
        case "addfood": AddFoodView()
        case "newfood": CreateFoodView(name: tr("Lentil soup"))
        case "guides": NavigationStack { GuideListView(list: ConditionLibrary.all, group: .anorectal) }
        case "choose": ChooseConditionsView()
        case "guide": NavigationStack { GuideView(info: ConditionLibrary.byID["lactose"]!) }
        case "medicine": MedicationEditView(existing: store.data.medications.first)
        case "history": NavigationStack { HistoryView() }
        case "lactose": NavigationStack { LactoseGuideView(start: 0) }
        case "babysetup": BabySetupView(baby: Baby(birthDate: Day.adding(-120, to: Date())))
        case "diaper":
            if let baby = store.data.baby { DiaperView(log: DiaperLog(date: Date(), stool: .soft, color: .white), baby: baby) }
        case "feed": FeedView(feed: FeedLog(date: Date(), kind: .bottle, milliliters: 120))
        case "babyguide":
            if let baby = store.data.baby, let info = BabyLibrary.everything.first(where: { $0.id == "baby-rash" }) { NavigationStack { GuideView(info: info, months: baby.months()) } }
        case "login": LoginView()
        case "confirmemail": ConfirmEmailView()
        case "consent": ConsentView()
        case "lock": LockCover(isLocked: true)
        case "terms": LegalSheet(document: .terms)
        case "privacy": LegalSheet(document: .privacy)
        case "deleteaccount": DeleteAccountView()
        case "changeemail": ChangeEmailView()
        case "journey": NavigationStack { JourneyView(baby: store.data.isBabyMode) }
        case "babyhelp": NavigationStack { BabyWarningView() }
        case "babyguides":
            if let baby = store.data.baby { NavigationStack { GuideListView(list: BabyLibrary.all(days: baby.days()), months: baby.months(), group: .bowel) } }
        default: main
        }
        #else
        main
        #endif
    }

    @ViewBuilder private var main: some View {
        if store.needsConsent {
            ConsentView()
        } else if store.cloud.needsLogin {
            if store.cloud.hasChecked { LoginView() } else { Backdrop() }
        } else if store.cloud.needsConfirmation {
            ConfirmEmailView()
        } else if store.cloud.isLoading && !store.data.isBabyMode && !store.data.profile.onboarded {
            // Someone who already has logs shouldn't be asked to set up again.
            VStack(spacing: 16) {
                GutPicture(figure: .adult, showsLabel: false).frame(maxWidth: 320)
                Text(tr("Getting your logs")).font(.app(.headline)).foregroundStyle(Theme.ink)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background { Backdrop() }
        } else if store.data.isBabyMode || store.data.profile.onboarded {
            NavigationStack {
                Group {
                    if store.data.isBabyMode, let baby = store.data.baby {
                        switch tab {
                        case .today: BabyTodayView(baby: baby)
                        case .food: BabyFeedingView(baby: baby)
                        case .trends: BabyTrendsView(baby: baby)
                        case .care: BabyCareView(baby: baby)
                        }
                    } else {
                        switch tab {
                        case .today: TodayView()
                        case .food: FoodView()
                        case .trends: TrendsView()
                        case .care: CareView()
                        }
                    }
                }
                .safeAreaInset(edge: .top, spacing: 0) {
                    TopBar(tab: $tab, isBaby: store.data.isBabyMode, name: (store.data.isBabyMode ? store.data.baby?.name : nil) ?? store.data.profile.name, reading: reading) { showSettings = true }
                }
                .toolbar(.hidden, for: .navigationBar)
            }
            .sheet(isPresented: $showSettings) { SettingsView().panelSheet() }
            .fullScreenCover(isPresented: flowShown) { FlowView().spoken() }
            .dialog(tr("Something went wrong"), isPresented: noticeShown, message: store.notice ?? "", cancel: tr("OK"))
            #if DEBUG
            .task { openDebugScreen() }
            #endif
        } else {
            OnboardingView()
        }
    }

    /// The live line in the corner of the iPad layout.
    private var reading: String {
        let streak = store.streak.current
        if store.data.isBabyMode, let baby = store.data.baby { return tr("\(baby.age()) · \(streak)-day streak") }
        return tr("\(Int(store.forecast().transitHours.rounded())) h transit · \(streak)-day streak")
    }

    private var flowShown: Binding<Bool> {
        Binding(get: { store.flow != nil }, set: { if !$0 { store.flow = nil } })
    }

    private var noticeShown: Binding<Bool> {
        Binding(get: { store.notice != nil }, set: { if !$0 { store.notice = nil } })
    }

    private static var initialTab: Tab {
        #if DEBUG
        if let name = UserDefaults.standard.string(forKey: "screen"), let tab = Tab(rawValue: name == "bottle" ? "food" : name) { return tab }
        #endif
        return .today
    }

    #if DEBUG
    private func openDebugScreen() {
        switch UserDefaults.standard.string(forKey: "screen") {
        case "session": store.startSession()
        case "wrapup": store.startSession(at: Date(timeIntervalSinceNow: -6 * 60 - 42))
        case "over": store.startSession(at: Date(timeIntervalSinceNow: -12 * 60 - 8))
        case "log": store.newManualLog()
        case "bottle": store.startBottle(at: Date(timeIntervalSinceNow: -7 * 60 - 24))
        case "result": if let last = store.data.movements.last { store.flow = .result(last.id) }
        default: break
        }
    }
    #endif
}

/// The floating pills from the design. They take the place of a tab bar.
private struct TopBar: View {
    @Environment(\.layout) private var layout
    @Binding var tab: RootView.Tab
    var isBaby: Bool
    var name: String
    var reading: String
    var openSettings: () -> Void

    var body: some View {
        HStack(spacing: 6) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) { mark; pills }
                HStack(spacing: 6) { pills }
                ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 6) { pills } }
            }
            Spacer(minLength: 0)
            if layout != .phone { StatusPill(text: reading).frame(minHeight: 44) }
            Button(action: openSettings) { profile }
                .buttonStyle(.plain)
                .accessibilityLabel(tr("Settings"))
        }
        .frame(maxWidth: 1400)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, layout.margin)
        .padding(.top, layout == .phone ? 6 : 14)
        .padding(.bottom, 14)
        .background {
            LinearGradient(stops: [
                Gradient.Stop(color: Theme.canvas, location: 0),
                Gradient.Stop(color: Theme.canvas.opacity(0.92), location: 0.7),
                Gradient.Stop(color: Theme.canvas.opacity(0), location: 1),
            ], startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea(edges: .top)
        }
        // Four pills have to fit in one row, so they stop growing at a comfortable size.
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .sensoryFeedback(.selection, trigger: tab)
    }

    private var profile: some View {
        HStack(spacing: 10) {
            Group {
                if let initial = name.trimmingCharacters(in: .whitespaces).first {
                    Text(String(initial).uppercased()).font(.app(.headline)).foregroundStyle(.white)
                } else {
                    Icon("user", size: 18).foregroundStyle(.white)
                }
            }
            .frame(width: 34, height: 34)
            .background(LinearGradient(colors: [Color(hex: 0x7A8494), Theme.ink], startPoint: .top, endPoint: .bottom), in: Circle())
            .padding(5)
            if layout != .phone && !name.trimmingCharacters(in: .whitespaces).isEmpty {
                Text(name).font(.app(.footnote, .semibold)).foregroundStyle(Theme.ink).lineLimit(1).padding(.trailing, 16)
            }
        }
        .background(Color.white.opacity(0.94), in: Capsule())
        .overlay(Capsule().strokeBorder(Theme.hairline, lineWidth: 1))
        .contentShape(Capsule())
    }

    private var mark: some View {
        PulseGlyph()
            .stroke(Theme.ink, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
            .frame(width: 18, height: 18)
            .frame(width: 44, height: 44)
            .background(Color.white.opacity(0.98), in: Circle())
            .overlay(Circle().strokeBorder(Theme.hairline, lineWidth: 1))
            .accessibilityHidden(true)
    }

    private var pills: some View {
        ForEach(RootView.Tab.allCases) { item in
            let on = item == tab
            Button { tab = item } label: {
                Text(item.title(baby: isBaby))
                    .font(.app(.footnote, on ? .semibold : .medium))
                    .fixedSize()
                    .foregroundStyle(on ? Color.white : Theme.muted)
                    .padding(.horizontal, layout == .phone ? 13 : 18)
                    .frame(minHeight: 44)
                    .background(on ? Theme.ink : Color.white.opacity(0.92), in: Capsule())
                    .overlay(Capsule().strokeBorder(Theme.hairline, lineWidth: on ? 0 : 1))
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(on ? .isSelected : [])
        }
    }
}

/// The small heartbeat mark from the design.
struct PulseGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        let s = rect.width / 16
        let points: [(CGFloat, CGFloat)] = [(1.5, 8.5), (4.5, 8.5), (6.2, 4.2), (8.4, 11.8), (10.4, 6.8), (11.6, 8.5), (14.5, 8.5)]
        var path = Path()
        for (i, p) in points.enumerated() {
            let point = CGPoint(x: p.0 * s, y: p.1 * s)
            if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        return path
    }
}

/// Timer, then log, then result, all in one cover so steps never race each other.
struct FlowView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        Group {
            switch store.flow {
            case .session: SessionView()
            case .log(let draft, let isNew): StoolLogView(log: draft, isNew: isNew)
            case .result(let id): ResultView(logID: id)
            case nil: Color.clear
            }
        }
        .interactiveDismissDisabled()
    }
}
