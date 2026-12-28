import Foundation
import HealthKit

/// Reads heart rate only. Nothing is written to Apple Health.
final class HealthService {
    private let store = HKHealthStore()
    private let heartRate = HKQuantityType(.heartRate)
    private let resting = HKQuantityType(.restingHeartRate)
    private let perMinute = HKUnit.count().unitDivided(by: .minute())

    static let signingProblem = "This copy of Motil was signed without Apple Health access. Tools like Sideloadly usually leave it out with a free Apple Account, so iOS blocks it. Everything except heart rate still works."

    /// False when the signing profile inside the app leaves out Health. iOS then refuses every request without asking.
    /// Simulator and App Store copies have no profile file, so they count as allowed.
    static let isAllowedBySigning: Bool = {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let profile = try? Data(contentsOf: url) else { return true }
        return SigningProfile.allowsHealth(profile)
    }()

    /// Returns nil once iOS has accepted the request, or a sentence saying why it didn't.
    func requestAccess() async -> String? {
        guard HKHealthStore.isHealthDataAvailable() else { return "Apple Health isn't available on this device." }
        guard Self.isAllowedBySigning else { return Self.signingProblem }
        do {
            try await store.requestAuthorization(toShare: [], read: [heartRate, resting])
            return nil
        } catch {
            let reason = error.localizedDescription
            return reason.localizedCaseInsensitiveContains("entitlement") ? Self.signingProblem : "Apple Health couldn't connect. iOS said: \(reason)"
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
}
