import Foundation

/// The languages Motil speaks. Follows the device until the person picks one in the app.
enum Language: String, CaseIterable, Sendable {
    case english = "en", arabic = "ar"

    /// Always written in itself, so it can be found from any language.
    var ownName: String { self == .english ? "English" : "العربية" }

    /// iOS keeps the choice in one place, so picking a language here and in the Settings app is the same setting.
    private static let key = "AppleLanguages"
    private static let box = Box(value: preferred(Locale.preferredLanguages))

    static var current: Language {
        get { box.read() }
        set {
            box.write(newValue)
            UserDefaults.standard.set([newValue.rawValue], forKey: key)
        }
    }
    static var isArabic: Bool { current == .arabic }

    static func preferred(_ languages: [String]) -> Language { languages.first?.hasPrefix("ar") == true ? .arabic : .english }

    /// For dates and numbers: the person's region and clock, always with the Gregorian calendar and the same digits as the rest of the app.
    static var locale: Locale { locales.value }
    static var dates: Date.FormatStyle { Date.FormatStyle.dateTime.locale(locale) }

    private static let locales = PerLanguage {
        var parts = Locale.Components(locale: .current)
        parts.languageComponents.languageCode = Locale.LanguageCode(current.rawValue)
        parts.languageComponents.script = nil
        parts.calendar = .gregorian
        parts.numberingSystem = Locale.NumberingSystem("latn")
        return Locale(components: parts)
    }

    /// A value that is safe to read from any thread.
    private final class Box: @unchecked Sendable {
        private let lock = NSLock()
        private var value: Language
        init(value: Language) { self.value = value }
        func read() -> Language { lock.withLock { value } }
        func write(_ new: Language) { lock.withLock { value = new } }
    }
}

extension Date {
    func shown(date: Date.FormatStyle.DateStyle, time: Date.FormatStyle.TimeStyle) -> String {
        formatted(Date.FormatStyle(date: date, time: time, locale: Language.locale))
    }
}

extension Calendar {
    /// Gregorian on every device, so saved days match between them. The week starts where the person lives.
    static var app: Calendar { appCalendars.value }

    private static let appCalendars = PerLanguage {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Language.locale
        calendar.timeZone = .autoupdatingCurrent
        calendar.firstWeekday = Calendar.current.firstWeekday
        return calendar
    }
}

/// Content built once per language, so switching language never shows the old text.
final class PerLanguage<Value>: @unchecked Sendable {
    private let lock = NSRecursiveLock()
    private var made: [Language: Value] = [:]
    private let make: () -> Value
    init(_ make: @escaping () -> Value) { self.make = make }

    var value: Value {
        lock.withLock {
            let language = Language.current
            if let ready = made[language] { return ready }
            let new = make()
            made[language] = new
            return new
        }
    }
}

/// A sentence with its blanks marked, so a whole sentence is translated at once and not in pieces.
struct Phrase: ExpressibleByStringInterpolation {
    var key: String
    var values: [String] = []
    /// The first whole number in the sentence. It decides the Arabic plural.
    var count: Int?

    init(stringLiteral value: String) { key = value }
    init(stringInterpolation: StringInterpolation) {
        key = stringInterpolation.key
        values = stringInterpolation.values
        count = stringInterpolation.count
    }

    struct StringInterpolation: StringInterpolationProtocol {
        var key = ""
        var values: [String] = []
        var count: Int?
        init(literalCapacity: Int, interpolationCount: Int) {}
        mutating func appendLiteral(_ literal: String) { key += literal }
        mutating func appendInterpolation<T>(_ value: T) {
            key += "{\(values.count + 1)}"
            values.append("\(value)")
            if count == nil { count = value as? Int }
        }
    }

    func filled(_ pattern: String) -> String {
        var out = pattern
        for (index, value) in values.enumerated() { out = out.replacingOccurrences(of: "{\(index + 1)}", with: value) }
        return out
    }
}

/// Finds a name the way people type it: without accents, and with any form of alef, yeh or teh marbuta.
enum Search {
    static func matches(_ text: String, _ query: String) -> Bool { query.isEmpty || plain(text).contains(plain(query)) }

    static func plain(_ text: String) -> String {
        var out = ""
        for character in text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).unicodeScalars {
            switch character {
            case "أ", "إ", "آ", "ٱ": out += "ا"
            case "ى": out += "ي"
            case "ة": out += "ه"
            case "\u{640}", "\u{64B}"..."\u{65F}": break
            default: out.unicodeScalars.append(character)
            }
        }
        return out
    }
}

/// The sentence in the person's language. Falls back to English, so nothing is ever blank.
func tr(_ phrase: Phrase) -> String {
    guard Language.isArabic, let entry = Arabic.table[phrase.key] else { return phrase.filled(phrase.key) }
    return phrase.filled(entry.text(for: phrase))
}

/// For text that isn't written out at the call, such as an item from a library.
func tr(key: String) -> String { tr(Phrase(stringLiteral: key)) }

enum Arabic {
    /// One translation, or several where the wording depends on a number.
    enum Entry: Decodable, Equatable, Sendable {
        case one(String)
        case plural([String: String])

        init(from decoder: Decoder) throws {
            let box = try decoder.singleValueContainer()
            if let text = try? box.decode(String.self) { self = .one(text) } else { self = .plural(try box.decode([String: String].self)) }
        }

        /// The number that decides is the first one in the sentence, or the blank named by "by", such as the end of a range.
        func text(for phrase: Phrase) -> String {
            switch self {
            case .one(let text): return text
            case .plural(let forms):
                var count = phrase.count
                if let by = forms["by"].flatMap(Int.init), phrase.values.indices.contains(by - 1) { count = Int(phrase.values[by - 1]) }
                return forms[count.map(Arabic.form) ?? "other"] ?? forms["other"] ?? ""
            }
        }
    }

    /// Arabic has six forms: none, one, two, a few (3 to 10), many (11 to 99) and the rest.
    static func form(_ n: Int) -> String {
        switch (n, n % 100) {
        case (0, _): return "zero"
        case (1, _): return "one"
        case (2, _): return "two"
        case (_, 3...10): return "few"
        case (_, 11...99): return "many"
        default: return "other"
        }
    }

    static let table: [String: Entry] = {
        guard let url, let data = try? Data(contentsOf: url) else { return [:] }
        return (try? JSONDecoder().decode([String: Entry].self, from: data)) ?? [:]
    }()

    /// In the app it's a resource. The tests run without an app, so they read the file from the project.
    private static var url: URL? {
        Bundle.main.url(forResource: "Arabic", withExtension: "json")
            ?? URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Text/Arabic.json")
    }
}
