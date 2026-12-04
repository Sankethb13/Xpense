import SwiftUI
import LocalAuthentication

/// Wraps LocalAuthentication: asks whether Face ID / Touch ID is usable and
/// runs the biometric prompt. Falls back gracefully so the passcode path
/// always works even on simulators or devices without biometrics.
enum FaceIDService {
    static func isAvailable() -> Bool {
        let context = LAContext()
        var error: NSError?
        let supported = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
        return supported
    }

    @discardableResult
    static func authenticate(reason: String) async -> Bool {
        let context = LAContext()
        context.localizedReason = reason
        do {
            return try await context.evaluatePolicy(
                .deviceOwnerAuthenticationWithBiometrics,
                localizedReason: reason
            )
        } catch {
            // cancel / no hardware / not enrolled → treat as failure, caller
            // shows the passcode fallback.
            return false
        }
    }
}
