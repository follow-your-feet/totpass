import Combine
import SwiftUI

/// The texts in the source are German and double as keys; `en.lproj/Localizable.strings` holds the English
/// ones. SwiftUI looks string literals up by itself (in the locale `followsLanguage()` sets); `tr` is for
/// everything that is a plain `String`.
func tr(_ key: String) -> String { Language.bundle.localizedString(forKey: key, value: nil, table: nil) }
func tr(_ key: String, _ arguments: CVarArg...) -> String { String(format: tr(key), arguments: arguments) }

/// The language the app shows. Switching takes effect at once: SwiftUI views under `followsLanguage()`
/// re-render, AppKit code listens to `$code`. `AppleLanguages` is still written so the system side
/// (Info.plist texts, the language Settings shows) follows on the next start.
final class Language: ObservableObject {
    static let shared = Language()
    // ponytail: read off the main thread only by the native host, which never switches language.
    nonisolated(unsafe) private(set) static var bundle = bundle(for: resolve())

    @Published private(set) var code = resolve()
    var locale: Locale { Locale(identifier: code) }

    /// "" = system language.
    func set(_ choice: String) {
        if choice.isEmpty { UserDefaults.standard.removeObject(forKey: "AppleLanguages") }
        else { UserDefaults.standard.set([choice], forKey: "AppleLanguages") }
        Language.bundle = Language.bundle(for: Language.resolve())
        code = Language.resolve()
    }

    /// Argument domain (self-test) > the app's own choice > the system list.
    private static func resolve() -> String {
        let preferred = UserDefaults.standard.stringArray(forKey: "AppleLanguages") ?? Locale.preferredLanguages
        return Bundle.preferredLocalizations(from: Bundle.main.localizations, forPreferences: preferred).first ?? "de"
    }

    private static func bundle(for code: String) -> Bundle {
        Bundle.main.path(forResource: code, ofType: "lproj").flatMap(Bundle.init(path:)) ?? .main
    }
}

extension View {
    /// Shows the view in the chosen language and switches with it. `rebuild` also recreates the view, for
    /// views that put `tr(…)` strings into their body (those don't notice a new locale by themselves).
    func followsLanguage(rebuild: Bool = false) -> some View { modifier(FollowsLanguage(rebuild: rebuild)) }
}

private struct FollowsLanguage: ViewModifier {
    let rebuild: Bool
    @ObservedObject private var language = Language.shared

    func body(content: Content) -> some View {
        content.id(rebuild ? language.code : "").environment(\.locale, language.locale)
    }
}

/// "System" or a fixed language for this app only; switches at once.
struct LanguagePicker: View {
    @State private var choice = LanguagePicker.stored

    /// Only the app's own setting counts; `UserDefaults.standard` would also return the system-wide list.
    private static var stored: String {
        let own = UserDefaults.standard.persistentDomain(forName: Bundle.main.bundleIdentifier ?? "")
        return (own?["AppleLanguages"] as? [String])?.first ?? ""
    }

    var body: some View {
        Picker("Sprache", selection: Binding(get: { choice }, set: { choice = $0; Language.shared.set($0) })) {
            Text("System").tag("")
            // Each language under its own name, the way the system lists them.
            ForEach([("en", "English"), ("de", "Deutsch"), ("es", "Español"), ("fr", "Français"), ("it", "Italiano"),
                     ("nl", "Nederlands"), ("pl", "Polski"), ("pt-BR", "Português (Brasil)"),
                     ("pt-PT", "Português (Portugal)"), ("tr", "Türkçe"), ("ru", "Русский"), ("uk", "Українська")],
                    id: \.0) { Text(verbatim: $0.1).tag($0.0) }
        }
    }
}
