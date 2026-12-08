import AppKit
import LocalAuthentication

/// A browser extension that has talked to the app. It gets codes only once `allowed`.
struct ExtensionLink: Codable, Identifiable, Equatable {
    var browser: String // name of the app that started the host, e.g. "Google Chrome"
    var origin: String  // chrome-extension://<id>/ or the Firefox add-on id
    var allowed = false
    var lastUsed = Date()
    var id: String { browser + "|" + origin }

    /// Shared between the app and the host processes the browsers start (same preferences domain).
    static var all: [ExtensionLink] {
        get { UserDefaults.standard.data(forKey: "extensions").flatMap { try? JSONDecoder().decode([ExtensionLink].self, from: $0) } ?? [] }
        set { UserDefaults.standard.set(try? JSONEncoder().encode(newValue), forKey: "extensions") }
    }
}

/// Browser native-messaging host. The browser launches this same binary and talks
/// length-prefixed JSON over stdio — no network port, no socket.
enum NativeHost {
    static let name = "com.totpass.host"
    /// Chrome Web Store build, and the unpacked development copy (ID derived from "key" in extension/manifest.json).
    static let chromeExtensionIDs = ["ohjglkiedglhkhanbhkllknnhjfpmkfb", "kdpmofabflifkpcglhkpehbflhfanimo"]
    static let firefoxExtensionID = "totpass@follow-your-feet.com"

    /// Browsers pass the calling extension's origin (Chrome) or ID (Firefox) as an argument.
    static var isInvokedByBrowser: Bool {
        CommandLine.arguments.dropFirst().contains { $0.hasPrefix("chrome-extension://") || $0 == firefoxExtensionID }
    }

    /// Only tokens whose stored URL matches the page are ever handed to the browser.
    static func reply(forURL url: String, categories: [Category]) -> [String: Any] {
        let matches = categories.flatMap(\.tokens).filter { $0.matches(pageURL: url) }.compactMap { t in
            TOTP.code(secret: t.secret).map { ["issuer": t.issuer, "account": t.account, "code": $0] }
        }
        return ["matches": matches]
    }

    static func run() {
        let stdin = FileHandle.standardInput
        var response: [String: Any]
        let header = stdin.readData(ofLength: 4)
        let length = header.count == 4 ? Int(header.withUnsafeBytes { $0.loadUnaligned(as: UInt32.self) }) : 0
        if length > 0, length < 65_536,
           let message = try? JSONSerialization.jsonObject(with: stdin.readData(ofLength: length)) as? [String: Any],
           let url = message["url"] as? String {
            do {
                let answer = reply(forURL: url, categories: try Keychain.load())
                let count = (answer["matches"] as? [Any])?.count ?? 0
                let check = message["check"] as? Bool == true
                var links = ExtensionLink.all
                let origin = CommandLine.arguments.dropFirst().first { $0.hasPrefix("chrome-extension://") || $0 == firefoxExtensionID } ?? "?"
                let browser = NSRunningApplication(processIdentifier: getppid())?.localizedName ?? "Browser"
                var link = links.first { $0.browser == browser && $0.origin == origin } ?? ExtensionLink(browser: browser, origin: origin)
                var justAuthorized = false
                if !link.allowed, !check {
                    // First real request of this extension in this browser: the user confirms it once.
                    justAuthorized = authenticated(tr("die Browser-Erweiterung in %@ mit TOTPass verbinden", browser), withoutPassword: false)
                    link.allowed = justAuthorized
                }
                if !link.allowed {
                    // Unknown extensions learn nothing, not even whether a token exists.
                    response = check ? ["has": false] : ["error": tr("Diese Browser-Erweiterung ist nicht freigegeben. In TOTPass unter Einstellungen → Sicherheit erlauben.")]
                } else if check {
                    response = ["has": count > 0] // only yes or no: needs no unlocking
                } else if count > 0, !justAuthorized, UserDefaults.standard.bool(forKey: "lockApp"),
                          !authenticated(tr("einen Code im Browser ausfüllen"), withoutPassword: true) {
                    response = ["error": tr("TOTPass ist gesperrt.")]
                } else {
                    response = answer
                }
                // Remember the extension: new ones show up in the settings, used ones get a fresh date.
                if !check || !links.contains(where: { $0.id == link.id }) {
                    if !check { link.lastUsed = Date() }
                    links.removeAll { $0.id == link.id }
                    links.append(link)
                    ExtensionLink.all = links
                    UserDefaults.standard.synchronize()
                }
            } catch { response = ["error": error.localizedDescription] }
        } else {
            response = ["error": tr("Ungültige Anfrage")]
        }
        let body = try! JSONSerialization.data(withJSONObject: response)
        var size = UInt32(body.count)
        FileHandle.standardOutput.write(Data(bytes: &size, count: 4) + body)
    }

    /// Touch ID or the password, in the system dialog. Blocks until it is answered.
    /// `withoutPassword`: the answer on a Mac that has no password at all and so cannot ask.
    private static func authenticated(_ reason: String, withoutPassword: Bool) -> Bool {
        let context = LAContext()
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) else { return withoutPassword }
        let done = DispatchSemaphore(value: 0)
        var ok = false
        context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { success, _ in
            ok = success
            done.signal()
        }
        done.wait()
        return ok
    }

    /// Registers this binary as native-messaging host for Chrome and Firefox (per user, no admin rights).
    static func installManifests() {
        guard let exe = Bundle.main.executablePath else { return }
        // In the App Store sandbox the home folder is the app's container; the browsers read the real one.
        let home = getpwuid(getuid()).map { String(cString: $0.pointee.pw_dir) } ?? NSHomeDirectory()
        let support = URL(fileURLWithPath: home).appendingPathComponent("Library/Application Support")
        let targets: [(browserDir: String, bundleID: String, key: String, values: [String])] = [
            ("Google/Chrome", "com.google.Chrome", "allowed_origins", chromeExtensionIDs.map { "chrome-extension://\($0)/" }),
            ("Mozilla", "org.mozilla.firefox", "allowed_extensions", [firefoxExtensionID]),
        ]
        for t in targets {
            let browser = support.appendingPathComponent(t.browserDir)
            // The sandbox may hide the browser's folder, so also ask Launch Services whether it is installed.
            guard FileManager.default.fileExists(atPath: browser.path)
                    || NSWorkspace.shared.urlForApplication(withBundleIdentifier: t.bundleID) != nil else { continue }
            let dir = browser.appendingPathComponent("NativeMessagingHosts")
            let manifest: [String: Any] = [
                "name": name, "description": "TOTPass", "path": exe, "type": "stdio", t.key: t.values,
            ]
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            try? JSONSerialization.data(withJSONObject: manifest, options: [.prettyPrinted, .withoutEscapingSlashes])
                .write(to: dir.appendingPathComponent("\(name).json"))
        }
    }
}
