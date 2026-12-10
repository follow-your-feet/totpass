import SwiftUI

/// Version and the links shown in "Über TOTPass" on the Mac and the iPhone.
enum About {
    static var version: String {
        let info = Bundle.main.infoDictionary
        return "\(info?["CFBundleShortVersionString"] as? String ?? "?") (\(info?["CFBundleVersion"] as? String ?? "?"))"
    }
    static let source = URL(string: "https://github.com/follow-your-feet/totpass")!
    /// Landing page in the app's language; the site only has German and English.
    static var website: URL { URL(string: Language.shared.code == "de" ? "https://www.follow-your-feet.com/totpass" : "https://www.follow-your-feet.com/en/totpass")! }
    static let privacy = URL(string: "https://www.follow-your-feet.com/totpass-privacy.html")!
    /// Mac app outside the App Store only (see AboutTab).
    static let donate = URL(string: "https://paypal.me/followyourfeet")!
    static let copyright = "© 2026 Follow Your Feet OÜ"
}
