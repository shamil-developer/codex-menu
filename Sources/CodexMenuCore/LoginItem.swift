import Foundation
import ServiceManagement

public enum LoginItem {
    // Keep this independent of the app version. Removing a login item can
    // return it to the same state as a new install.
    private static let attemptedKey = "loginItemSetupAttempted"

    public static func setUpOnce(
        defaults: UserDefaults = .standard,
        status: () -> SMAppService.Status = { SMAppService.mainApp.status },
        register: () throws -> Void = { try SMAppService.mainApp.register() }
    ) throws {
        guard !defaults.bool(forKey: attemptedKey) else { return }
        defaults.set(true, forKey: attemptedKey)

        switch status() {
        // A freshly installed app can report .notFound before its first registration.
        case .notRegistered, .notFound:
            try register()
        case .enabled, .requiresApproval:
            break
        @unknown default:
            break
        }
    }
}
