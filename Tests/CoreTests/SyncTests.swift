import XCTest
@testable import MotilCore

/// Stands in for the server: keeps the newest version of each record.
private final class Cloud { var records: [String: SyncRecord] = [:] }

private struct Device {
    var data = AppData()
    var known: [String: String] = [:]

    mutating func pull(_ cloud: Cloud) { Sync.apply(cloud.records.values.sorted { $0.key < $1.key }, to: &data, known: &known) }
    mutating func push(_ cloud: Cloud) {
        for change in Sync.changes(data, known: known) {
            cloud.records[change.key] = change
            known[change.key] = change.json
        }
    }
    mutating func sync(_ cloud: Cloud) { pull(cloud); push(cloud) }
    /// Saving to disk and loading again must not look like an edit.
    mutating func restart() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathComponent("data.json")
        try Storage(url: url).save(data)
        guard case .loaded(let loaded) = Storage(url: url).load() else { return XCTFail("didn't load") }
        data = loaded
    }
}

final class SyncTests: XCTestCase {
    private func filled() -> AppData {
        var data = AppData()
        data.profile.onboarded = true
        data.profile.name = "Sam"
        data.profile.healthOn = true
        data.profile.limitAlarm = true
        data.stools = [StoolLog(date: Date(timeIntervalSince1970: 1_790_000_000.123456), duration: 312.7, note: "a/b \"quoted\" é",
                                heart: HeartSummary(baseline: 60, peak: 90, average: 70, sampleCount: 5))]
        data.foods = [FoodLog(date: Date(), foodID: "oats", servings: 1.5)]
        data.water = [WaterLog(date: Date(), milliliters: 250)]
        data.customFoods = [Food(id: "custom/1", name: "Soup", serving: "1 bowl", group: FoodLibrary.all[0].group, fiber: 3)]
        data.conditions = [UserCondition(conditionID: "hemorrhoids", startDate: Date())]
        let med = UserMedication(medicationID: "povidone", name: "Betadine", times: [ClockTime(hour: 8, minute: 0)], startDate: Date())
        data.medications = [med]
        data.doses = [DoseLog(date: Date(), medicationID: med.id, slot: "08:00")]
        data.planTicks = [PlanTick(day: "2026-12-28", taskID: "sitz")]
        data.checkIns = [CheckIn(date: Date())]
        data.dismissedAlerts = ["blood-2026-12-28"]
        data.activeSession = ActiveSession(start: Date())
        return data
    }

    func testNewDeviceGetsEverythingExceptAppleHealthAndPermissions() {
        let cloud = Cloud()
        var phone = Device(data: filled()), pad = Device()
        phone.sync(cloud)
        XCTAssertFalse(cloud.records.values.contains { $0.json?.contains("heart") == true || $0.json?.contains("baseline") == true })
        pad.sync(cloud)
        XCTAssertEqual(Sync.records(pad.data), Sync.records(phone.data))
        XCTAssertEqual(pad.data.profile.name, "Sam")
        XCTAssertTrue(pad.data.profile.onboarded)
        XCTAssertFalse(pad.data.profile.healthOn)
        XCTAssertNil(pad.data.profile.limitAlarm)
        XCTAssertNil(pad.data.stools[0].heart)
        XCTAssertNil(pad.data.activeSession)
        XCTAssertEqual(pad.data.stools[0].note, "a/b \"quoted\" é")
        // The phone keeps what's its own.
        phone.pull(cloud)
        XCTAssertNotNil(phone.data.stools[0].heart)
        XCTAssertTrue(phone.data.profile.healthOn)
        XCTAssertNotNil(phone.data.activeSession)
    }

    func testNothingIsSentAgainAfterRestart() throws {
        let cloud = Cloud()
        var phone = Device(data: filled()), pad = Device()
        phone.sync(cloud); pad.sync(cloud)
        try phone.restart(); try pad.restart()
        XCTAssertEqual(Sync.changes(phone.data, known: phone.known), [])
        XCTAssertEqual(Sync.changes(pad.data, known: pad.known), [])
    }

    func testEditsAndDeletesTravelBothWays() {
        let cloud = Cloud()
        var phone = Device(data: filled()), pad = Device()
        phone.sync(cloud); pad.sync(cloud)
        pad.data.stools[0].pain = 7
        pad.data.water.removeAll()
        phone.data.foods.append(FoodLog(date: Date(), foodID: "rice"))
        pad.sync(cloud); phone.sync(cloud); pad.sync(cloud)
        XCTAssertEqual(phone.data.stools[0].pain, 7)
        XCTAssertNotNil(phone.data.stools[0].heart)
        XCTAssertTrue(phone.data.water.isEmpty)
        XCTAssertEqual(pad.data.foods.count, 2)
        XCTAssertEqual(Sync.records(pad.data), Sync.records(phone.data))
    }

    func testUnsentEditSurvivesAnIncomingOne() {
        let cloud = Cloud()
        var phone = Device(data: filled()), pad = Device()
        phone.sync(cloud); pad.sync(cloud)
        pad.data.profile.name = "Pad"; pad.sync(cloud)
        phone.data.profile.name = "Phone" // Edited offline.
        phone.sync(cloud); pad.sync(cloud)
        XCTAssertEqual(phone.data.profile.name, "Phone")
        XCTAssertEqual(pad.data.profile.name, "Phone")
    }

    func testTickCanBeSwitchedOffAndOnAgain() {
        let cloud = Cloud()
        var phone = Device(data: filled()), pad = Device()
        phone.sync(cloud); pad.sync(cloud)
        let tick = phone.data.planTicks[0]
        phone.data.planTicks = []; phone.sync(cloud); pad.sync(cloud)
        XCTAssertTrue(pad.data.planTicks.isEmpty)
        pad.data.planTicks = [tick]; pad.sync(cloud); phone.sync(cloud)
        XCTAssertEqual(phone.data.planTicks, [tick])
    }

    func testTwoDevicesSetUpSeparatelyDontGetDoubles() {
        let cloud = Cloud()
        var phone = Device(data: filled()), pad = Device(data: filled())
        phone.sync(cloud); pad.sync(cloud); phone.sync(cloud)
        for data in [phone.data, pad.data] {
            XCTAssertEqual(data.conditions.count, 1)
            XCTAssertEqual(data.medications.count, 1)
            XCTAssertEqual(data.stools.count, 2)
            XCTAssertEqual(data.doses.count, 2)
            XCTAssertTrue(data.doses.allSatisfy { $0.medicationID == data.medications[0].id })
        }
        XCTAssertEqual(Sync.records(pad.data), Sync.records(phone.data))
    }

    func testEraseReachesOtherDevicesButNotANewSetup() {
        let cloud = Cloud()
        var phone = Device(data: filled()), pad = Device()
        phone.sync(cloud); pad.sync(cloud)
        phone.data = AppData(); phone.sync(cloud); pad.sync(cloud)
        XCTAssertTrue(cloud.records.values.allSatisfy { $0.json == nil })
        XCTAssertEqual(Sync.records(pad.data), [:])
        XCTAssertFalse(pad.data.profile.onboarded)
        var fresh = Device(data: filled())
        fresh.sync(cloud)
        XCTAssertEqual(fresh.data.profile.name, "Sam")
        XCTAssertEqual(fresh.data.stools.count, 1)
    }

    func testLosingTheFileHereNeverDeletesTheCloudCopy() {
        let cloud = Cloud()
        var phone = Device(data: filled())
        phone.sync(cloud)
        let before = cloud.records
        phone = Device() // The app forgets what it knew when its file can't be read.
        XCTAssertEqual(Sync.changes(phone.data, known: phone.known), [])
        phone.sync(cloud)
        XCTAssertEqual(cloud.records, before)
        XCTAssertEqual(phone.data.stools.count, 1)
    }

    func testUnreadableRecordsAreLeftAlone() {
        var pad = Device()
        Sync.apply([SyncRecord(key: "stool.x", json: "{\"new\":1}"), SyncRecord(key: "future.1", json: "{}")], to: &pad.data, known: &pad.known)
        XCTAssertEqual(pad.known, [:])
        XCTAssertEqual(Sync.changes(pad.data, known: pad.known), [])
    }

    func testKeysAreSafeDocumentNames() {
        XCTAssertEqual(Sync.key("customFood", "a/b c"), "customFood.a%2Fb%20c")
    }

    func testAYearOfLogsMergesQuickly() {
        var data = filled()
        data.water = (0..<4000).map { WaterLog(date: Date(timeIntervalSince1970: Double($0) * 7000), milliliters: 250) }
        let cloud = Cloud()
        var phone = Device(data: data), pad = Device()
        let start = Date()
        phone.sync(cloud); pad.sync(cloud)
        XCTAssertEqual(pad.data.water.count, 4000)
        XCTAssertLessThan(Date().timeIntervalSince(start), 10)
    }
}
