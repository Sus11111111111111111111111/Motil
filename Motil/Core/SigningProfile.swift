import Foundation

/// The profile a signing tool puts in the app. It's a signed file with a readable property list inside.
enum SigningProfile {
    static func allowsHealth(_ profile: Data) -> Bool {
        guard let start = profile.range(of: Data("<?xml".utf8)),
              let end = profile.range(of: Data("</plist>".utf8), in: start.lowerBound..<profile.endIndex),
              let plist = try? PropertyListSerialization.propertyList(from: profile[start.lowerBound..<end.upperBound], format: nil),
              let entitlements = (plist as? [String: Any])?["Entitlements"] as? [String: Any]
        else { return true } // Can't tell, so let iOS decide.
        return entitlements["com.apple.developer.healthkit"] as? Bool == true
    }
}
