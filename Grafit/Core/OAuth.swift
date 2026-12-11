import Foundation
#if canImport(CryptoKit)
import CryptoKit
#endif

/// KRÉTA's mobile OAuth flow (PKCE). Protocol adapted from Firka, see ATTRIBUTION.md.
enum OAuth {
    static let clientId = "kreta-ellenorzo-student-mobile-android"
    static let redirect = "https://mobil.e-kreta.hu/ellenorzo-student/prod/oauthredirect"
    static let tokenUrl = "https://idp.e-kreta.hu/connect/token"
    static let scope = "openid email offline_access kreta-ellenorzo-webapi.public kreta-eugyintezes-webapi.public kreta-fileservice-webapi.public kreta-mobile-global-webapi.public kreta-dkt-webapi.public kreta-ier-webapi.public"

    static func random() -> String {
        var generator = SystemRandomNumberGenerator()
        let bytes = (0..<32).map { _ in UInt8.random(in: 0...255, using: &generator) }
        return base64url(Data(bytes))
    }
    static func base64url(_ data: Data) -> String {
        data.base64EncodedString().replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
    }
    static func sha256(_ data: Data) -> Data {
        #if canImport(CryptoKit)
        return Data(SHA256.hash(data: data))
        #else
        return Data(count: 32) // non-Apple type-check builds only
        #endif
    }
    static func challenge(_ verifier: String) -> String { base64url(sha256(Data(verifier.utf8))) }

    /// Strict percent-encoding of a query component (unreserved characters only), as OkHttp does.
    static func encode(_ value: String) -> String {
        var allowed = CharacterSet.alphanumerics.intersection(CharacterSet(charactersIn: Unicode.Scalar(0)..<Unicode.Scalar(128)))
        allowed.insert(charactersIn: "-._~")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }
    static func query(_ items: [(String, String)]) -> String {
        items.map { "\(encode($0.0))=\(encode($0.1))" }.joined(separator: "&")
    }

    static func loginUrl(verifier: String, state: String) -> URL {
        let callback = "/connect/authorize/callback?" + query([
            ("redirect_uri", redirect), ("client_id", clientId), ("response_type", "code"), ("prompt", "login"),
            ("state", state), ("nonce", state), ("scope", scope), ("code_challenge", challenge(verifier)),
            ("code_challenge_method", "S256"), ("suppressed_prompt", "login")])
        return URL(string: "https://idp.e-kreta.hu/Account/Login?" + query([("ReturnUrl", callback)]))!
    }

    static func isBrowserNavigationAllowed(_ url: URL) -> Bool {
        url.scheme?.lowercased() == "https" && (url.user ?? "").isEmpty && (url.password ?? "").isEmpty
    }

    /// The authorization code when `url` is the OAuth redirect, nil for any other page.
    static func callbackCode(_ url: URL, state: String) throws -> String? {
        guard let target = URL(string: redirect),
              url.scheme?.lowercased() == target.scheme, url.host?.lowercased() == target.host,
              (url.port ?? 443) == 443, url.path == target.path else { return nil }
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func item(_ name: String) -> String? { items.first { $0.name == name }?.value }
        guard item("state") == state else { throw InvalidData("A bejelentkezési munkamenet érvénytelen. Próbáld újra.") }
        guard let code = item("code"), !code.isBlank else { throw InvalidData("A bejelentkezés megszakadt. Próbáld újra.") }
        return code
    }

    static func claims(_ idToken: String) throws -> JSON {
        let parts = idToken.split(separator: ".")
        guard parts.count >= 2 else { throw InvalidData("Érvénytelen azonosító token.") }
        var b64 = String(parts[1]).replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while b64.count % 4 != 0 { b64 += "=" }
        guard let data = Data(base64Encoded: b64), let json = (try? JSONSerialization.jsonObject(with: data)) as? JSON else {
            throw InvalidData("Érvénytelen azonosító token.")
        }
        return json
    }
    static func institute(_ idToken: String) throws -> String {
        let code = try claims(idToken).text("kreta:institute_code")
        guard !code.isEmpty, code.range(of: "^[a-zA-Z0-9-]+$", options: .regularExpression) != nil else {
            throw InvalidData("Érvénytelen intézményazonosító.")
        }
        return code
    }
    static func accountKey(_ idToken: String) throws -> String {
        let c = try claims(idToken)
        let user = c.text("kreta:institute_user_id").ifBlank(c.text("sub"))
        guard !user.isBlank else { throw InvalidData("Hiányzó fiókazonosító.") }
        return try institute(idToken) + ":" + user
    }
}

struct ApiFailure: LocalizedError {
    let status: Int
    let authenticationRequired: Bool
    init(status: Int, authenticationRequired: Bool? = nil) {
        self.status = status
        self.authenticationRequired = authenticationRequired ?? (status == 401)
    }
    var errorDescription: String? {
        if authenticationRequired { return "A munkamenet lejárt. Jelentkezz be újra." }
        switch status {
        case 400: return "A KRÉTA nem tudta feldolgozni a kérést."
        case 403: return "A KRÉTA nem engedélyezte a hozzáférést."
        case 429: return "Túl sok kérés. Próbáld újra később."
        default: return "A KRÉTA szolgáltatás nem érhető el (\(status))."
        }
    }
}
