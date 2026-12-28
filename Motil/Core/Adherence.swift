import Foundation

struct Adherence: Equatable {
    var taken: Int
    var due: Int
    var fraction: Double { due == 0 ? 0 : Double(min(taken, due)) / Double(due) }
}

extension AppData {
    func isTaken(_ med: UserMedication, slot: ClockTime, on day: Date, _ calendar: Calendar = .app) -> Bool {
        doses.contains { $0.medicationID == med.id && $0.slot == slot.key && calendar.isDate($0.date, inSameDayAs: day) }
    }

    /// Scheduled doses taken over the last seven days, counting only times that have passed.
    func adherence(_ med: UserMedication, now: Date = Date(), calendar: Calendar = .app) -> Adherence {
        var taken = 0, due = 0
        for offset in 0..<7 {
            let day = Day.adding(-offset, to: now, calendar)
            for slot in med.times {
                guard let when = calendar.date(bySettingHour: slot.hour, minute: slot.minute, second: 0, of: day),
                      when >= med.startDate else { continue }
                let done = isTaken(med, slot: slot, on: day, calendar)
                if done { taken += 1 }
                if done || when <= now { due += 1 }
            }
        }
        return Adherence(taken: taken, due: due)
    }

    /// Tells people when an over-the-counter limit or their own course length has been reached.
    func courseNotice(_ med: UserMedication, now: Date = Date(), calendar: Calendar = .app) -> String? {
        let day = Day.between(med.startDate, now, calendar) + 1
        if let course = med.courseDays {
            if day > course { return tr("Your \(course)-day course has ended. Check with your prescriber before carrying on.") }
            return tr("Day \(day) of \(course)")
        }
        if let limit = MedicationLibrary.byID[med.medicationID]?.selfCareLimit, day > limit {
            return tr("Over \(limit) days. Without a prescription, labels say to check with a doctor now.")
        }
        return nil
    }
}
