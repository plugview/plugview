import Foundation
import PlugviewCore
import PlugviewUI

/// Backs the Pro pane: activation, the silent monthly renewal, and what the saved entitlement says today.
@MainActor
final class LicenseController {
    let model = LicenseModel()
    private let configuration: LicenseConfiguration
    private let client: LicenseClient

    init(configuration: LicenseConfiguration) {
        self.configuration = configuration
        client = LicenseClient(server: configuration.server)
        model.activate = { [weak self] key in self?.activate(key: key) }
        model.refresh = { [weak self] in self?.refresh() }
        model.deactivate = { [weak self] in self?.deactivate() }
    }

    /// Reads the saved entitlement (no network), renews it when it is due, and looks again every few hours: plugview can
    /// stay in the menu bar for months.
    func start() {
        checkSavedEntitlement()
        Task { [weak self] in
            while true {
                try? await Task.sleep(for: .seconds(Tuning.licenseCheckIntervalSeconds))
                guard let self else { return }
                self.checkSavedEntitlement()
            }
        }
    }

    private func checkSavedEntitlement() {
        guard let entitlement = savedEntitlement() else { return }
        model.status = Self.status(of: entitlement)
        if entitlement.needsRefresh(at: .now) { refresh(isAutomatic: true) }
    }

    private func savedEntitlement() -> Entitlement? {
        guard let token = LicenseStore.entitlement, let deviceID = try? LicenseStore.deviceID() else { return nil }
        return try? verifyEntitlement(token, publicKey: configuration.publicKey, deviceID: deviceID)
    }

    private static func status(of entitlement: Entitlement) -> LicenseStatus {
        entitlement.isActive(at: .now) ? .active(refreshedUntil: entitlement.expiresAt) : .expired
    }

    private func activate(key: String) {
        work(then: model.didActivate) { [client] deviceID in
            try await client.activate(key: key, deviceID: deviceID, deviceName: Host.current().localizedName ?? "Mac")
        }
    }

    /// An automatic renewal that fails says nothing while Pro still works; it is tried again later.
    private func refresh(isAutomatic: Bool = false) {
        guard let token = LicenseStore.entitlement else { return }
        work(isAutomatic: isAutomatic) { [client] deviceID in try await client.refresh(entitlement: token, deviceID: deviceID) }
    }

    private func deactivate() {
        guard let token = LicenseStore.entitlement else { return }
        work { [client] deviceID in
            try await client.deactivate(entitlement: token, deviceID: deviceID)
            return nil
        }
    }

    /// Runs one request and keeps the entitlement it returns; `nil` means this Mac has none any more.
    private func work(isAutomatic: Bool = false, then done: @escaping () -> Void = {}, _ request: @escaping (UUID) async throws -> String?) {
        guard !model.isWorking else { return }
        model.isWorking = true
        model.errorMessage = nil
        Task {
            defer { model.isWorking = false }
            do {
                let deviceID = try LicenseStore.deviceID()
                guard let token = try await request(deviceID) else {
                    forget()
                    return
                }
                // Checked before it is kept: a token this app cannot verify would read as "no license" later.
                let entitlement = try verifyEntitlement(token, publicKey: configuration.publicKey, deviceID: deviceID)
                try LicenseStore.saveEntitlement(token)
                model.status = Self.status(of: entitlement)
                done()
            } catch let error as LicenseError {
                // Only a clear "no" from the server ends a license; a bad connection never does.
                if model.status != .none && (error == .revoked || error == .notActivated) { forget() }
                if isAutomatic, error == .unreachable, case .active = model.status { return }
                model.errorMessage = Self.message(for: error)
            } catch {
                printError("license: \(error)")
                model.errorMessage = localized("plugview could not save your license on this Mac.")
            }
        }
    }

    private func forget() {
        LicenseStore.deleteEntitlement()
        model.status = .none
    }

    private static func message(for error: LicenseError) -> String {
        switch error {
        case .unknownKey: localized("That key does not work. Copy it again from the email, from PLUG to the last letter.")
        case .revoked: localized("This license is no longer active. If that is a mistake, write to us at plugview.app.")
        case .noSeatsLeft: localized("This key is already on every computer it allows. Deactivate one of them first.")
        case .tooManyAttempts: localized("Too many tries. Wait an hour and try again.")
        case .notActivated: localized("This Mac is not activated any more. Enter your key again.")
        case .unreachable: localized("The license server did not answer. Check your connection and try again.")
        }
    }
}
