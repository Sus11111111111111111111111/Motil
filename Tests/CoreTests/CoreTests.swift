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

    // MARK: Ages, plan, motivation and Apple Health

    private func log(_ hoursAgo: Double, _ form: StoolForm, now: Date, edit: (inout StoolLog) -> Void = { _ in }) -> StoolLog {
        var log = StoolLog(date: now.addingTimeInterval(-hoursAgo * 3600), form: form)
        edit(&log)
        return log
    }

    func testFiberGoalFollowsAgeAndSex() {
        let expected: [(Int, FiberGroup, Double)] = [(3, .men, 14), (6, .women, 17), (6, .men, 20), (12, .women, 22), (12, .men, 25),
                                                     (16, .women, 25), (16, .men, 31), (18, .men, 31), (25, .women, 28), (25, .men, 34), (40, .men, 31), (60, .women, 22)]
        for (age, sex, grams) in expected {
            var p = Profile()
            p.age = age
            p.fiberGroup = sex
            XCTAssertEqual(p.fiberGoal, grams, "\(age) \(sex)")
        }
        XCTAssertEqual(FiberGroup.choices, [.women, .men])
    }

    func testChildrenAreSentToADoctorSooner() {
        let now = Date()
        var d = AppData()
        d.stools = [log(27, .liquid, now: now), log(2, .liquid, now: now)]
        XCTAssertFalse(AlertEngine.alerts(d, now: now).contains { $0.title.contains("Diarrhea") })
        d.profile.age = 9
        XCTAssertTrue(AlertEngine.alerts(d, now: now).contains { $0.title.contains("more than a day") && $0.level == .urgent })
        d.stools = [log(2, .smooth, now: now) { $0.bleeding = .onPaper }]
        XCTAssertEqual(AlertEngine.alerts(d, now: now).first?.level, .urgent)
        d.profile.age = 30
        XCTAssertEqual(AlertEngine.alerts(d, now: now).first?.level, .advice)
    }

    func testPlanCoversEveryConditionAndEveryStepHasAPlace() {
        XCTAssertEqual(CarePlan.make(profile: Profile(), conditions: []).steps.map(\.id), CarePlan.basics)
        for info in ConditionLibrary.all {
            let plan = CarePlan.make(profile: Profile(), conditions: [UserCondition(conditionID: info.id, startDate: Date())])
            XCTAssertEqual(plan.goals.count, 1)
            XCTAssertFalse(plan.steps.isEmpty, info.id)
            XCTAssertEqual(PlanMoment.allCases.flatMap { plan.steps(at: $0) }.count, plan.steps.count, info.id)
        }
        let both = CarePlan.make(profile: Profile(), conditions: ["fissure-acute", "constipation"].map { UserCondition(conditionID: $0, startDate: Date()) })
        XCTAssertEqual(Set(both.steps.map(\.id)).count, both.steps.count)
        XCTAssertEqual(CarePlan.span(5...7), "5 to 7 days")
        XCTAssertEqual(CarePlan.span(28...56), "4 to 8 weeks")
    }

    func testEncouragementNeverTalksOverAWarning() {
        let now = Date()
        var d = AppData()
        XCTAssertEqual(Cheer.today(d, now: now).title, "Start with one small thing")
        d.stools = [log(3, .hardLumps, now: now) { $0.pain = 6 }]
        XCTAssertTrue(Cheer.today(d, now: now).title.contains("rough"))
        d.stools = [log(3, .smooth, now: now) { $0.bleeding = .inBowl }]
        XCTAssertTrue(Cheer.today(d, now: now).title.contains("checked"))
    }

    func testOverlappingSleepIsCountedOnce() {
        let t = Date(timeIntervalSince1970: 0)
        func at(_ hours: Double) -> Date { t.addingTimeInterval(hours * 3600) }
        XCTAssertEqual(SleepMath.merged([(at(0), at(7)), (at(1), at(6)), (at(6.5), at(8))]) / 3600, 8, accuracy: 0.001)
        XCTAssertEqual(SleepMath.merged([(at(3), at(4)), (at(0), at(2))]) / 3600, 3, accuracy: 0.001)
    }

    func testHealthLinksNeedEnoughDaysAndAClearGap() {
        let now = Date()
        let days = (0..<12).map { HealthDay(day: Day.key(Day.adding(-$0, to: now)), values: [.sleep: $0 % 2 == 0 ? 8 : 5]) }
        let logs = (0..<12).map { StoolLog(date: Day.adding(-$0, to: now), form: $0 % 2 == 0 ? .smooth : .hardLumps) }
        let link = HealthInsights.links(days, movements: logs).first
        XCTAssertEqual(link?.metric, .sleep)
        XCTAssertEqual(link?.withMore, 1)
        XCTAssertEqual(link?.withLess, 0)
        XCTAssertTrue(HealthInsights.links(days, movements: Array(logs.prefix(6))).isEmpty)
    }
}

final class LookTests: XCTestCase {
    private static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    func testEveryIconExists() throws {
        let folder = Self.root.appendingPathComponent("Motil/Assets.xcassets/Icons")
        var names = Set(CareTasks.all.map(\.symbol))
        let files = FileManager.default.enumerator(at: Self.root.appendingPathComponent("Motil"), includingPropertiesForKeys: nil)!.compactMap { $0 as? URL }
        for file in files where file.pathExtension == "swift" {
            let text = try String(contentsOf: file, encoding: .utf8)
            for pattern in [#/Icon\("([a-z0-9-]+)"/#, #/(?:icon|symbol): "([a-z0-9-]+)"/#, #/round\("([a-z0-9-]+)"/#] {
                for match in text.matches(of: pattern) { names.insert(String(match.1)) }
            }
        }
        XCTAssertGreaterThan(names.count, 40)
        for name in names {
            XCTAssertTrue(FileManager.default.fileExists(atPath: folder.appendingPathComponent("icon-\(name).imageset/\(name).svg").path), "missing \(name)")
        }
    }

    func testMonthsLineUpWithTheirWeekdays() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Riyadh")!
        calendar.locale = Locale(identifier: "en_US")
        calendar.firstWeekday = 1
        let day = calendar.date(from: DateComponents(year: 2026, month: 12, day: 28, hour: 14, minute: 5))!
        let cells = Month.cells(of: day, calendar) // December 1, 2026 is a Tuesday.
        XCTAssertEqual(cells.prefix { $0 == nil }.count, 2)
        XCTAssertEqual(cells.compactMap { $0 }.count, 31)
        XCTAssertEqual(Month.weekdays(calendar), ["S", "M", "T", "W", "T", "F", "S"])
        calendar.firstWeekday = 7 // Saturday, as in much of the Middle East.
        XCTAssertEqual(Month.cells(of: day, calendar).prefix { $0 == nil }.count, 3)
        let moved = Month.moving(day, to: cells[4]!, calendar)
        XCTAssertEqual(calendar.dateComponents([.day, .hour, .minute], from: moved), DateComponents(day: 3, hour: 14, minute: 5))
    }
}

final class BabyTests: XCTestCase {
    private let cal = Calendar.app
    private let now = Calendar.app.date(from: DateComponents(year: 2026, month: 12, day: 28, hour: 15))!
    private func baby(days: Int, milk: Milk = .formula) -> Baby { Baby(birthDate: cal.date(byAdding: .day, value: -days, to: cal.startOfDay(for: now))!, milk: milk) }
    private func ago(_ hours: Double) -> Date { now.addingTimeInterval(-hours * 3600) }
    private func levels(_ log: DiaperLog, days: Int) -> [HealthAlert.Level] { BabyAlerts.alerts(for: log, baby: baby(days: days), calendar: cal).map(\.level) }

    func testStagesFollowAge() {
        XCTAssertEqual([0, 4, 5, 27, 28, 170, 200, 370, 1000].map { baby(days: $0).stage(at: now) },
                       [.firstDays, .firstDays, .newborn, .newborn, .youngInfant, .youngInfant, .olderInfant, .toddler, .toddler])
        XCTAssertFalse(Baby(birthDate: Baby.earliestBirth(now)).hasOutgrown(at: now))
        XCTAssertTrue(baby(days: 1100).hasOutgrown(at: now))
        XCTAssertEqual([0, 3, 9].map(BabyDay.expectedWet), [1, 4, 6])
    }

    func testOrdinaryDiapersStayQuiet() {
        for stool in [BabyStool.loose, .soft] { for color in [BabyColor.mustard, .tan, .brown, .green] {
            XCTAssertEqual(levels(DiaperLog(date: now, stool: stool, color: color), days: 60), [])
        } }
        XCTAssertEqual(levels(DiaperLog(date: now, stool: .meconium, color: .black), days: 1), [])
        XCTAssertEqual(levels(DiaperLog(date: now), days: 60), [])
    }

    func testWarningSigns() {
        XCTAssertEqual(levels(DiaperLog(date: now, signs: [.fever]), days: 40), [.emergency])
        XCTAssertEqual(levels(DiaperLog(date: now, signs: [.fever]), days: 200), [.urgent])
        XCTAssertEqual(levels(DiaperLog(date: now, signs: [.greenVomit]), days: 200), [.emergency])
        XCTAssertEqual(levels(DiaperLog(date: now, signs: [.sleepy]), days: 200), [.emergency])
        XCTAssertEqual(levels(DiaperLog(date: now, stool: .soft, blood: .mixed, signs: [.cryingBouts]), days: 250).max(), .emergency)
        XCTAssertEqual(levels(DiaperLog(date: now, stool: .soft, color: .white), days: 30), [.urgent])
        XCTAssertEqual(levels(DiaperLog(date: now, stool: .soft, color: .black), days: 30), [.urgent])
        XCTAssertEqual(levels(DiaperLog(date: now, stool: .soft, blood: .streak), days: 30), [.urgent])
        XCTAssertEqual(levels(DiaperLog(date: now, stool: .pellets), days: 10), [.urgent])
        XCTAssertEqual(levels(DiaperLog(date: now, stool: .pellets), days: 100), [.advice])
    }

    func testPatterns() {
        var data = AppData()
        data.baby = baby(days: 100)
        data.diaperLogs = [DiaperLog(date: ago(7)), DiaperLog(date: ago(7), stool: .soft)]
        XCTAssertEqual(BabyAlerts.alerts(data, now: now, calendar: cal).map(\.title), [tr("No wet diaper for \(7) hours")])
        data.diaperLogs = [DiaperLog(date: ago(40), stool: .soft)] // More likely forgotten than dry.
        XCTAssertEqual(BabyAlerts.alerts(data, now: now, calendar: cal), [])
        data.diaperLogs = (1...3).map { DiaperLog(date: ago(Double($0)), stool: .watery) }
        XCTAssertEqual(BabyAlerts.alerts(data, now: now, calendar: cal).map(\.level), [.advice])
        data.baby = baby(days: 50)
        XCTAssertEqual(BabyAlerts.alerts(data, now: now, calendar: cal).map(\.level), [.urgent])
        // A week between soft stools is fine at the breast, but not with formula at five weeks.
        data.diaperLogs = [DiaperLog(date: ago(24 * 5), stool: .soft), DiaperLog(date: ago(1))]
        data.baby = baby(days: 80, milk: .breast)
        XCTAssertEqual(BabyAlerts.alerts(data, now: now, calendar: cal), [])
        data.baby = baby(days: 35)
        XCTAssertEqual(BabyAlerts.alerts(data, now: now, calendar: cal).map(\.level), [.urgent])
        data.baby = baby(days: 3)
        data.diaperLogs = [DiaperLog(date: ago(2))]
        XCTAssertEqual(BabyAlerts.alerts(data, now: now, calendar: cal).map(\.level), [.urgent])
    }

    func testLactoseFollowsAge() {
        let saved = UserCondition(conditionID: "baby-lactose-newborn", startDate: now)
        XCTAssertEqual(BabyLibrary.info(for: saved, days: 10).id, "baby-lactose-newborn")
        XCTAssertEqual(BabyLibrary.info(for: saved, days: 90).id, "baby-lactose-infant")
        for days in [5, 90] { XCTAssertEqual(BabyLibrary.all(days: days).filter { $0.id.contains("lactose") }.count, 1) }
        let own = UserCondition(conditionID: "lactose", startDate: now)
        XCTAssertNotEqual(ConditionLibrary.info(for: own, minor: true).summary, ConditionLibrary.info(for: own).summary)
        XCTAssertEqual(ConditionLibrary.all(minor: true).count, ConditionLibrary.all.count)
    }

    func testBabyLibraryIsComplete() {
        XCTAssertEqual(Set(BabyLibrary.everything.map(\.id)).count, BabyLibrary.everything.count)
        for info in BabyLibrary.everything + [ConditionLibrary.info(for: UserCondition(conditionID: "lactose", startDate: now), minor: true)] {
            for task in info.tasks { XCTAssertTrue(BabyTasks.byID[task] != nil || CareTasks.byID[task] != nil, "\(info.id): \(task)") }
            for source in info.sources { XCTAssertNotNil(Sources.byID[source], "\(info.id): \(source)") }
            XCTAssertFalse(info.seeDoctor.isEmpty)
        }
        for source in BabyStage.sources { XCTAssertNotNil(Sources.byID[source]) }
        for stage in BabyStage.allCases { for id in BabyTasks.basics(stage) { XCTAssertNotNil(BabyTasks.byID[id], id) } }
        // Fruit isn't for a baby on milk alone.
        let constipation = [UserCondition(conditionID: "baby-constipation", startDate: now)]
        XCTAssertFalse(BabyTasks.plan(baby(days: 60), constipation, now: now).contains { $0.id == "baby-fruit" })
        XCTAssertTrue(BabyTasks.plan(baby(days: 300), constipation, now: now).contains { $0.id == "baby-fruit" })
    }

    func testBabySyncsAndOldDataLoads() throws {
        var data = AppData()
        data.baby = baby(days: 20)
        data.diaperLogs = [DiaperLog(date: ago(1), stool: .soft)]
        data.feedLogs = [FeedLog(date: ago(2), kind: .bottle, milliliters: 90)]
        data.babyCare = [UserCondition(conditionID: "baby-rash", startDate: ago(20))]
        var other = AppData(), known: [String: String] = [:]
        Sync.apply(Sync.records(data).map { SyncRecord(key: $0.key, json: $0.value) }, to: &other, known: &known)
        XCTAssertEqual(other.baby?.birthDate, data.baby?.birthDate)
        XCTAssertEqual(other.diaperLogs.count, 1); XCTAssertEqual(other.feedLogs.count, 1); XCTAssertEqual(other.babyCare.count, 1)
        XCTAssertTrue(other.isBabyMode)
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(AppData())) as! [String: Any]
        for key in ["baby", "diapers", "feeds", "babyConditions", "babyMode"] { json[key] = nil }
        XCTAssertNoThrow(try JSONDecoder().decode(AppData.self, from: JSONSerialization.data(withJSONObject: json)))
    }

    /// Turning a condition on for yourself never turns it on for the baby, and the other way around.
    func testYourConditionsAndTheBabysAreSeparate() {
        XCTAssertTrue(Set(ConditionLibrary.all.map(\.id)).isDisjoint(with: BabyLibrary.everything.map(\.id)))
        XCTAssertTrue(BabyLibrary.everything.allSatisfy { $0.id.hasPrefix("baby-") })
        var data = AppData()
        data.baby = baby(days: 100)
        data.conditions = [UserCondition(conditionID: "fissure", startDate: now), UserCondition(conditionID: "celiac", startDate: now)]
        XCTAssertTrue(data.babyCare.isEmpty)
        data.babyCare = [UserCondition(conditionID: "baby-reflux", startDate: now)]
        XCTAssertEqual(data.conditions.map(\.conditionID), ["fissure", "celiac"])
        data.conditions = []
        XCTAssertEqual(data.babyCare.map(\.conditionID), ["baby-reflux"])
        var other = AppData(), known: [String: String] = [:]
        data.conditions = [UserCondition(conditionID: "fissure", startDate: now)]
        Sync.apply(Sync.records(data).map { SyncRecord(key: $0.key, json: $0.value) }, to: &other, known: &known)
        XCTAssertEqual(other.conditions.map(\.conditionID), ["fissure"])
        XCTAssertEqual(other.babyCare.map(\.conditionID), ["baby-reflux"])
    }

    func testBabyLibraryHasTheBabyOnlyDiseases() {
        let all = BabyLibrary.everything, sources = Set(Sources.all.map(\.id)), tasks = Set(BabyTasks.all.map(\.id))
        XCTAssertGreaterThanOrEqual(all.count, 40)
        XCTAssertEqual(Set(all.map(\.id)).count, all.count)
        for info in all {
            XCTAssertFalse(info.seeDoctor.isEmpty, info.id)
            for id in info.sources { XCTAssertTrue(sources.contains(id), "\(info.id): \(id)") }
            for id in info.tasks { XCTAssertTrue(tasks.contains(id), "\(info.id): \(id)") }
        }
    }

    func testBottleTimes() throws {
        var bottle = FeedLog(date: ago(1), kind: .bottle, milliliters: 120, running: true)
        XCTAssertNil(bottle.bottleTime)
        var data = AppData()
        data.feedLogs = [bottle]
        XCTAssertEqual(data.runningBottle?.id, bottle.id)
        XCTAssertEqual(BabyDay.on(now, data).milliliters, 0) // Not counted until it's empty.
        XCTAssertTrue(Digestion.feeds(data).isEmpty)
        bottle.running = nil; bottle.ended = bottle.date.addingTimeInterval(18 * 60)
        data.feedLogs = [bottle]
        XCTAssertNil(data.runningBottle)
        XCTAssertEqual(data.usualBottleMinutes, 18)
        XCTAssertEqual(BabyDay.on(now, data).milliliters, 120)
        XCTAssertTrue(Export.babyCSV(data).contains("bottle empty"))
        // Feeds saved by older versions still load.
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(bottle)) as! [String: Any]
        json["ended"] = nil; json["running"] = nil
        XCTAssertNil(try JSONDecoder().decode(FeedLog.self, from: JSONSerialization.data(withJSONObject: json)).ended)
    }

    func testBabyTransitGrowsWithAge() {
        XCTAssertEqual(Digestion.babyTransit(days: 17, milk: .breast), 6.8, accuracy: 0.01)
        XCTAssertEqual(Digestion.babyTransit(days: 113, milk: .breast), 21.8, accuracy: 0.01)
        XCTAssertEqual(Digestion.babyTransit(days: 17, milk: .formula), 13.8, accuracy: 0.01)
        XCTAssertGreaterThan(Digestion.babyTransit(days: 60, milk: .formula), Digestion.babyTransit(days: 60, milk: .breast) - 5)
        XCTAssertLessThanOrEqual(Digestion.babyTransit(days: 900, milk: .formula), 24)
    }

    func testBabyJourneyUsesOnlyTheBabysLogs() {
        var data = AppData()
        data.baby = baby(days: 113)
        data.feedLogs = [FeedLog(date: ago(0.5), kind: .bottle, milliliters: 90)]
        data.foods = [FoodLog(date: ago(1), foodID: "apple")]
        XCTAssertEqual(Digestion.journeys(data, baby: true, now: now).count, 1)
        XCTAssertEqual(Digestion.journeys(data, baby: true, now: now).first?.place(at: now).part, .stomach)
        XCTAssertEqual(Digestion.journeys(data, baby: true, now: now).first?.meal.kind, .formula)
        XCTAssertEqual(Digestion.journeys(data, baby: false, now: now).first?.meal.names.count, 1)
    }

    func testOpeningTheAppCountsOnceADay() {
        var data = AppData()
        XCTAssertFalse(data.countOpening(now: now, calendar: cal)) // Not set up yet.
        data.profile.onboarded = true
        XCTAssertTrue(data.countOpening(now: ago(24), calendar: cal))
        XCTAssertTrue(data.countOpening(now: ago(2), calendar: cal))
        XCTAssertFalse(data.countOpening(now: now, calendar: cal))
        let streak = Streak.compute(data, now: now, calendar: cal)
        XCTAssertEqual(streak.current, 2); XCTAssertTrue(streak.loggedToday)
        XCTAssertFalse(data.hasLogged(on: now, cal)) // The evening reminder still comes.
    }
}

final class DigestionTests: XCTestCase {
    private let now = Calendar.app.date(from: DateComponents(year: 2026, month: 12, day: 28, hour: 15))!
    private func ago(_ hours: Double) -> Date { now.addingTimeInterval(-hours * 3600) }

    func testStopsFollowEachOtherAndAddUp() {
        for kind in [Meal.Kind.solid, .fatty, .drink, .breastMilk, .formula, .babyFood] {
            for total in [4.0, 6.8, 13.8, 28, 72] {
                let stops = Digestion.stops(kind, total: total)
                XCTAssertEqual(stops.map(\.part), GutPart.allCases)
                XCTAssertEqual(stops.last!.end, total, accuracy: 0.001)
                for (a, b) in zip(stops, stops.dropFirst()) { XCTAssertEqual(a.end, b.start, accuracy: 0.0001) }
                for stop in stops { XCTAssertGreaterThan(stop.end, stop.start) }
            }
        }
        XCTAssertGreaterThan(Digestion.stops(.fatty, total: 28)[1].end, Digestion.stops(.drink, total: 28)[1].end)
    }

    func testPlaceMovesOnly() {
        let meal = Meal(id: UUID(), date: now, names: ["Oats"], nutrients: Nutrient.allCases, kind: .solid)
        let journey = Journey(meal: meal, stops: Digestion.stops(.solid, total: 28))
        var last = -1
        for step in 0...280 {
            let place = journey.place(at: now.addingTimeInterval(Double(step) * 360))
            XCTAssertGreaterThanOrEqual(place.part.order, last); last = place.part.order
            XCTAssertTrue((0...1).contains(place.progress))
        }
        XCTAssertEqual(journey.place(at: now.addingTimeInterval(2 * 3600)).part, .stomach)
        XCTAssertEqual(journey.place(at: now.addingTimeInterval(6 * 3600)).part, .ileum)
        XCTAssertTrue(journey.place(at: now.addingTimeInterval(40 * 3600)).isWaiting)
        XCTAssertNil(journey.next(after: now.addingTimeInterval(40 * 3600)))
        XCTAssertEqual(journey.next(after: now.addingTimeInterval(3600))?.part, .duodenum)
    }

    func testMealsGroupAndStoolTakesOnlyWhatWasReady() {
        var data = AppData()
        data.foods = [FoodLog(date: ago(40), foodID: "apple"), FoodLog(date: ago(3), foodID: "coffee"), FoodLog(date: ago(2.6), foodID: "avocado")]
        XCTAssertEqual(Digestion.meals(data).count, 2)
        XCTAssertEqual(Digestion.meals(data).last?.names.count, 2)
        XCTAssertEqual(Digestion.meals(data).last?.kind, .fatty)
        XCTAssertEqual(Digestion.journeys(data, baby: false, now: now).count, 2)
        data.stools = [StoolLog(date: ago(1))]
        let left = Digestion.journeys(data, baby: false, now: now)
        XCTAssertEqual(left.count, 1)
        XCTAssertEqual(left.first?.place(at: now).part, .stomach)
    }

    func testNutrientsHeadTheRightWay() {
        XCTAssertEqual(Nutrient.fat.phase(in: .jejunum), .moving(.lymph))
        XCTAssertEqual(Nutrient.protein.phase(in: .stomach), .preparing)
        XCTAssertEqual(Nutrient.protein.phase(in: .ileum), .moving(.liver))
        for part in GutPart.allCases {
            XCTAssertEqual(Nutrient.fiber.phase(in: part), .staying)
            for nutrient in Nutrient.allCases { XCTAssertFalse(nutrient.detail(in: part).isEmpty); XCTAssertFalse(nutrient.heading(in: part).isEmpty) }
        }
        for food in FoodLibrary.all { XCTAssertTrue(Digestion.nutrients(in: food).contains(.water), food.id) }
    }

    func testMapStaysInsideThePicture() {
        for map in [GutMap.adult, .baby] {
            for part in GutPart.allCases {
                XCTAssertGreaterThan(map.parts[part]?.count ?? 0, 1, part.rawValue)
                for step in 0...20 {
                    let p = map.point(in: part, at: Double(step) / 20)
                    XCTAssertTrue((0...GutMap.width).contains(p.x) && (-5...GutMap.height).contains(p.y), "\(part.rawValue) \(p)")
                }
            }
        }
    }

    func testEveryFrameIsThere() {
        let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Motil/Gut")
        for figure in ["adult", "baby"] {
            for index in 0..<24 { XCTAssertTrue(FileManager.default.fileExists(atPath: folder.appendingPathComponent(String(format: "gut-%@-%02d.webp", figure, index)).path), "\(figure) \(index)") }
        }
    }

    func testSourcesExist() {
        let all = Set(Sources.all.map(\.id))
        for id in Digestion.sources + Digestion.babySources { XCTAssertTrue(all.contains(id), id) }
    }
}

final class ArabicTests: XCTestCase {
    private func text(_ phrase: Phrase) -> String? { Arabic.table[phrase.key].map { phrase.filled($0.text(for: phrase)) } }
    private func blanks(_ text: String) -> Set<String> { Set(text.matches(of: #/\{\d\}/#).map { String($0.0) }) }

    func testEveryTranslationKeepsItsBlanks() {
        XCTAssertGreaterThan(Arabic.table.count, 2100)
        for (key, entry) in Arabic.table {
            switch entry {
            case .one(let text):
                XCTAssertEqual(blanks(text), blanks(key), key)
                XCTAssertFalse(text.trimmingCharacters(in: .whitespaces).isEmpty, key)
            case .plural(let forms):
                XCTAssertTrue(Set(forms.keys).isSubset(of: ["by", "zero", "one", "two", "few", "many", "other"]), key)
                XCTAssertEqual(blanks(forms["other"] ?? ""), blanks(key), key)
            }
        }
    }

    /// Everything that comes from a library, which is most of the medical text.
    func testLibrariesAreTranslated() {
        var keys: [String] = []
        let conditions = ConditionLibrary.all + BabyLibrary.everything + ConditionLibrary.all(minor: true)
        for condition in conditions { keys += [condition.name, condition.summary, condition.courseNote, condition.startLabel] + condition.seeDoctor + condition.tips }
        for medicine in MedicationLibrary.all { keys += [medicine.name] + medicine.howTo + medicine.caution }
        for food in FoodLibrary.all { keys += [food.name] }
        for task in CareTasks.all { keys += [task.title, task.detail] }
        XCTAssertGreaterThan(keys.count, 600)
        for key in keys { XCTAssertNotNil(Arabic.table[key], "not translated: \(key)") }
    }

    func testPlurals() {
        XCTAssertEqual([0, 1, 2, 3, 10, 11, 99, 100, 102, 103].map(Arabic.form),
                       ["zero", "one", "two", "few", "few", "many", "many", "other", "other", "few"])
        XCTAssertEqual(text("\(2) days"), "يومان")
        XCTAssertEqual(text("\(5) days"), "5 أيام")
        XCTAssertEqual(text("\(14) days"), "14 يومًا")
        XCTAssertEqual(text("\(3) to \(14) days"), "3 إلى 14 يومًا")
        XCTAssertEqual(text("\(1) to \(2) weeks"), "أسبوع إلى أسبوعين")
    }

    func testSearchIgnoresSpellingVariants() {
        XCTAssertTrue(Search.matches("إمساك", "امساك"))
        XCTAssertTrue(Search.matches("قهوة", "قهوه"))
        XCTAssertFalse(Search.matches("قهوة", "شاي"))
    }
}
