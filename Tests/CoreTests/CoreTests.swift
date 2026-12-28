import XCTest
@testable import MotilCore

final class CoreTests: XCTestCase {
    var cal = Calendar(identifier: .gregorian)
    var now = Date()

    override func setUp() {
        cal.timeZone = TimeZone(identifier: "UTC")!
        now = cal.date(from: DateComponents(year: 2026, month: 3, day: 20, hour: 12))!
    }
    func hoursAgo(_ h: Double) -> Date { now.addingTimeInterval(-h * 3600) }
    func stool(_ h: Double, _ form: StoolForm = .smooth, _ edit: (inout StoolLog) -> Void = { _ in }) -> StoolLog {
        var s = StoolLog(date: hoursAgo(h), duration: 240, form: form); edit(&s); return s
    }
    func titles(_ d: AppData) -> [String] { AlertEngine.alerts(d, now: now, calendar: cal).map(\.title) }

    // MARK: Library integrity

    func testEveryReferenceResolves() {
        for c in ConditionLibrary.all + [ConditionLibrary.other] {
            for t in c.tasks { XCTAssertNotNil(CareTasks.byID[t], "\(c.id): \(t)") }
            for s in c.sources { XCTAssertNotNil(Sources.byID[s], "\(c.id): \(s)") }
            for m in MedicationLibrary.common(for: c.id) { XCTAssertNotNil(MedicationLibrary.byID[m], "\(c.id): \(m)") }
            XCTAssertFalse(c.seeDoctor.isEmpty)
        }
        for m in MedicationLibrary.all { for s in m.sources { XCTAssertNotNil(Sources.byID[s], "\(m.id): \(s)") } }
        for t in Tips.all { if let s = t.source { XCTAssertNotNil(Sources.byID[s], t.id) } }
        for s in Sources.all { XCTAssertNotNil(URL(string: s.url), s.id) }
        for r in Residue.allCases { XCTAssertTrue(FoodLibrary.all.contains { $0.residue == r }, r.rawValue) }
    }

    func testConditionIDsAreUniqueAndEveryAnalConditionHasStages() {
        XCTAssertEqual(Set(ConditionLibrary.all.map(\.id)).count, ConditionLibrary.all.count)
        XCTAssertTrue(ConditionLibrary.common.allSatisfy { ConditionLibrary.byID[$0] != nil })
        for id in RecoveryStages.byID.keys { XCTAssertNotNil(ConditionLibrary.byID[id], id) }
        for c in ConditionLibrary.all where c.group == .anorectal {
            let stages = RecoveryStages.stages(for: c.id)
            XCTAssertGreaterThanOrEqual(stages.count, 3, c.id)
            XCTAssertEqual(Set(stages.map(\.id)).count, stages.count, c.id)
            let days = stages.compactMap(\.fromDay)
            // Timed stages only where there is a sourced range, and they stay inside it.
            if case .heals(let range) = c.course {
                XCTAssertEqual(days.count, stages.count, c.id)
                XCTAssertEqual(days, days.sorted(), c.id); XCTAssertEqual(days.first, 0, c.id)
                XCTAssertLessThanOrEqual(days.last!, range.upperBound, c.id)
            } else { XCTAssertTrue(days.isEmpty, c.id) }
        }
    }

    func testStageFollowsTimeAndSetbacksHoldItBack() {
        let c = UserCondition(conditionID: "fistulotomy", startDate: hoursAgo(24 * 22))
        XCTAssertEqual(RecoveryStages.currentIndex(c, setbacks: 0, now: now, calendar: cal), 2)
        XCTAssertEqual(RecoveryStages.currentIndex(c, setbacks: 3, now: now, calendar: cal), 1)
        XCTAssertNil(RecoveryStages.currentIndex(UserCondition(conditionID: "seton", startDate: now), setbacks: 0, now: now, calendar: cal))
    }

    func testMedicineLibraryCoversCreamsAndAntiseptics() {
        XCTAssertEqual(MedicationLibrary.byID.count, MedicationLibrary.all.count)
        for id in MedicationLibrary.topical { XCTAssertNotNil(MedicationLibrary.byID[id], id) }
        var d = AppData()
        d.medications = [UserMedication(medicationID: "povidone", name: "Betadine", startDate: hoursAgo(24 * 8))]
        XCTAssertNotNil(d.courseNotice(d.medications[0], now: now, calendar: cal))
        d.medications[0].startDate = hoursAgo(24 * 3)
        XCTAssertNil(d.courseNotice(d.medications[0], now: now, calendar: cal))
    }

    func testDataSavedBeforeTheAlarmSettingStillLoads() throws {
        var d = AppData(); d.profile.limitAlarm = true; d.profile.age = 41
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(d)) as! [String: Any]
        var profile = json["profile"] as! [String: Any]
        XCTAssertNotNil(profile.removeValue(forKey: "limitAlarm"))
        json["profile"] = profile
        let old = try JSONDecoder().decode(AppData.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertEqual(old.profile.age, 41)
        XCTAssertNil(old.profile.limitAlarm)
    }

    func testSigningProfileTellsWhetherHealthIsAllowed() throws {
        func profile(_ entitlements: [String: Any]) throws -> Data {
            let plist = try PropertyListSerialization.data(fromPropertyList: ["Entitlements": entitlements], format: .xml, options: 0)
            return Data([0x30, 0x82, 0xFF, 0x00]) + plist + Data([0x00, 0xA0, 0xFF])
        }
        XCTAssertTrue(SigningProfile.allowsHealth(try profile(["com.apple.developer.healthkit": true])))
        XCTAssertFalse(SigningProfile.allowsHealth(try profile(["get-task-allow": true])))
        XCTAssertTrue(SigningProfile.allowsHealth(Data([1, 2, 3])))
    }

    // MARK: Forecast

    func testNoDataGivesTypicalBrownLowConfidence() {
        let f = Forecaster.forecast(AppData(), now: now, calendar: cal)
        XCTAssertEqual(f.form, .smooth)
        XCTAssertEqual(f.confidence, .low)
        XCTAssertEqual(f.colors.first?.color, .brown)
        XCTAssertTrue(f.residues.isEmpty)
    }

    func testPopcornYesterdayPredictsHulls() {
        var d = AppData()
        d.foods = [FoodLog(date: hoursAgo(26), foodID: "popcorn"), FoodLog(date: hoursAgo(25), foodID: "beet")]
        let f = Forecaster.forecast(d, now: now, calendar: cal)
        XCTAssertEqual(f.residues.first?.residue, .popcorn)
        XCTAssertEqual(f.residues.first?.likelihood, .likely)
        XCTAssertTrue(f.colors.contains { $0.color == .red })
    }

    func testFoodJustEatenIsNotExpectedYet() {
        var d = AppData()
        d.foods = [FoodLog(date: hoursAgo(1), foodID: "corn")]
        XCTAssertTrue(Forecaster.forecast(d, now: now, calendar: cal).residues.isEmpty)
    }

    func testPrunesLoosenAndLowFiberFirms() {
        var loose = AppData(); loose.foods = [FoodLog(date: hoursAgo(28), foodID: "prunes", servings: 2)]
        var firm = AppData(); firm.foods = [FoodLog(date: hoursAgo(28), foodID: "whiterice", servings: 2)]
        let a = Forecaster.forecast(loose, now: now, calendar: cal).expected
        let b = Forecaster.forecast(firm, now: now, calendar: cal).expected
        XCTAssertLessThan(b, 4); XCTAssertGreaterThan(a, b)
    }

    func testLactoseOnlyMattersWithIntolerance() {
        var d = AppData(); d.foods = [FoodLog(date: hoursAgo(6), foodID: "milk")]
        let before = Forecaster.forecast(d, now: now, calendar: cal).expected
        d.conditions = [UserCondition(conditionID: "lactose", startDate: hoursAgo(999))]
        XCTAssertGreaterThan(Forecaster.forecast(d, now: now, calendar: cal).expected, before + 0.5)
    }

    func testForecastStaysInScale() {
        var d = AppData()
        d.stools = (1...12).map { stool(Double($0) * 12, .liquid) }
        d.foods = (1...20).map { FoodLog(date: hoursAgo(Double($0) * 2), foodID: "sugarfree", servings: 5) }
        let f = Forecaster.forecast(d, now: now, calendar: cal)
        XCTAssertLessThanOrEqual(f.expected, 7); XCTAssertLessThanOrEqual(f.high, 7)
    }

    func testPersonalTransitNeedsTwoUnambiguousSightings() {
        var d = AppData()
        d.foods = [FoodLog(date: hoursAgo(300), foodID: "corn")]
        d.stools = [stool(280) { $0.residues = [.corn] }]
        XCTAssertNil(Forecaster.personalTransit(d))
        d.foods.append(FoodLog(date: hoursAgo(100), foodID: "corn"))
        d.stools.append(stool(76) { $0.residues = [.corn] })
        d.stools.append(stool(60) { $0.residues = [.corn] }) // second sighting of the same meal is ignored
        XCTAssertEqual(Forecaster.personalTransit(d)!, 22, accuracy: 0.01)
    }

    // MARK: Strain

    func testStrainWithoutHeartRateUsesTheRest() {
        let easy = StrainEstimator.estimate(stool(1))
        XCTAssertEqual(easy.level, .low); XCTAssertFalse(easy.usedHeartRate)
        let hard = StrainEstimator.estimate(stool(1, .hardLumps) { $0.effort = 9; $0.duration = 900 })
        XCTAssertEqual(hard.level, .high)
    }

    func testSingleHeartReadingIsIgnored() {
        let one = stool(1) { $0.heart = HeartSummary(baseline: 60, peak: 120, average: 120, sampleCount: 1) }
        XCTAssertFalse(StrainEstimator.estimate(one).usedHeartRate)
        let many = stool(1) { $0.heart = HeartSummary(baseline: 60, peak: 90, average: 80, sampleCount: 6) }
        XCTAssertTrue(StrainEstimator.estimate(many).usedHeartRate)
        XCTAssertGreaterThan(StrainEstimator.estimate(many).score, StrainEstimator.estimate(one).score)
    }

    func testDiscomfortNoteNeverClaimsPainFromHeartRate() {
        let s = stool(1, .liquid) { $0.heart = HeartSummary(baseline: 60, peak: 90, average: 80, sampleCount: 6) }
        XCTAssertTrue(StrainEstimator.discomfortNote(s)!.contains("If it did hurt"))
        XCTAssertNil(StrainEstimator.discomfortNote(stool(1)))
    }

    func testHeartSummaryNeedsBaseline() {
        XCTAssertNil(StrainEstimator.summarize(before: [], during: [80, 90], resting: nil))
        XCTAssertEqual(StrainEstimator.summarize(before: [], during: [80, 90], resting: 60)?.baseline, 60)
    }

    // MARK: Alerts

    func testBlackStoolIsUrgentUnlessExplained() {
        var d = AppData(); d.stools = [stool(2) { $0.color = .black }]
        XCTAssertEqual(AlertEngine.alerts(d, now: now, calendar: cal).first?.level, .urgent)
        let med = UserMedication(medicationID: "iron", name: "Iron", startDate: hoursAgo(200))
        d.medications = [med]; d.doses = [DoseLog(date: hoursAgo(20), medicationID: med.id)]
        XCTAssertEqual(AlertEngine.alerts(d, now: now, calendar: cal).first?.level, .advice)
    }

    func testExplainedBlackStoolWithFaintnessIsStillAnEmergency() {
        var d = AppData()
        d.foods = [FoodLog(date: hoursAgo(20), foodID: "licorice")]
        d.stools = [stool(2) { $0.color = .black; $0.warningSigns = [.dizzy] }]
        XCTAssertEqual(AlertEngine.alerts(d, now: now, calendar: cal).first?.level, .emergency)
    }

    func testBeetExplainsRedButBleedingDoesNot() {
        var d = AppData(); d.foods = [FoodLog(date: hoursAgo(24), foodID: "beet")]
        d.stools = [stool(2) { $0.color = .red }]
        XCTAssertEqual(AlertEngine.alerts(d, now: now, calendar: cal).map(\.level), [.advice])
        d.stools[0].bleeding = .inBowl
        XCTAssertEqual(AlertEngine.alerts(d, now: now, calendar: cal).first?.level, .urgent)
    }

    func testDiarrheaOverTwoDays() {
        var d = AppData(); d.stools = [2, 14, 30, 49].map { stool($0, .liquid) }
        XCTAssertFalse(titles(d).contains("Diarrhea for more than two days"))
        d.stools.append(stool(55, .mushy))
        XCTAssertTrue(titles(d).contains("Diarrhea for more than two days"))
        d.stools.append(stool(1, .smooth))
        XCTAssertFalse(titles(d).contains("Diarrhea for more than two days"))
    }

    func testHealthyLogHasNoAlertsAndDismissWorks() {
        var d = AppData(); d.stools = [stool(2)]
        XCTAssertTrue(titles(d).isEmpty)
        d.stools = [stool(2) { $0.color = .pale }]
        d.dismissedAlerts = [AlertEngine.alerts(d, now: now, calendar: cal)[0].id]
        XCTAssertTrue(titles(d).isEmpty)
    }

    func testGapAlertOnlyForActiveUsers() {
        var d = AppData(); d.stools = [stool(100)]
        XCTAssertTrue(titles(d).isEmpty)
        d.checkIns = [CheckIn(date: hoursAgo(5))]
        XCTAssertEqual(titles(d), ["4 days without a movement"])
    }

    // MARK: Streak

    func testStreakSurvivesUntilTodayEnds() {
        var d = AppData(); d.stools = [stool(24), stool(48), stool(72)]
        var s = Streak.compute(d, now: now, calendar: cal)
        XCTAssertEqual(s.current, 3); XCTAssertFalse(s.loggedToday)
        d.checkIns = [CheckIn(date: hoursAgo(1))]
        s = Streak.compute(d, now: now, calendar: cal)
        XCTAssertEqual(s.current, 4); XCTAssertTrue(s.loggedToday)
        d.stools = [stool(72), stool(96)]; d.checkIns = []
        s = Streak.compute(d, now: now, calendar: cal)
        XCTAssertEqual(s.current, 0); XCTAssertEqual(s.longest, 2)
    }

    func testStreakAcrossDaylightSaving() {
        cal.timeZone = TimeZone(identifier: "America/New_York")!
        let end = cal.date(from: DateComponents(year: 2026, month: 3, day: 10, hour: 9))!
        var d = AppData()
        d.checkIns = (0..<5).map { CheckIn(date: cal.date(byAdding: .day, value: -$0, to: end)!) }
        XCTAssertEqual(Streak.compute(d, now: end, calendar: cal).current, 5)
    }

    // MARK: Recovery

    func testHealingWindowAndSetbacks() {
        var d = AppData()
        let c = UserCondition(conditionID: "hemorrhoids", startDate: hoursAgo(24 * 5))
        guard case .window(_, _, _, let left) = RecoveryEngine.status(c, data: d, now: now, calendar: cal).kind else { return XCTFail() }
        XCTAssertEqual(left, 0...9)
        d.stools = [stool(24, .hardLumps), stool(48, .lumpy)]
        let s = RecoveryEngine.status(c, data: d, now: now, calendar: cal)
        guard case .window(_, _, _, let later) = s.kind else { return XCTFail() }
        XCTAssertEqual(later, 0...11); XCTAssertEqual(s.setbacks, 2)
    }

    func testOverdueAndClinicianDateWins() {
        var c = UserCondition(conditionID: "hemorrhoids", startDate: hoursAgo(24 * 40))
        guard case .overdue = RecoveryEngine.status(c, data: AppData(), now: now, calendar: cal).kind else { return XCTFail() }
        c.clinicianDate = now.addingTimeInterval(10 * 86400)
        let s = RecoveryEngine.status(c, data: AppData(), now: now, calendar: cal)
        guard case .window(_, _, _, let left) = s.kind else { return XCTFail() }
        XCTAssertEqual(left, 10...10); XCTAssertTrue(s.fromClinician)
    }

    func testChronicConditionsNeverGetAnEndDate() {
        for id in ["uc", "crohns", "celiac", "ibs-c", "ibs-d", "ibs-m", "cancer", "gerd"] {
            let k = RecoveryEngine.status(UserCondition(conditionID: id, startDate: hoursAgo(9999)), data: AppData(), now: now, calendar: cal).kind
            switch k { case .calm, .none: break; default: XCTFail(id) }
        }
    }

    func testCalmDaysCountFromFirstLogNotDiagnosis() {
        var d = AppData(); d.stools = [stool(24 * 6), stool(24 * 2, .liquid)]
        let c = UserCondition(conditionID: "ibs-d", startDate: hoursAgo(24 * 900))
        XCTAssertEqual(RecoveryEngine.status(c, data: d, now: now, calendar: cal).kind, .calm(days: 2, best: 4))
    }

    // MARK: Medicine

    func testAdherenceCountsOnlyDueDoses() {
        var d = AppData()
        let med = UserMedication(medicationID: "ccb", name: "Diltiazem", times: [ClockTime(hour: 8, minute: 0), ClockTime(hour: 20, minute: 0)], startDate: hoursAgo(28))
        d.medications = [med]
        // Started 08:00 yesterday: due are 08:00 and 20:00 yesterday, 08:00 today.
        XCTAssertEqual(d.adherence(med, now: now, calendar: cal), Adherence(taken: 0, due: 3))
        d.doses = [DoseLog(date: hoursAgo(4), medicationID: med.id, slot: "08:00")]
        XCTAssertEqual(d.adherence(med, now: now, calendar: cal), Adherence(taken: 1, due: 3))
    }

    func testSelfCareLimitNotice() {
        let med = UserMedication(medicationID: "hydrocortisone", name: "HC", startDate: hoursAgo(24 * 8))
        XCTAssertNotNil(AppData().courseNotice(med, now: now, calendar: cal))
        var prescribed = med; prescribed.courseDays = 14
        XCTAssertEqual(AppData().courseNotice(prescribed, now: now, calendar: cal), "Day 9 of 14")
    }

    // MARK: Score, export, storage

    func testScoreNeedsThreeLogsAndRanksSensibly() {
        var d = AppData(); d.stools = [stool(1), stool(25)]
        XCTAssertNil(GutScore.compute(d, now: now))
        d.stools.append(stool(49))
        let good = GutScore.compute(d, now: now)!.total
        d.stools = d.stools.map { var s = $0; s.form = .hardLumps; s.pain = 7; s.duration = 1200; return s }
        XCTAssertGreaterThan(good, 90); XCTAssertLessThan(GutScore.compute(d, now: now)!.total, 45)
    }

    func testCSVEscapes() {
        XCTAssertEqual(Export.escape("a,\"b\""), "\"a,\"\"b\"\"\"")
        XCTAssertEqual(Export.escape("=1+1"), "'=1+1")
        var d = AppData(); d.stools = [stool(1) { $0.note = "line\nbreak" }]
        XCTAssertTrue(Export.csv(d).contains("\"line\nbreak\""))
    }

    func testStorageRoundTripAndDamagedFileIsKept() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let store = Storage(url: dir.appendingPathComponent("data.json"))
        guard case .empty = store.load() else { return XCTFail() }
        var d = AppData(); d.profile.name = "Test"
        d.stools = [stool(2) { $0.residues = [.corn]; $0.heart = HeartSummary(baseline: 60, peak: 80, average: 70, sampleCount: 3) }]
        try store.save(d)
        guard case .loaded(let back) = store.load() else { return XCTFail() }
        XCTAssertEqual(back.stools.first?.residues, [.corn]); XCTAssertEqual(back.profile, d.profile)
        try Data("not json".utf8).write(to: store.url)
        guard case .recovered(let backup) = store.load() else { return XCTFail() }
        XCTAssertEqual(try Data(contentsOf: backup), Data("not json".utf8))
        try FileManager.default.removeItem(at: dir)
    }

    func testPatternsFindALooseningFood() {
        var d = AppData()
        for i in 0..<12 {
            let h = Double(i) * 48 + 2
            let spicy = i % 3 == 0
            d.stools.append(stool(h, spicy ? .mushy : .smooth))
            if spicy { d.foods.append(FoodLog(date: hoursAgo(h + 20), foodID: "spicy")) }
        }
        let p = Insights.patterns(d)
        XCTAssertEqual(p.map(\.name), ["Spicy dish"]); XCTAssertGreaterThan(p[0].difference, 1)
    }
}
