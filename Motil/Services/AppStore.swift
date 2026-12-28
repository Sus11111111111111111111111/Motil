import Foundation
import Observation

/// The single source of truth. Every change is written to disk straight away.
@MainActor
@Observable
final class AppStore {
    enum Flow: Equatable {
        case session
        case log(StoolLog, isNew: Bool)
        case result(UUID)
    }

    private(set) var data = AppData()
    /// The full-screen timer, log and result steps. Nil when none is showing.
    var flow: Flow?
    var notice: String?
    /// Read fresh from Apple Health each time the app opens. Never saved.
    private(set) var healthDays: [HealthDay] = []

    @ObservationIgnored private let storage: Storage?
    @ObservationIgnored private var canSave = false
    @ObservationIgnored let health = HealthService()
    @ObservationIgnored let notifications = NotificationService()
    let cloud = CloudSync()

    init(storage: Storage? = .standard) {
        self.storage = storage
        load()
        cloud.read = { [weak self] in self.flatMap { $0.canSave ? $0.data : nil } }
        cloud.write = { [weak self] in self?.receive($0) ?? false }
    }

    /// For the sample-data mode used by screenshots. Nothing is written to disk.
    init(sample: AppData) {
        storage = nil
        data = sample
        #if DEBUG
        healthDays = SampleData.healthDays()
        cloud.pretendToBeSignedIn()
        #endif
    }

    private func load() {
        guard let storage else { return }
        switch storage.load() {
        case .empty:
            canSave = true
            cloud.dataWasLost(newInstall: true)
        case .loaded(let saved):
            data = saved
            canSave = true
        case .recovered:
            canSave = true
            cloud.dataWasLost(newInstall: false)
            notice = tr("Your saved data couldn't be read, so Motil started fresh. The old file was kept on this device.")
        case .unavailable:
            canSave = false
        }
        if data.activeSession != nil { flow = .session }
    }

    private func change(_ edit: (inout AppData) -> Void) {
        edit(&data)
        guard let storage, canSave else { return }
        do {
            try storage.save(data)
            cloud.dataChanged()
        } catch {
            notice = tr("Your last change couldn't be saved. Check that your device has free space.")
        }
    }

    /// Takes in data merged from the person's other devices. Kept only if it can be saved.
    private func receive(_ merged: AppData) -> Bool {
        guard let storage, canSave, (try? storage.save(merged)) != nil else { return false }
        data = merged
        // The log on screen may have been deleted on another device.
        if case .result(let id) = flow, !merged.stools.contains(where: { $0.id == id }) { flow = nil }
        Task { await notifications.refresh(data) }
        return true
    }

    func becameActive() async {
        if storage != nil && !canSave { load() }
        if canSave { countOpening() }
        if !needsConsent {
            cloud.start()
            Task { await cloud.refreshAccount() }
        }
        await notifications.refresh(data)
        await refreshHealth()
    }

    /// The first opening of the day keeps the streak going, with nothing to tap.
    private func countOpening() {
        var copy = data
        if copy.countOpening() { change { $0 = copy } }
    }

    // MARK: Terms

    /// Nothing goes online before the current terms are accepted.
    var needsConsent: Bool { (storage == nil || canSave) && data.consent == nil }

    func agree(byGuardian: Bool, statistics: Bool) {
        change { $0.consentList.append(Consent(version: Legal.version, date: Date(), byGuardian: byGuardian, language: Language.current.rawValue)) }
        UsageStatistics.isOn = statistics
        cloud.start()
    }

    /// Returns what went wrong, or nil once the account and everything on this device is gone.
    func deleteAccount(password: String) async -> String? {
        if let problem = await cloud.deleteAccount(password: password) { return problem }
        UsageStatistics.isOn = false
        eraseEverything()
        return nil
    }

    // MARK: Language

    private(set) var language = Language.current

    func speak(_ new: Language) {
        guard new != language else { return }
        Language.current = new
        language = new
        Task { await notifications.refresh(data) }
    }

    // MARK: Baby

    func save(_ baby: Baby) {
        change {
            $0.baby = baby
            $0.babyMode = true
        }
        countOpening()
        Task { await notifications.refresh(data) }
    }

    /// Shows the baby's side or the person's own side.
    func show(baby: Bool) { change { $0.babyMode = baby } }

    func save(_ log: DiaperLog) {
        change { data in
            if let i = data.diaperLogs.firstIndex(where: { $0.id == log.id }) { data.diaperLogs[i] = log } else { data.diaperLogs.append(log) }
        }
        Task { await notifications.refresh(data) }
    }

    func save(_ feed: FeedLog) {
        change { data in
            if let i = data.feedLogs.firstIndex(where: { $0.id == feed.id }) { data.feedLogs[i] = feed } else { data.feedLogs.append(feed) }
        }
        Task { await notifications.refresh(data) }
    }

    /// Only one bottle runs at a time.
    func startBottle(at date: Date = Date()) {
        guard data.runningBottle == nil else { return }
        let last = data.feedLogs.filter { $0.kind == .bottle }.max { $0.date < $1.date }?.milliliters
        save(FeedLog(date: date, kind: .bottle, milliliters: last ?? 120, running: true))
    }

    func finishBottle(at date: Date = Date()) {
        guard var bottle = data.runningBottle else { return }
        bottle.running = nil
        bottle.ended = date
        save(bottle)
    }

    func deleteDiaper(_ id: UUID) { change { $0.diaperLogs.removeAll { $0.id == id } } }
    func deleteFeed(_ id: UUID) { change { $0.feedLogs.removeAll { $0.id == id } } }

    func setBabyCondition(_ id: String, _ isOn: Bool) { change { $0.setBabyCondition(id, isOn) } }

    /// Removes the baby with every diaper, feed and condition.
    func removeBaby() {
        change { data in
            data.baby = nil
            data.diapers = nil
            data.feeds = nil
            data.babyConditions = nil
            data.babyMode = nil
            data.planTicks.removeAll { $0.taskID.hasPrefix("baby-") }
        }
    }

    // MARK: Session

    func startSession(at start: Date = Date()) {
        change { $0.activeSession = ActiveSession(start: start) }
        flow = .session
        guard storage != nil else { return } // Sample mode never asks for permission.
        let profile = data.profile
        Task { await notifications.startSession(nudge: profile.nudgeMinutes, limit: profile.limitMinutes, alarm: profile.limitAlarm == true) }
    }

    func cancelSession() {
        change { $0.activeSession = nil }
        notifications.endSession()
        flow = nil
    }

    func finishSession() {
        guard let start = data.activeSession?.start else { flow = nil; return }
        let end = Date()
        // Starts at a neutral type 4, never at the forecast, so the app can't steer the answer.
        let draft = StoolLog(date: end, duration: max(0, end.timeIntervalSince(start)))
        notifications.endSession()
        // The session stays saved until the log is, so closing the app here loses nothing.
        flow = .log(draft, isNew: true)
    }

    func newManualLog() {
        flow = .log(StoolLog(date: Date()), isNew: true)
    }

    // MARK: Logs

    func save(_ log: StoolLog, isNew: Bool) {
        var log = log
        if isNew {
            log.expectedForm = Forecaster.forecast(data, now: log.date).expected
        }
        change { data in
            if let i = data.stools.firstIndex(where: { $0.id == log.id }) { data.stools[i] = log } else { data.stools.append(log) }
            if isNew { data.activeSession = nil }
        }
        flow = isNew ? .result(log.id) : nil
        Task {
            await notifications.refresh(data)
            await fillMissingHeartRates()
        }
    }

    func deleteStool(_ id: UUID) { change { $0.stools.removeAll { $0.id == id } } }

    func checkIn() {
        change { $0.checkIns.append(CheckIn(date: Date())) }
        Task { await notifications.refresh(data) }
    }

    func addFood(_ food: Food, servings: Double, date: Date) {
        change { $0.foods.append(FoodLog(date: date, foodID: food.id, servings: servings)) }
        Task { await notifications.refresh(data) }
    }

    func addCustomFood(_ food: Food) { change { $0.customFoods.append(food) } }
    func deleteFood(_ id: UUID) { change { $0.foods.removeAll { $0.id == id } } }
    func addWater(_ ml: Double) { change { $0.water.append(WaterLog(date: Date(), milliliters: ml)) } }

    func undoWater() {
        change { data in
            if let i = data.water.lastIndex(where: { Calendar.app.isDateInToday($0.date) }) { data.water.remove(at: i) }
        }
    }

    func dismiss(_ alert: HealthAlert) { change { $0.dismissedAlerts.append(alert.id) } }

    // MARK: Care

    func setCondition(_ id: String, _ isOn: Bool) { change { $0.setCondition(id, isOn) } }

    /// Takes one off either list, also the ones older versions let people name themselves.
    func removeCondition(_ id: UUID) {
        change { data in
            data.conditions.removeAll { $0.id == id }
            data.babyCare.removeAll { $0.id == id }
        }
    }

    func save(_ medication: UserMedication) {
        change { data in
            if let i = data.medications.firstIndex(where: { $0.id == medication.id }) { data.medications[i] = medication } else { data.medications.append(medication) }
        }
        Task {
            if !medication.times.isEmpty { await notifications.requestPermission() }
            await notifications.refresh(data)
        }
    }

    func deleteMedication(_ id: UUID) {
        change { data in
            data.medications.removeAll { $0.id == id }
            data.doses.removeAll { $0.medicationID == id }
        }
        Task { await notifications.refresh(data) }
    }

    func toggleDose(_ med: UserMedication, slot: ClockTime?) {
        change { data in
            if let slot, let i = data.doses.firstIndex(where: {
                $0.medicationID == med.id && $0.slot == slot.key && Calendar.app.isDateInToday($0.date)
            }) {
                data.doses.remove(at: i)
            } else {
                data.doses.append(DoseLog(date: Date(), medicationID: med.id, slot: slot?.key))
            }
        }
    }

    // MARK: Profile

    func updateProfile(_ edit: (inout Profile) -> Void) {
        change { edit(&$0.profile) }
        Task { await notifications.refresh(data) }
    }

    func finishOnboarding(profile: Profile, conditionIDs: Set<String>, medications: [UserMedication]) {
        change { data in
            data.profile = profile
            data.profile.onboarded = true
            for id in conditionIDs.sorted() { data.setCondition(id, true) }
            data.medications = medications
            data.babyMode = false
        }
        countOpening()
        Task {
            await notifications.refresh(data)
            await refreshHealth()
        }
    }

    /// The agreement stays when the same person starts over, and goes when the device is for someone else.
    func eraseEverything(keepingAgreement: Bool = false) {
        change { data in
            let consents = data.consents
            data = AppData()
            if keepingAgreement { data.consents = consents }
        }
        healthDays = []
        for url in [Export.fileURL, Export.copyURL] { try? FileManager.default.removeItem(at: url) }
        notifications.endSession()
        flow = nil
        Task { await notifications.refresh(data) }
    }

    /// Someone else signed in on this device. Their logs come from their own account.
    func replaceLogs() {
        eraseEverything()
        cloud.startWithoutOtherLogs()
    }

    // MARK: Derived

    func forecast() -> StoolForecast { Forecaster.forecast(data) }
    var alerts: [HealthAlert] { AlertEngine.alerts(data) }
    var streak: Streak { Streak.compute(data) }

    /// Today's totals, including what other apps saved to Apple Health.
    func healthToday(_ metric: HealthMetric) -> Double {
        healthDays.last { $0.day == Day.key(Date()) }?.values[metric] ?? 0
    }
    var fiberToday: Double { data.fiber(on: Date()) + healthToday(.fiber) }
    var waterToday: Double { data.waterTotal(on: Date()) + healthToday(.water) * 1000 }

    // MARK: Apple Health

    /// Returns what went wrong, so the screen that asked can show it. An alert here would be hidden behind the Settings sheet.
    func connectHealth(everything: Bool) async -> String? {
        let problem = await health.requestAccess(everything: everything)
        updateProfile {
            $0.healthOn = problem == nil
            $0.healthAll = everything && problem == nil
        }
        if problem == nil { await refreshHealth() }
        return problem
    }

    func disconnectHealth() {
        updateProfile { $0.healthOn = false; $0.healthAll = false }
        healthDays = []
    }

    func refreshHealth() async {
        guard storage != nil else { return }
        await fillMissingHeartRates()
        let wanted = data.profile.healthOn && data.profile.healthAll == true
        let days = wanted ? await health.days(90) : []
        // The person may have switched it off while the data was loading.
        healthDays = data.profile.healthAll == true ? days : []
    }

    /// Watch readings can reach the phone late, so recent sessions are checked again each time the app opens.
    func fillMissingHeartRates() async {
        guard data.profile.healthOn else { return }
        let recent = data.stools.filter { $0.duration != nil && Date().timeIntervalSince($0.date) < 2 * 86400 }
        for log in recent {
            guard let end = log.duration, end < 2 * 3600 else { continue }
            guard let summary = await health.heartSummary(from: log.start, to: log.date) else { continue }
            if summary.sampleCount > (log.heart?.sampleCount ?? 0) {
                change { data in
                    if let i = data.stools.firstIndex(where: { $0.id == log.id }) { data.stools[i].heart = summary }
                }
            }
        }
    }
}
