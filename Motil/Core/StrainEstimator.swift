import Foundation

/// Combines what the person felt with what can be measured. An estimate, not a measurement:
/// no phone or watch can measure abdominal pressure.
struct StrainEstimate: Equatable {
    enum Level: String { case low = "Low", moderate = "Moderate", high = "High"
        var title: String { tr(key: rawValue) }
    }
    struct Part: Equatable, Identifiable {
        var name: String
        var detail: String
        /// 0...1
        var value: Double
        var weight: Double
        var id: String { name }
    }

    /// 0...100
    var score: Int
    var parts: [Part]
    var usedHeartRate: Bool

    var level: Level { score < 34 ? .low : (score < 67 ? .moderate : .high) }
}

enum StrainEstimator {
    /// Fewer readings than this inside a session say nothing useful.
    static let minimumSamples = 2

    static func estimate(_ log: StoolLog) -> StrainEstimate {
        var parts: [StrainEstimate.Part] = [
            .init(name: tr("How it felt"), detail: tr("\(log.effort) out of 10"), value: Double(log.effort) / 10, weight: 0.55)
        ]
        if log.passed {
            let value: Double
            switch log.form {
            case .hardLumps: value = 1
            case .lumpy: value = 0.75
            case .cracked: value = 0.3
            default: value = 0.1
            }
            parts.append(.init(name: tr("Stool form"), detail: tr("Type \(log.form.rawValue)"), value: value, weight: 0.15))
        }
        if let minutes = log.minutes {
            parts.append(.init(name: tr("Time"), detail: tr("\(Int(minutes.rounded())) min"),
                               value: min(1, max(0, (minutes - 5) / 10)), weight: 0.10))
        }
        var usedHeart = false
        if let heart = log.heart, heart.sampleCount >= minimumSamples {
            usedHeart = true
            // Walking to the bathroom alone lifts heart rate a little, so ignore the first 10%.
            parts.append(.init(name: tr("Heart rate"), detail: tr("Up \(Int((heart.rise * 100).rounded()))% at peak"),
                               value: min(1, max(0, (heart.rise - 0.10) / 0.35)), weight: 0.20))
        }
        let total = parts.reduce(0) { $0 + $1.weight }
        let score = parts.reduce(0) { $0 + $1.value * $1.weight } / total
        return StrainEstimate(score: Int((score * 100).rounded()), parts: parts, usedHeartRate: usedHeart)
    }

    /// Heart rate during loose stools. It can flag stress on the body but cannot tell pain apart
    /// from urgency or hurrying, so the person's own answer always wins.
    static func discomfortNote(_ log: StoolLog) -> String? {
        guard log.passed, log.form.isLoose, let heart = log.heart, heart.sampleCount >= minimumSamples else { return nil }
        let rise = Int((heart.rise * 100).rounded())
        if log.pain >= 4 {
            return tr("You felt pain and your heart rate peaked \(rise)% above your usual level.")
        }
        if heart.rise >= 0.25 {
            return tr("Your heart rate peaked \(rise)% above your usual level. Pain, urgency or rushing can all do that. If it did hurt, update the pain score.")
        }
        return tr("Your heart rate stayed close to your usual level.")
    }

    /// Builds a summary from raw readings. `before` is the quiet period leading up to the session.
    static func summarize(before: [Double], during: [Double], resting: Double?) -> HeartSummary? {
        guard let average = during.mean, let peak = during.max() else { return nil }
        guard let baseline = before.median ?? resting else { return nil }
        return HeartSummary(baseline: baseline, peak: peak, average: average, sampleCount: during.count)
    }
}
