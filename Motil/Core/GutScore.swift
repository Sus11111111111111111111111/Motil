import Foundation

/// A simple weekly summary built from the person's own logs. It is the app's own scale, not a clinical score.
struct GutScore: Equatable {
    struct Part: Equatable, Identifiable {
        var name: String
        var value: Double
        var weight: Double
        var id: String { name }
    }
    var total: Int
    var parts: [Part]

    var label: String { total >= 80 ? tr("In balance") : (total >= 60 ? tr("Fairly steady") : (total >= 40 ? tr("Off balance") : tr("Needs attention"))) }

    static let minimumLogs = 3

    static func compute(_ data: AppData, now: Date = Date()) -> GutScore? {
        let week = data.stools.filter { $0.date <= now && now.timeIntervalSince($0.date) < 7 * 86400 }
        let moves = week.filter(\.passed)
        guard moves.count >= minimumLogs else { return nil }

        let formValues: [StoolForm: Double] = [.hardLumps: 0.2, .lumpy: 0.5, .cracked: 1, .smooth: 1, .softBlobs: 0.8, .mushy: 0.4, .liquid: 0.1]
        var parts = [Part(name: tr("Form"), value: moves.compactMap { formValues[$0.form] }.mean ?? 0, weight: 40)]
        let minutes = week.compactMap(\.minutes)
        if !minutes.isEmpty {
            parts.append(Part(name: tr("Time"), value: minutes.map { $0 <= 5 ? 1 : ($0 <= 10 ? 0.6 : 0.2) }.mean ?? 0, weight: 20))
        }
        let ease = week.map { log -> Double in
            1 - max(Double(StrainEstimator.estimate(log).score) / 100, Double(log.pain) / 10)
        }
        parts.append(Part(name: tr("Ease"), value: ease.mean ?? 0, weight: 25))
        // Three a week to three a day covers almost all healthy adults. New users haven't logged a full week yet.
        parts.append(Part(name: tr("Rhythm"), value: moves.count <= 21 ? 1 : 0.4, weight: 15))
        let weight = parts.reduce(0) { $0 + $1.weight }
        let total = parts.reduce(0) { $0 + $1.value * $1.weight } / weight
        return GutScore(total: Int((total * 100).rounded()), parts: parts)
    }
}
