import AuthenticationServices
import CryptoKit
import Foundation
import UIKit

/// Google's sign-in page in a secure system browser window, following Google's steps for iPhone apps (OAuth 2.0 with PKCE).
/// The app never sees the person's password.
@MainActor
final class GoogleLogin: NSObject, ASWebAuthenticationPresentationContextProviding {
    struct Tokens: Decodable, Sendable {
        var id_token: String
        var access_token: String
    }

    enum Problem: LocalizedError {
        case failed(String)
        var errorDescription: String? {
            switch self { case .failed(let text): return text }
        }
    }

    private var session: ASWebAuthenticationSession?

    /// Returns nil if the person closed the window.
    func signIn(clientID: String) async throws -> Tokens? {
        // Google's rule for iPhone apps: the client ID back to front, then a path.
        let scheme = clientID.split(separator: ".").reversed().joined(separator: ".")
        let redirect = scheme + ":/oauth2redirect"
        let verifier = Self.random(), state = Self.random()
        let challenge = Self.urlSafe(Data(SHA256.hash(data: Data(verifier.utf8))))

        var page = URLComponents(string: "https://accounts.google.com/o/oauth2/v2/auth")!
        page.queryItems = [
            URLQueryItem(name: "client_id", value: clientID),
            URLQueryItem(name: "redirect_uri", value: redirect),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "scope", value: "openid email"),
            URLQueryItem(name: "code_challenge", value: challenge),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "state", value: state),
            URLQueryItem(name: "prompt", value: "select_account"),
        ]
        guard let url = page.url, let answer = try await open(url, scheme: scheme) else { return nil }
        let items = URLComponents(url: answer, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func value(_ name: String) -> String? { items.first { $0.name == name }?.value }
        if value("error") == "access_denied" { return nil }
        guard value("state") == state, let code = value("code") else { throw Problem.failed("Google didn't finish signing you in. Try again.") }

        var request = URLRequest(url: URL(string: "https://oauth2.googleapis.com/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let form = ["client_id": clientID, "code": code, "code_verifier": verifier, "grant_type": "authorization_code", "redirect_uri": redirect]
        request.httpBody = Data(form.map { $0.key + "=" + Self.escaped($0.value) }.joined(separator: "&").utf8)
        let (body, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200, let tokens = try? JSONDecoder().decode(Tokens.self, from: body) else {
            throw Problem.failed("Google didn't finish signing you in. Try again.")
        }
        return tokens
    }

    private func open(_ url: URL, scheme: String) async throws -> URL? {
        defer { session = nil }
        return try await withCheckedThrowingContinuation { (done: CheckedContinuation<URL?, Error>) in
            let session = ASWebAuthenticationSession(url: url, callbackURLScheme: scheme) { @Sendable answer, error in
                if let error {
                    if (error as? ASWebAuthenticationSessionError)?.code == .canceledLogin { done.resume(returning: nil) } else { done.resume(throwing: error) }
                } else {
                    done.resume(returning: answer)
                }
            }
            session.presentationContextProvider = self
            self.session = session
            // When this returns false, iOS still calls the handler above with the reason.
            session.start()
        }
    }

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        return scenes.flatMap(\.windows).first(where: \.isKeyWindow) ?? ASPresentationAnchor()
    }

    private static func random() -> String { urlSafe(SymmetricKey(size: .bits256).withUnsafeBytes { Data($0) }) }

    private static func urlSafe(_ data: Data) -> String {
        data.base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
    }

    private static func escaped(_ text: String) -> String {
        text.addingPercentEncoding(withAllowedCharacters: CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~")) ?? text
    }
}
