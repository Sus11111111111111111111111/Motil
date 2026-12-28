import Foundation
import HealthKit

/// Reads from Apple Health and never writes to it.
final class HealthService {
    private let store = HKHealthStore()
    private let heartRate = HKQuantityType(.heartRate)
    private let resting = HKQuantityType(.restingHeartRate)
    private let perMinute = HKUnit.count().unitDivided(by: .minute())

    static var signingProblem: String { tr("This copy of Motil was signed without Apple Health access, so iOS blocks it. Sign it again with a certificate whose provisioning profile includes HealthKit, and keep the app's entitlements. Everything else in Motil still works.") }

    /// False when the signing profile inside the app leaves out Health. iOS then refuses every request without asking.
    /// Simulator and App Store copies have no profile file, so they count as allowed.
    static let isAllowedBySigning: Bool = {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let profile = try? Data(contentsOf: url) else { return true }
        return SigningProfile.allowsHealth(profile)
    }()

    private struct Daily {
        var metric: HealthMetric
        var type: HKQuantityType
        var unit: HKUnit
        /// Totals are added up over the day. Everything else is averaged.
        var isTotal: Bool
    }

    private lazy var daily: [Daily] = [
        Daily(metric: .steps, type: HKQuantityType(.stepCount), unit: .count(), isTotal: true),
        Daily(metric: .exercise, type: HKQuantityType(.appleExerciseTime), unit: .minute(), isTotal: true),
        Daily(metric: .energy, type: HKQuantityType(.activeEnergyBurned), unit: .kilocalorie(), isTotal: true),
        Daily(metric: .water, type: HKQuantityType(.dietaryWater), unit: .liter(), isTotal: true),
        Daily(metric: .fiber, type: HKQuantityType(.dietaryFiber), unit: .gram(), isTotal: true),
        Daily(metric: .caffeine, type: HKQuantityType(.dietaryCaffeine), unit: .gramUnit(with: .milli), isTotal: true),
        Daily(metric: .restingHeart, type: resting, unit: perMinute, isTotal: false),
        Daily(metric: .variability, type: HKQuantityType(.heartRateVariabilitySDNN), unit: .secondUnit(with: .milli), isTotal: false),
        Daily(metric: .breathing, type: HKQuantityType(.respiratoryRate), unit: perMinute, isTotal: false),
        Daily(metric: .temperature, type: HKQuantityType(.bodyTemperature), unit: .degreeCelsius(), isTotal: false),
        Daily(metric: .weight, type: HKQuantityType(.bodyMass), unit: .gramUnit(with: .kilo), isTotal: false),
    ]

    private let sleep = HKCategoryType(.sleepAnalysis)
    private var symptoms: [(name: String, type: HKCategoryType)] { [
        (tr("Constipation"), HKCategoryType(.constipation)), (tr("Diarrhea"), HKCategoryType(.diarrhea)),
        (tr("Bloating"), HKCategoryType(.bloating)), (tr("Belly cramps"), HKCategoryType(.abdominalCramps)),
        (tr("Nausea"), HKCategoryType(.nausea)), (tr("Vomiting"), HKCategoryType(.vomiting)),
        (tr("Heartburn"), HKCategoryType(.heartburn)),
    ] }

    /// Returns nil once iOS has accepted the request, or a sentence saying why it didn't.
    /// iOS never says which kinds the person allowed, so missing data simply shows up as no data.
    func requestAccess(everything: Bool) async -> String? {
        guard HKHealthStore.isHealthDataAvailable() else { return tr("Apple Health isn't available on this device.") }
        guard Self.isAllowedBySigning else { return Self.signingProblem }
        var types: Set<HKObjectType> = [heartRate, resting]
        if everything {
            daily.forEach { types.insert($0.type) }
            symptoms.forEach { types.insert($0.type) }
            types.insert(sleep)
        }
        do {
            try await store.requestAuthorization(toShare: [], read: types)
            return nil
        } catch {
            let reason = error.localizedDescription
            return reason.localizedCaseInsensitiveContains("entitlement") ? Self.signingProblem : tr("Apple Health couldn't connect. iOS said: \(reason)")
        }
    }

    /// Compares readings during a session with the quiet hour before it.
    func heartSummary(from start: Date, to end: Date) async -> HeartSummary? {
        guard HKHealthStore.isHealthDataAvailable() else { return nil }
        // Stop three minutes early so the walk to the bathroom isn't counted as "usual".
        let before = await values(heartRate, from: start.addingTimeInterval(-3600), to: start.addingTimeInterval(-180))
        let during = await values(heartRate, from: start, to: end.addingTimeInterval(60))
        let rest = await values(resting, from: start.addingTimeInterval(-7 * 86400), to: end).last
        return StrainEstimator.summarize(before: before, during: during, resting: rest)
    }

    private func values(_ type: HKQuantityType, from start: Date, to end: Date) async -> [Double] {
        let window = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
        let query = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: type, predicate: window)],
            sortDescriptors: [SortDescriptor(\.startDate)])
        let samples = (try? await query.result(for: store)) ?? []
        return samples.map { $0.quantity.doubleValue(for: perMinute) }
    }

    // MARK: Daily data

    func days(_ count: Int, now: Date = Date(), calendar: Calendar = .app) async -> [HealthDay] {
        guard HKHealthStore.isHealthDataAvailable() else { return [] }
        let start = calendar.startOfDay(for: Day.adding(-(count - 1), to: now, calendar))
        var found: [String: HealthDay] = [:]
        func edit(_ date: Date, _ change: (inout HealthDay) -> Void) {
            let key = Day.key(date, calendar)
            change(&found[key, default: HealthDay(day: key)])
        }

        for item in daily {
            // iOS merges iPhone and Apple Watch readings here, so steps aren't counted twice.
            let query = HKStatisticsCollectionQueryDescriptor(
                predicate: .quantitySample(type: item.type, predicate: HKQuery.predicateForSamples(withStart: start, end: now)),
                options: item.isTotal ? .cumulativeSum : .discreteAverage,
                anchorDate: start, intervalComponents: DateComponents(day: 1))
            guard let result = try? await query.result(for: store) else { continue }
            for statistic in result.statistics() {
                guard let quantity = item.isTotal ? statistic.sumQuantity() : statistic.averageQuantity() else { continue }
                edit(statistic.startDate) { $0.values[item.metric] = quantity.doubleValue(for: item.unit) }
            }
        }

        let asleep = Set(HKCategoryValueSleepAnalysis.allAsleepValues.map(\.rawValue))
        let nights = await categories(sleep, from: start, to: now).filter { asleep.contains($0.value) }
        // A phone and a watch can both record the same night, so overlapping stretches are merged.
        for (key, stretches) in Dictionary(grouping: nights, by: { Day.key($0.endDate, calendar) }) {
            let hours = SleepMath.merged(stretches.map { ($0.startDate, $0.endDate) }) / 3600
            found[key, default: HealthDay(day: key)].values[.sleep] = hours
        }
        for symptom in symptoms {
            for sample in await categories(symptom.type, from: start, to: now) where sample.value != HKCategoryValueSeverity.notPresent.rawValue {
                edit(sample.startDate) { $0.symptoms.append(symptom.name) }
            }
        }
        return found.values.sorted { $0.day < $1.day }
    }

    private func categories(_ type: HKCategoryType, from start: Date, to end: Date) async -> [HKCategorySample] {
        let query = HKSampleQueryDescriptor(
            predicates: [.categorySample(type: type, predicate: HKQuery.predicateForSamples(withStart: start, end: end))],
            sortDescriptors: [SortDescriptor(\.startDate)])
        return (try? await query.result(for: store)) ?? []
    }
}
