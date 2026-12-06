import Foundation

/// Pflicht-Update-Prüfung gegen Auth-API.
/// Harte Sperre nur bei erfolgreicher Antwort mit `update_required == true`.
/// Offline / 404 / sonstige Fehler: Soft-Fail → App startet (TestFlight, Offline-Diagnostik).
enum AppUpdateChecker {
    struct ClientIdentity: Equatable, Sendable {
        var version: String
        var build: Int

        static var current: ClientIdentity {
            let info = Bundle.main.infoDictionary
            let version = (info?["CFBundleShortVersionString"] as? String)?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let buildRaw = (info?["CFBundleVersion"] as? String)?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return ClientIdentity(
                version: (version?.isEmpty == false ? version! : "0.0.0"),
                build: Int(buildRaw ?? "0") ?? 0
            )
        }
    }

    static func check(
        identity: ClientIdentity = .current,
        session: URLSession = .shared
    ) async throws -> AppUpdateCheckResponse {
        var comps = URLComponents(
            string: AuthAPIClient.baseURLString + "/client/update"
        )
        comps?.queryItems = [
            URLQueryItem(name: "version", value: identity.version),
            URLQueryItem(name: "build", value: String(identity.build)),
        ]
        guard let url = comps?.url else {
            throw AppUpdateCheckError.invalidURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.timeoutInterval = 20

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw AppUpdateCheckError.network(error.localizedDescription)
        }

        guard let http = response as? HTTPURLResponse else {
            throw AppUpdateCheckError.invalidResponse
        }
        guard (200..<300).contains(http.statusCode) else {
            throw AppUpdateCheckError.httpStatus(http.statusCode)
        }

        do {
            return try JSONDecoder().decode(AppUpdateCheckResponse.self, from: data)
        } catch {
            throw AppUpdateCheckError.decode
        }
    }

    static func fetchPolicy(token: String, session: URLSession = .shared) async throws -> AppUpdatePolicy {
        try await adminRequest(path: "/admin/client-update", method: "GET", token: token, body: nil, session: session)
    }

    static func savePolicy(
        _ policy: AppUpdatePolicy,
        token: String,
        session: URLSession = .shared
    ) async throws -> AppUpdatePolicy {
        let body = try JSONEncoder().encode(policy)
        return try await adminRequest(
            path: "/admin/client-update",
            method: "PUT",
            token: token,
            body: body,
            session: session
        )
    }

    private static func adminRequest<T: Decodable>(
        path: String,
        method: String,
        token: String,
        body: Data?,
        session: URLSession
    ) async throws -> T {
        guard let url = URL(string: AuthAPIClient.baseURLString + path) else {
            throw AppUpdateCheckError.invalidURL
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = body
        }
        request.timeoutInterval = 20
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? -1
            throw AppUpdateCheckError.httpStatus(code)
        }
        return try JSONDecoder().decode(T.self, from: data)
    }
}

enum AppUpdateCheckError: LocalizedError, Equatable {
    case invalidURL
    case invalidResponse
    case decode
    case network(String)
    case httpStatus(Int)

    /// Fehler, bei denen die App trotzdem starten darf (kein Server-Pflicht-Update nachweisbar).
    var allowsAppStart: Bool {
        switch self {
        case .invalidURL, .invalidResponse, .decode, .network, .httpStatus:
            return true
        }
    }

    var errorDescription: String? {
        switch self {
        case .invalidURL, .invalidResponse, .decode:
            return "Update-Prüfung fehlgeschlagen."
        case .network:
            return "Keine Verbindung zur Update-Prüfung."
        case .httpStatus(let code):
            return "Update-Prüfung fehlgeschlagen (HTTP \(code))."
        }
    }
}
