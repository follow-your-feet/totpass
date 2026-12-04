import LocalAuthentication
import SwiftUI

/// Touch ID / Face ID, or the password / code of the device if biometrics are not set up.
/// This guards what the app shows. The tokens in the keychain are not encrypted with it.
enum Auth {
    /// `reason` completes the system sentence "TOTPass möchte …" on the Mac.
    static func require(_ reason: String, then: @escaping (Bool) -> Void) {
        let context = LAContext()
        // A device without any password or code has nothing to ask for.
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) else { return then(true) }
        context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { ok, _ in
            DispatchQueue.main.async { then(ok) }
        }
    }

    /// Runs `action` right away, or after authentication if the setting `key` is on.
    static func gate(_ key: String, _ reason: String, _ action: @escaping () -> Void) {
        guard UserDefaults.standard.bool(forKey: key) else { return action() }
        require(reason) { if $0 { action() } }
    }
}

/// Switch for one of the lock settings. Changing it asks for authentication, otherwise
/// anyone at the unlocked device could simply turn the lock off.
struct LockToggle: View {
    let title: LocalizedStringKey
    @AppStorage private var isOn: Bool

    init(_ title: LocalizedStringKey, key: String) {
        self.title = title
        _isOn = AppStorage(wrappedValue: false, key)
    }

    var body: some View {
        Toggle(title, isOn: Binding(get: { isOn }, set: { new in
            Auth.require(tr("die Sperre ändern")) { if $0 { isOn = new } }
        }))
    }
}
