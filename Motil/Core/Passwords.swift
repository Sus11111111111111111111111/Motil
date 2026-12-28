import Foundation

/// Says what's wrong with a new password, because a guessed one is the easiest way into an account.
enum Passwords {
    static let shortest = 10

    enum Weakness { case short, common, likeEmail }

    static func weakness(_ password: String, email: String) -> Weakness? {
        if password.count < shortest { return .short }
        let plain = password.lowercased().filter { $0.isLetter || $0.isNumber }
        let name = (email.split(separator: "@").first.map(String.init) ?? "").lowercased().filter { $0.isLetter || $0.isNumber }
        if name.count >= 4 && plain.contains(name) { return .likeEmail }
        if Set(password).count < 5 || isRun(plain) { return .common }
        // A well-known word with a few digits behind it is among the first things that get tried.
        let word = String(plain.reversed().drop { $0.isNumber }.reversed())
        return known.contains(word) || known.contains(plain) ? .common : nil
    }

    /// "1234567890" or "abcdefghij", in either direction.
    private static func isRun(_ text: String) -> Bool {
        let codes = text.unicodeScalars.map { Int($0.value) }
        guard codes.count > 1 else { return false }
        let steps = zip(codes, codes.dropFirst()).map { $1 - $0 }
        // 9 to 0 breaks the row once.
        return steps.filter { $0 == 1 }.count >= steps.count - 1 || steps.filter { $0 == -1 }.count >= steps.count - 1
    }

    private static let known: Set<String> = [
        "password", "passwordpassword", "motil", "motilapp", "motilpassword", "qwerty", "qwertyuiop", "qwertyuiopasdfghjkl", "asdfghjkl", "zxcvbnm", "qazwsxedc", "1q2w3e4r5t", "1qaz2wsx3edc",
        "iloveyou", "welcome", "letmein", "admin", "administrator", "football", "baseball", "superman", "princess", "sunshine", "abc", "abcd", "test", "changeme", "saudi", "saudiarabia", "riyadh", "jeddah", "alhilal", "alnassr", "alittihad", "mohammed", "muhammad", "bismillah", "alhamdulillah",
    ]
}
