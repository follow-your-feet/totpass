import SwiftUI

/// The texts in the source are German and double as keys; `en.lproj/Localizable.strings` holds the English
/// ones. SwiftUI looks string literals up by itself; `tr` is for everything that is a plain `String`.
func tr(_ key: String) -> String { NSLocalizedString(key, comment: "") }
func tr(_ key: String, _ arguments: CVarArg...) -> String {
    String(format: NSLocalizedString(key, comment: ""), arguments: arguments)
}

/// "System" or a fixed language for this app only. The system reads the choice when the app starts.
struct LanguagePicker: View {
    @State private var choice = LanguagePicker.stored
    @State private var changed = false

    /// Only the app's own setting counts; `UserDefaults.standard` would also return the system-wide list.
    private static var stored: String {
        let own = UserDefaults.standard.persistentDomain(forName: Bundle.main.bundleIdentifier ?? "")
        return (own?["AppleLanguages"] as? [String])?.first ?? ""
    }

    var body: some View {
        Picker("Sprache", selection: Binding(get: { choice }, set: { new in
            choice = new
            changed = true
            if new.isEmpty { UserDefaults.standard.removeObject(forKey: "AppleLanguages") }
            else { UserDefaults.standard.set([new], forKey: "AppleLanguages") }
        })) {
            Text("System").tag("")
            Text(verbatim: "English").tag("en")
            Text(verbatim: "Deutsch").tag("de")
        }
        if changed {
            #if os(macOS)
            HStack {
                Text("Wirkt nach dem Neustart von TOTPass.").font(.caption).foregroundStyle(.secondary)
                Button("Jetzt neu starten") {
                    let open = Process()
                    open.executableURL = URL(fileURLWithPath: "/usr/bin/open")
                    open.arguments = ["-n", Bundle.main.bundlePath]
                    try? open.run()
                    NSApp.terminate(nil)
                }
                .controlSize(.small)
            }
            #else
            Text("Wirkt nach dem Neustart von TOTPass.").font(.caption).foregroundStyle(.secondary)
            #endif
        }
    }
}
