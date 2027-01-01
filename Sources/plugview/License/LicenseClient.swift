import Foundation

enum LicenseError: Error, Equatable {
    case unknownKey
    case revoked
    case noSeatsLeft
    case tooManyAttempts
    /// This Mac was deactivated, or its entitlement is not valid any more.
    case notActivated
    /// No connection, a server error, or an answer that makes no sense: worth trying again later.
    case unreachable
}

/// The licensing server's three routes for the app (`plugview-server`, `/plugview-app/license`).
struct LicenseClient {
    let server: URL

    func activate(key: String, deviceID: UUID, deviceName: String) async throws(LicenseError) -> String {
        let answer: EntitlementAnswer = try await post(
            "activate-license", body: ["licenseKey": key, "deviceId": deviceID.uuidString.lowercased(), "deviceName": String(deviceName.prefix(100))]
        ) { status in
            switch status {
            case 400, 404: .unknownKey
            case 403: .revoked
            case 409: .noSeatsLeft
            case 429: .tooManyAttempts
            default: .unreachable
            }
        }
        return answer.data.entitlement
    }

    func refresh(entitlement: String, deviceID: UUID) async throws(LicenseError) -> String {
        let answer: EntitlementAnswer = try await post("refresh-entitlement", body: body(entitlement, deviceID), error: Self.deviceError)
        return answer.data.entitlement
    }

    func deactivate(entitlement: String, deviceID: UUID) async throws(LicenseError) {
        let _: EmptyAnswer = try await post("deactivate-device", body: body(entitlement, deviceID), error: Self.deviceError)
    }

    private func body(_ entitlement: String, _ deviceID: UUID) -> [String: String] {
        ["entitlement": entitlement, "deviceId": deviceID.uuidString.lowercased()]
    }

    private static func deviceError(_ status: Int) -> LicenseError {
        switch status {
        case 403: .revoked
        case 400, 401, 404: .notActivated
        case 429: .tooManyAttempts
        default: .unreachable
        }
    }

    private func post<Answer: Decodable>(_ route: String, body: [String: String], error: (Int) -> LicenseError) async throws(LicenseError) -> Answer {
        var request = URLRequest(url: server.appending(path: "plugview-app/license/\(route)"), timeoutInterval: 15)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        do {
            request.httpBody = try JSONEncoder().encode(body)
            let (data, response) = try await URLSession.shared.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard (200..<300).contains(status) else { throw error(status) }
            return try JSONDecoder().decode(Answer.self, from: data)
        } catch let error as LicenseError {
            throw error
        } catch {
            throw .unreachable
        }
    }

    private struct EntitlementAnswer: Decodable {
        struct Payload: Decodable { let entitlement: String }
        let data: Payload
    }

    private struct EmptyAnswer: Decodable {}
}
