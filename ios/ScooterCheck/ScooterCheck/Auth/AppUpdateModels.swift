import Foundation

/// Server-Antwort von `GET /client/update`.
struct AppUpdateCheckResponse: Codable, Equatable, Sendable {
    let updateRequired: Bool
    let minimumVersion: String
    let latestVersion: String
    let minimumBuild: Int
    let latestBuild: Int
    let storeURL: String
    let message: String
    let clientVersion: String
    let clientBuild: Int

    enum CodingKeys: String, CodingKey {
        case updateRequired = "update_required"
        case minimumVersion = "minimum_version"
        case latestVersion = "latest_version"
        case minimumBuild = "minimum_build"
        case latestBuild = "latest_build"
        case storeURL = "store_url"
        case message
        case clientVersion = "client_version"
        case clientBuild = "client_build"
    }
}

/// Admin-Policy (`GET/PUT /admin/client-update`).
struct AppUpdatePolicy: Codable, Equatable, Sendable {
    var minimumVersion: String
    var latestVersion: String
    var minimumBuild: Int
    var latestBuild: Int
    var storeURL: String
    var message: String

    enum CodingKeys: String, CodingKey {
        case minimumVersion = "minimum_version"
        case latestVersion = "latest_version"
        case minimumBuild = "minimum_build"
        case latestBuild = "latest_build"
        case storeURL = "store_url"
        case message
    }
}

enum AppUpdateGateState: Equatable {
    case checking
    case ready
    case updateRequired(AppUpdateCheckResponse)
    case checkFailed(String)
}
