import Combine
import SwiftUI
import UniformTypeIdentifiers

@main
enum Main {
    static func main() {
        // The bundle id used to be com.totpass.app: take the settings along once.
        let defaults = UserDefaults.standard
        if !defaults.bool(forKey: "settingsMoved") {
            defaults.set(true, forKey: "settingsMoved")
            for (key, value) in defaults.persistentDomain(forName: "com.totpass.app") ?? [:] { defaults.set(value, forKey: key) }
        }
        if CommandLine.arguments.contains("--selftest") {
            // The test compares German texts, whatever language the Mac runs in.
            defaults.setVolatileDomain(["AppleLanguages": ["de"]], forName: UserDefaults.argumentDomain)
            // A bundle without the English table would silently show German to everyone.
            if Bundle.main.bundlePath.hasSuffix(".app") {
                let table = Bundle.main.path(forResource: "Localizable", ofType: "strings", inDirectory: nil, forLocalization: "en")
                precondition(table.flatMap { NSDictionary(contentsOfFile: $0) }?["Einstellungen"] as? String == "Settings", "en.lproj missing")
            }
            selfTest()
        } else if NativeHost.isInvokedByBrowser {
            NativeHost.run()
        } else {
            // A `-demo` copy (screenshots) must not take the browsers away from the installed app.
            if !CommandLine.arguments.contains("-demo") { NativeHost.installManifests() }
            let delegate = AppDelegate()
            NSApplication.shared.delegate = delegate
            // The bundle is a regular app (no LSUIElement): switching an agent app to a Dock icon at run time
            // is unreliable, hiding the icon before the run loop starts is not.
            NSApp.setActivationPolicy(UserDefaults.standard.bool(forKey: "showDock") ? .regular : .accessory)
            NSApp.run()
        }
    }

    /// `TOTPass --selftest`: RFC 6238 vectors, URL matching, keychain round trip, host reply.
    static func selfTest() {
        let secret = "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ" // RFC 6238 test key "12345678901234567890"
        precondition(TOTP.code(secret: secret, at: Date(timeIntervalSince1970: 59)) == "287082")
        precondition(TOTP.code(secret: secret, at: Date(timeIntervalSince1970: 1_111_111_109)) == "081804")
        precondition(TOTP.code(secret: "not base32!") == nil)
        // Code tiles: next redraws after 27.5 s are the flash at 28.0 (dim) and 28.1 (bright); the period ends at 30.
        let entries = Array(CodeSchedule().entries(from: Date(timeIntervalSince1970: 27.5), mode: .normal).prefix(6)).map(\.timeIntervalSince1970)
        precondition(entries.map { ($0 * 10).rounded() } == [271, 280, 281, 290, 291, 300], "\(entries)")
        precondition(entries.map { CodeSchedule.dimmed(at: Date(timeIntervalSince1970: $0)) } == [false, true, false, true, false, false])

        let token = Token(issuer: "PayPal", account: "a@b.c", secret: secret, url: "https://www.paypal.com/signin")
        precondition(token.matches(pageURL: "https://paypal.com/x"))
        precondition(token.matches(pageURL: "https://login.paypal.com/"))
        precondition(!token.matches(pageURL: "https://evilpaypal.com/"))
        precondition(!token.matches(pageURL: "https://paypal.com.evil.io/"))
        precondition(!Token(secret: secret).matches(pageURL: "https://paypal.com/"))

        let service = "com.totpass.selftest"
        let cats = [Category(name: "PayPal", tokens: [token])]
        try! Keychain.save(cats, service: service)
        try! Keychain.save(cats, service: service) // update path
        precondition(try! Keychain.load(service: service) == cats)
        Keychain.delete(service: service)
        precondition(try! Keychain.load(service: service).isEmpty)

        // Data written before the notes field existed must still load.
        let legacy = #"[{"id":"\#(UUID())","name":"Alt","tokens":[{"id":"\#(UUID())","issuer":"X","account":"y","secret":"\#(secret)","url":""}]}]"#
        let decoded = try! JSONDecoder().decode([Category].self, from: Data(legacy.utf8))
        precondition(decoded[0].tokens[0].notes == nil && decoded[0].tokens[0].issuer == "X")

        let hit = NativeHost.reply(forURL: "https://www.paypal.com/", categories: cats)["matches"] as! [[String: String]]
        precondition(hit.count == 1 && hit[0]["code"]?.count == 6 && hit[0]["account"] == "a@b.c")
        precondition((NativeHost.reply(forURL: "https://example.com/", categories: cats)["matches"] as! [Any]).isEmpty)

        let store = Store.forTesting(cats)
        let second = Token(issuer: "Amazon", secret: secret)
        store.upsert(second, category: "")
        precondition(store.categories.map(\.name) == ["PayPal", Store.unsorted])
        precondition(store.categoryName(of: second.id) == Store.unsorted)
        store.moveToken(second.id, toCategory: cats[0].id, at: 0)
        precondition(store.categories[0].tokens.map(\.issuer) == ["Amazon", "PayPal"])
        store.moveToken(second.id, toCategory: cats[0].id, at: 2) // down within the list: lands at the end
        precondition(store.categories[0].tokens.map(\.issuer) == ["PayPal", "Amazon"])
        store.moveToken(second.id, toCategory: cats[0].id, at: 1) // dropped right where it is: no change
        precondition(store.categories[0].tokens.map(\.issuer) == ["PayPal", "Amazon"])
        store.moveCategory(store.categories[1].id, to: 0)
        precondition(store.categories.map(\.name) == [Store.unsorted, "PayPal"])
        store.moveCategory(store.categories[0].id, to: 2)
        precondition(store.categories.map(\.name) == ["PayPal", Store.unsorted])
        store.moveCategory(store.categories[1].id, to: 0)
        store.pruneEmptyCategories()
        precondition(store.categories.map(\.name) == ["PayPal"])
        store.upsert(second, category: "paypal") // same token, same category: stays in place
        precondition(store.categories[0].tokens.count == 2)

        let export = """
        [{"Issuer":"GitHub","Username":"me","Secret":"\(secret)","Period":30,"Digits":6,"Algorithm":"HMAC-SHA1","RowIndex":0},
         {"Issuer":"GitLab","Username":"one","Secret":"\(secret)"},
         {"Issuer":"GitLab","Username":"two","Secret":"\(secret)"},
         {"Issuer":"PayPal","Username":"new","Secret":"\(secret)"},
         {"Issuer":"PayPal","Username":"a@b.c","Secret":"\(secret)"},
         {"Issuer":"Steam","Username":"s","Secret":"\(secret)","Period":30,"Digits":8,"Algorithm":"HMAC-SHA1"},
         {"Issuer":"Bad","Username":"b","Secret":"!!!","Period":30,"Digits":6,"Algorithm":"HMAC-SHA256"}]
        """
        let foreign = Formats.otpManager(Data(export.utf8))!
        let summary = store.importTokens(store.categorized(foreign.tokens), unsupported: foreign.unsupported)
        precondition(summary == "4 importiert, 1 schon vorhanden, 2 nicht unterstützt: Steam / s, Bad / b.", summary)
        precondition(store.categories.map(\.name) == ["PayPal", Store.unsorted, "GitLab"])
        precondition(store.categories.map(\.tokens.count) == [3, 1, 2])
        precondition(Formats.otpManager(Data("{}".utf8)) == nil)

        let merged = Store.mergingSingles([Category(name: "A", tokens: [token]), Category(name: "B", tokens: [token, second]),
                                           Category(name: "C", tokens: [second])])
        precondition(merged.map(\.name) == ["B", Store.unsorted] && merged[1].tokens.count == 2)
        // Tokens saved before `notes` existed must still decode, and notes must survive a round trip.
        let old = try! JSONDecoder().decode([Category].self, from: Data(#"[{"id":"\#(UUID())","name":"A","tokens":[{"id":"\#(UUID())","issuer":"I","account":"a","secret":"\#(secret)","url":""}]}]"#.utf8))
        precondition(old[0].tokens[0].notes == nil && old[0].tokens[0].issuer == "I")
        let noted = [Category(name: "N", tokens: [Token(issuer: "I", secret: secret, notes: "Backup-Codes im Tresor")])]
        precondition(try! JSONDecoder().decode([Category].self, from: JSONEncoder().encode(noted)) == noted)
        // Backup: plain and encrypted round trip, wrong password, foreign JSON.
        precondition(try! Backup.read(Backup.export(noted, password: "")) == noted)
        let sealed = try! Backup.export(noted, password: "geheim")
        precondition(Backup.isEncrypted(sealed) && !String(decoding: sealed, as: UTF8.self).contains(secret))
        precondition(try! Backup.read(sealed, password: "geheim") == noted)
        precondition((try? Backup.read(sealed, password: "falsch")) == nil && (try? Backup.read(sealed)) == nil)
        precondition((try? Backup.read(Data(export.utf8))) == nil)
        let restored = Store.forTesting(noted)
        precondition(restored.importTokens(noted + cats) == "1 importiert, 1 schon vorhanden.")
        precondition(restored.categories.map(\.name) == ["N", "PayPal"])

        // Other apps' formats: otpauth URI, Google Authenticator transfer, OTP Manager JSON, QR images.
        precondition(TOTP.base32Encode(TOTP.base32Decode(secret)!) == secret)
        precondition(TOTP.base32Encode(Data("fooba".utf8)) == "MZXW6YTB" && TOTP.base32Encode(Data("f".utf8)) == "MY")
        let plain = Token(issuer: "Über Cloud", account: "a+b@c.de", secret: secret)
        func same(_ a: [Token], _ b: [Token]) -> Bool { a.map { [$0.issuer, $0.account, $0.secret] } == b.map { [$0.issuer, $0.account, $0.secret] } }
        precondition(same(Formats.otpauth(Formats.otpauth(for: plain))!.tokens, [plain]))
        precondition(same(Formats.otpauth("otpauth://totp/ACME:me@x.y?secret=\(secret.lowercased())&digits=6")!.tokens, [Token(issuer: "ACME", account: "me@x.y", secret: secret)]))
        precondition(Formats.otpauth("otpauth://totp/Steam:s?secret=\(secret)&digits=8")!.unsupported == ["Steam / s"])
        precondition(Formats.otpauth("otpauth://hotp/H:h?secret=\(secret)&counter=1")!.tokens.isEmpty)
        precondition(Formats.otpauth("https://example.com") == nil)
        let many = (0..<12).map { Token(issuer: $0 % 2 == 0 ? "Google" : "", account: "user\($0)", secret: secret) }
        let transfers = Formats.migration(for: many)
        precondition(transfers.count == 2 && same(transfers.compactMap(Formats.migration).flatMap(\.tokens), many))
        precondition(Formats.migration("otpauth-migration://offline?data=AAAA") == nil)
        precondition(same(Formats.otpManager(try! Formats.otpManager(for: many))!.tokens, many))
        precondition(Formats.qrStrings(inImage: Formats.qrPNG(transfers[0])!) == [transfers[0]])
        precondition(same(try! Formats.read(Formats.qrPNG(Formats.otpauth(for: plain))!).tokens, [plain]))
        precondition((try? Formats.read(Data("kein Bild".utf8))) == nil)
        for format in ExportFormat.allCases { precondition(try! format.wrapper(cats, password: "x").isDirectory == (format.contentType == .folder)) }

        // Moving between keychains: selected tokens change sides and keep their category.
        let moved = Store.moving([second.id], from: [Category(name: "A", tokens: [token]), Category(name: "B", tokens: [second])],
                                 into: [Category(name: "b", tokens: [token])])
        precondition(moved.from.map(\.name) == ["A"] && moved.into.map(\.tokens.count) == [2])
        if Keychain.available { // needs the entitlement, so only the Xcode build can check the synced keychain
            try! Keychain.save(cats, service: service, synced: true)
            precondition(try! Keychain.load(service: service, synced: true) == cats)
            precondition(try! Keychain.load(service: service, synced: false).isEmpty) // the two keychains are separate
            Keychain.delete(service: service, synced: true)
            precondition(try! Keychain.load(service: service, synced: true).isEmpty)
        }
        print("selftest ok, iCloud keychain: \(Keychain.available ? "available" : "not available in this build")")
    }
}

/// Which token form the Tokens tab shows; set from the status-item menu and from the tab itself.
final class Manager: ObservableObject {
    @Published var form: FormState?
}

#if DEBUG
// ponytail: website screenshots only. `-demo` shows made-up tokens in memory; release builds never have it.
private let demoStore: Store? = CommandLine.arguments.contains("-demo") ? {
    let en = Language.shared.code == "en"
    let (work, home) = en ? ("emma@clarke-studio.co.uk", "emma.clarke@fastmail.com") : ("lena@hoffmann-design.de", "lena.hoffmann@posteo.de")
    return Store.forTesting([
        Category(name: en ? "Work" : "Arbeit", tokens: [
            Token(issuer: "GitHub", account: work, secret: "543ENDUT2XIVPJ6MOCDPGURMJRS7JGFG"),
            Token(issuer: "Kontora", account: work, secret: "CJI4UVGHBEVYAQIJCPYHHYZDFLWX6GDO"),
            Token(issuer: "Slack", account: work, secret: "PGJ6VI7RYJQHZJO35NX55265D5CEO4OM"),
        ]),
        Category(name: en ? "Personal" : "Privat", tokens: [
            Token(issuer: "PayPal", account: home, secret: "PPAJQV7B4KY3E7PXLTET3WFNZFUVNUZV"),
            Token(issuer: "Google", account: home, secret: "4M4HXNSLC2KQQ5XDTTTKRQTLPYMWN5JQ"),
            Token(issuer: "Kontora", account: home, secret: "IHUUGWBUQW66J4G5S3VGJISWFCBRT2TD"),
        ]),
    ])
}() : nil

#else
private let demoStore: Store? = nil
#endif

/// Left click: popover bubble (display only). Right click: menu that opens the management window.
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSPopoverDelegate {
    private let store = demoStore ?? Store()
    private let manager = Manager()
    private let popover = NSPopover()
    private let bubbleScreen = BubbleScreen()
    private let tabs = NSTabViewController()
    private var statusItem: NSStatusItem!
    private var window: NSWindow?
    private var languageChange: AnyCancellable?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        // Same key as the app icon, without background (tools/make-icons.swift). SF Symbol if the file is missing.
        let icon = NSImage(named: "MenuIcon") ?? NSImage(systemSymbolName: "key.fill", accessibilityDescription: "TOTPass")
        icon?.isTemplate = true
        statusItem.button?.image = icon
        statusItem.button?.target = self
        statusItem.button?.action = #selector(statusItemClicked)
        statusItem.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])

        // A menu-bar-only app has no main menu, and without an Edit menu ⌘C/⌘V/⌘X/⌘A/⌘Z
        // are never routed to text fields. The menu itself stays invisible.
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        edit.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        let editItem = NSMenuItem()
        editItem.submenu = edit
        // The first menu is the application menu; it is only visible with the Dock icon turned on.
        let appItem = NSMenuItem()
        appItem.submenu = appMenu()
        NSApp.mainMenu = NSMenu()
        NSApp.mainMenu?.addItem(appItem)
        NSApp.mainMenu?.addItem(editItem)
        // SwiftUI follows a language switch by itself (`followsLanguage`); AppKit texts are set again here.
        languageChange = Language.shared.$code.dropFirst().receive(on: DispatchQueue.main).sink { [weak self] _ in
            guard let self else { return }
            appItem.submenu = appMenu()
            for (item, title) in zip(tabs.tabViewItems, tabTitles) {
                item.label = title
                item.image?.accessibilityDescription = title
            }
        }

        popover.behavior = .transient
        popover.delegate = self
        // Displays came or went (dock unplugged): an open bubble has the old size and place.
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.popover.performClose(nil); self?.measureScreen() }
        }
        HotKey.action = { [weak self] in self?.togglePopover() }
        HotKey.apply()
        if CommandLine.arguments.contains("--tabtest") { runTabTest() }
        // `TOTPass --show`: opens the bubble and reports whether it sits centred under the icon.
        #if DEBUG
        // `-demo --tab 4`: opens the window on that tab without the lock (App Store screenshots).
        if let i = CommandLine.arguments.firstIndex(of: "--tab"), i + 1 < CommandLine.arguments.count, let tab = Int(CommandLine.arguments[i + 1]) {
            DispatchQueue.main.async { self.openWindow(tab: tab) }
        }
        // `--grab out.png`: after 8 s the app saves its own front window as PNG (own windows need no screen-recording grant).
        if let i = CommandLine.arguments.firstIndex(of: "--grab"), i + 1 < CommandLine.arguments.count {
            let out = URL(fileURLWithPath: CommandLine.arguments[i + 1])
            func grab() {
                // wait for an early second of the 30 s period so the timer bar is short and blue
                guard Int(Date().timeIntervalSince1970) % 30 == 5 else { return DispatchQueue.main.asyncAfter(deadline: .now() + 0.2, execute: grab) }
                guard let w = NSApp.windows.first(where: { $0.isVisible && $0.title == "TOTPass" }) else { print("grab failed"); exit(1) }
                NSApp.activate(ignoringOtherApps: true); w.makeKeyAndOrderFront(nil)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    guard let img = CGWindowListCreateImage(.null, .optionIncludingWindow, CGWindowID(w.windowNumber), [.boundsIgnoreFraming, .bestResolution]) else { print("grab failed"); exit(1) }
                    try? NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:])?.write(to: out)
                    print("grab ok \(img.width)x\(img.height)"); exit(0)
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 8, execute: grab)
        }
        #endif
        #if DEBUG
        // `-demo --snapshot out.png`: the bubble's codes drawn at 2x straight into a PNG, for website screenshots.
        if let i = CommandLine.arguments.firstIndex(of: "--snapshot"), i + 1 < CommandLine.arguments.count {
            let view = VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) { ProgressBar.still(); Image(systemName: "gearshape").foregroundStyle(.secondary) }
                TokenGrid()
            }
            .padding(14).frame(width: 640).environmentObject(store).environment(\.colorScheme, .dark)
            let renderer = ImageRenderer(content: view)
            renderer.scale = 2
            if let image = renderer.cgImage {
                try? NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?
                    .write(to: URL(fileURLWithPath: CommandLine.arguments[i + 1]))
            }
            exit(0)
        }
        #endif
        if CommandLine.arguments.contains("--show") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.togglePopover() }
            for delay in [0.6, 1.5, 3.0] {
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [self] in
                    guard let icon = statusItem.button?.window?.frame, let bubble = popover.contentViewController?.view.window?.frame else { return }
                    print("show t=\(delay): icon midX \(icon.midX), bubble midX \(bubble.midX), bubble \(bubble), screen \(statusItem.button?.window?.screen?.frame ?? .zero)")
                    fflush(stdout)
                }
            }
        }
    }

    /// Click on the Dock icon: show the settings window, or bring it to the front.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showSettings()
        return false
    }

    /// Closing the window never quits; that takes the menu or a right click on the Dock icon.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    private func appMenu() -> NSMenu {
        let app = NSMenu()
        app.addItem(withTitle: tr("Einstellungen …"), action: #selector(showSettings), keyEquivalent: ",").target = self
        app.addItem(.separator())
        app.addItem(withTitle: tr("TOTPass beenden"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        return app
    }

    /// Labels of the window's tabs, in order.
    private var tabTitles: [String] { [tr("Allgemein"), tr("Ansicht"), "iCloud", tr("Sicherheit"), tr("Tokens"), tr("Über")] }

    @objc private func statusItemClicked() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true { showMenu() } else { togglePopover() }
    }

    private func togglePopover() {
        guard let button = statusItem.button else { return }
        if popover.isShown { return popover.performClose(nil) }
        Auth.gate("lockApp", tr("Codes anzeigen")) { [self] in
            NSApp.activate(ignoringOtherApps: true)
            store.reload() // another device may have changed the synced tokens
            measureScreen()
            // Built per opening and dropped in popoverDidClose: a closed popover keeps its view, and the
            // TimelineViews inside (progress bar 10×/s, codes 1×/s) went on ticking unseen, ~20 % CPU.
            let host = NSHostingController(rootView: BubbleView().environmentObject(store).environmentObject(bubbleScreen)
                .followsLanguage(rebuild: true))
            host.sizingOptions = .preferredContentSize // popover follows the SwiftUI content size
            popover.contentViewController = host
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    func popoverDidClose(_ notification: Notification) { popover.contentViewController = nil }

    /// The bubble is limited by the display that carries the status item, not the one with keyboard focus.
    private func measureScreen() {
        guard let size = (statusItem.button?.window?.screen ?? NSScreen.main)?.visibleFrame.size else { return }
        if size != bubbleScreen.size { bubbleScreen.size = size }
    }

    private func showMenu() {
        popover.performClose(nil)
        let menu = NSMenu()
        menu.addItem(withTitle: tr("Neuer Eintrag …"), action: #selector(newToken), keyEquivalent: "").target = self
        menu.addItem(withTitle: tr("Tokens bearbeiten …"), action: #selector(showTokens), keyEquivalent: "").target = self
        menu.addItem(withTitle: tr("Einstellungen …"), action: #selector(showSettings), keyEquivalent: "").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: tr("TOTPass beenden"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
        // Attach the menu only for this click, so the left click keeps opening the popover.
        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    /// `TOTPass --tabtest`: opens the new-token form, presses Tab three times and reports where focus went.
    private func runTabTest() {
        func focusedField() -> String {
            guard let editor = window?.firstResponder as? NSTextView, let field = editor.delegate as? NSTextField else {
                return "kein Textfeld (\(type(of: window?.firstResponder as Any)))"
            }
            return field.placeholderString ?? "?"
        }
        func fields(_ view: NSView) -> [NSTextField] {
            (view as? NSTextField).map { $0.isEditable ? [$0] : [] } ?? [] + view.subviews.flatMap(fields)
        }
        newToken()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [self] in
            guard let window, let content = window.contentView else { exit(1) }
            let all = fields(content)
            print("tabtest fields:", all.map { $0.placeholderString ?? "?" })
            func outline(_ view: NSView) -> NSOutlineView? { view as? NSOutlineView ?? view.subviews.lazy.compactMap(outline).first }
            if let list = outline(content) {
                let tokens = store.categories.map(\.tokens.count).reduce(0, +)
                print("tabtest outline rows:", list.numberOfRows, "expected:", store.categories.count + tokens)
            }
            print("tabtest start:", focusedField())
            if !(window.firstResponder is NSTextView), let first = all.first { window.makeFirstResponder(first) }
            var seen = [focusedField()]
            for _ in 0..<3 {
                let tab = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                           windowNumber: window.windowNumber, context: nil, characters: "\t",
                                           charactersIgnoringModifiers: "\t", isARepeat: false, keyCode: 48)!
                window.sendEvent(tab)
                RunLoop.current.run(until: Date().addingTimeInterval(0.2))
                seen.append(focusedField())
            }
            print("tabtest focus:", seen)
            exit(Set(seen).count == seen.count && !seen.contains { $0.hasPrefix("kein Textfeld") } ? 0 : 1)
        }
    }

    @objc fileprivate func showSettings() { showWindow(tab: 0) }

    @objc private func showTokens() {
        manager.form = nil
        showWindow(tab: 4)
    }

    @objc private func newToken() {
        manager.form = FormState(token: Token(), category: "", isNew: true)
        showWindow(tab: 4)
    }

    private func showWindow(tab: Int) {
        // The window shows secrets and the lock settings themselves, so the lock covers all of it.
        Auth.gate("lockApp", tr("Tokens und Einstellungen anzeigen")) { [self] in openWindow(tab: tab) }
    }

    private func openWindow(tab: Int) {
        store.reload()
        if window == nil {
            tabs.tabStyle = .toolbar // icon tabs in the title bar, like a classic preferences window
            let pages: [(String, AnyView)] = [
                ("gearshape", AnyView(GeneralTab().environmentObject(store))),
                ("rectangle.grid.2x2", AnyView(ViewTab())),
                ("icloud", AnyView(ICloudTab().environmentObject(store))),
                ("lock", AnyView(SecurityTab())),
                ("key", AnyView(TokensTab().environmentObject(store).environmentObject(manager))),
                ("info.circle", AnyView(AboutTab())),
            ]
            for ((symbol, view), title) in zip(pages, tabTitles) {
                let host = NSHostingController(rootView: view.followsLanguage(rebuild: true))
                host.sizingOptions = []
                host.title = "TOTPass" // the tab controller copies this into the title bar
                let item = NSTabViewItem(viewController: host)
                item.label = title
                item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: title)
                tabs.addTabViewItem(item)
            }
            let window = NSWindow(contentViewController: tabs)
            window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
            window.title = "TOTPass"
            window.setContentSize(NSSize(width: 820, height: 560))
            window.contentMinSize = NSSize(width: 700, height: 440) // both tabs fit without clipping
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.center()
            self.window = window
        }
        tabs.selectedTabViewItemIndex = tab
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        manager.form = nil
        store.pruneEmptyCategories()
    }
}

struct FormState {
    var token: Token
    var category: String
    var isNew: Bool
}

/// Usable size of the display under the status item; set by the app delegate on every opening.
final class BubbleScreen: ObservableObject {
    @Published var size = NSScreen.main?.visibleFrame.size ?? CGSize(width: 1440, height: 800)
}

/// The popover: progress bar and tokens, nothing else. Clicking a token copies its code.
struct BubbleView: View {
    @EnvironmentObject private var store: Store
    @AppStorage("columns") private var storedColumns = 3
    @AppStorage("width") private var storedWidth = 0.0 // 0 = derive from column count
    @AppStorage("showKeychain") private var showKeychain = false
    @AppStorage("showProgress") private var showProgress = true
    @AppStorage("showGear") private var showGear = true
    @State private var gridHeight: CGFloat = 20
    @AppStorage("height") private var storedHeight = 0.0 // of the token area; 0 = as tall as the tokens
    @State private var resizeStart: (mouse: CGPoint, width: CGFloat, height: CGFloat)?

    @EnvironmentObject private var bubbleScreen: BubbleScreen
    private var screen: CGSize { bubbleScreen.size }
    @AppStorage("tileRows") private var tileRows = false
    @AppStorage("digitPairs") private var digitPairs = false
    private var columns: CGFloat { CGFloat(min(max(storedColumns, 1), 10)) }
    /// What the tiles need: code beside the name takes about twice the room, pairs of digits a little more.
    private var minWidth: CGFloat {
        let tile: CGFloat = (tileRows ? 235 : 125) + (digitPairs ? 14 : 0)
        return columns * tile + (columns - 1) * 8 + 28
    }
    private var width: CGFloat {
        min(max(storedWidth > 0 ? storedWidth : minWidth + columns * 60, minWidth), screen.width - 20)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if showProgress || showGear || (showKeychain && Keychain.available) {
            HStack(spacing: 8) {
                if showProgress { ProgressBar() } else { Spacer(minLength: 0) }
                // Switches between the two keychains; each has its own tokens.
                if showKeychain, Keychain.available {
                    Button { store.useICloud(!store.iCloud) } label: {
                        Image(systemName: store.iCloud ? "icloud" : "internaldrive").foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .focusable(false)
                    .help(store.iCloud ? tr("iCloud-Schlüsselbund – klicken für lokalen Schlüsselbund")
                                       : tr("Lokaler Schlüsselbund – klicken für iCloud-Schlüsselbund"))
                }
                if showGear {
                    Button { NSApp.sendAction(#selector(AppDelegate.showSettings), to: nil, from: nil) } label: {
                        Image(systemName: "gearshape").foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .focusable(false)
                    .help("Einstellungen")
                }
            }
            .padding(.horizontal, 14)
            }
            if let error = store.error {
                Text(error).font(.caption).foregroundStyle(.red).padding(.horizontal, 14)
            }
            // As tall as the grid; scrolls only once the screen height is used up.
            ScrollView {
                TokenGrid()
                    .padding(.horizontal, 14) // inside the scroll view, so the scroll bar sits at the very edge
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { gridHeight = $0 }
            }
            .frame(height: scrollHeight)
        }
        .padding(.vertical, 14)
        .frame(width: width)
        .overlay(alignment: .leading) { resizeHandle(x: -1, y: false) }
        .overlay(alignment: .trailing) { resizeHandle(x: 1, y: false) }
        .overlay(alignment: .bottom) { resizeHandle(x: 0, y: true) }
        .overlay(alignment: .bottomLeading) { resizeHandle(x: -1, y: true) }
        .overlay(alignment: .bottomTrailing) { resizeHandle(x: 1, y: true) }
    }

    // ponytail: fixed reserve for bar, labels, padding and the popover arrow. If the bubble does not
    // fit below the icon, macOS opens it beside the icon instead of centred under it.
    private var maxScrollHeight: CGFloat { screen.height - 150 }
    /// Never taller than the tokens, the height the user dragged, or the display the bubble opens on.
    /// The display is measured on every opening, so a size set on a large monitor shrinks on a small one.
    private var scrollHeight: CGFloat {
        min(max(gridHeight, 20), storedHeight > 0 ? max(storedHeight, 80) : .infinity, maxScrollHeight)
    }

    /// Invisible strip along an edge or square in a bottom corner: drag it like a window edge.
    /// `x`: -1 left, 1 right, 0 neither; `y`: the bottom edge takes part.
    /// The popover stays centred under the icon and grows to both sides, hence the factor 2 for the width.
    private func resizeHandle(x: CGFloat, y: Bool) -> some View {
        let corner = x != 0 && y
        return Color.clear
            .frame(width: x == 0 ? nil : corner ? 12 : 5, height: y ? (corner ? 12 : 5) : nil)
            .contentShape(Rectangle())
            .onHover { inside in if inside { resizeCursor(x: x, y: y).push() } else { NSCursor.pop() } }
            .gesture(DragGesture(minimumDistance: 1)
                .onChanged { _ in
                    let mouse = NSEvent.mouseLocation // screen coordinates: stable while the window moves
                    let start = resizeStart ?? (mouse, width, scrollHeight)
                    resizeStart = start
                    if x != 0 { storedWidth = min(max(start.width + (mouse.x - start.mouse.x) * 2 * x, minWidth), screen.width - 20) }
                    if y { storedHeight = min(max(start.height + start.mouse.y - mouse.y, 80), maxScrollHeight) }
                }
                .onEnded { _ in
                    resizeStart = nil
                    // Dragged past the last token: back to "as tall as the tokens", so new tokens show without scrolling.
                    if storedHeight >= gridHeight { storedHeight = 0 }
                })
    }

    /// The cursors windows use on their edges. Before macOS 15 there is no public diagonal one.
    private func resizeCursor(x: CGFloat, y: Bool) -> NSCursor {
        if #available(macOS 15, *) {
            let position: NSCursor.FrameResizePosition =
                y ? (x < 0 ? .bottomLeft : x > 0 ? .bottomRight : .bottom) : (x < 0 ? .left : .right)
            return .frameResize(position: position, directions: .all)
        }
        return x != 0 ? .resizeLeftRight : .resizeUpDown
    }
}

/// "Tokens" tab of the management window: sidebar with collapsible categories, form for the selected entry.
struct TokensTab: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var manager: Manager
    @State private var selection: UUID?

    var body: some View {
        HStack(spacing: 0) {
            sidebar.frame(width: 260)
            Divider()
            detail
                .padding(20)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var sidebar: some View {
        VStack(spacing: 0) {
            SidebarOutline(store: store, categories: store.categories,
                           selection: manager.form == nil ? selection : nil) { id in
                manager.form = nil
                selection = id
            }
            if let error = store.error {
                Text(error).font(.caption).foregroundStyle(.red).padding(8)
            }
            Divider()
            HStack {
                Button {
                    manager.form = FormState(token: Token(), category: "", isNew: true)
                } label: {
                    Label("Neuer Token", systemImage: "plus")
                }
                .buttonStyle(.borderless)
                Spacer()
            }
            .padding(8)
        }
    }

    @ViewBuilder
    private var detail: some View {
        if let form = manager.form {
            TokenForm(original: form,
                      onSaved: { manager.form = nil; selection = $0.id },
                      onCancel: { manager.form = nil })
                .id(form.token.id)
        } else if let id = selection,
                  let category = store.categories.first(where: { $0.tokens.contains { $0.id == id } }),
                  let token = category.tokens.first(where: { $0.id == id }) {
            TokenForm(original: FormState(token: token, category: category.name == Store.unsorted ? "" : category.name, isNew: false),
                      onSaved: { _ in },
                      onDelete: { store.delete(id); selection = nil })
                .id("\(id)-\(category.id)") // fresh form when another entry is picked or it moves category
        } else {
            Text("Eintrag in der Seitenleiste auswählen oder neuen Token anlegen.").foregroundStyle(.secondary)
        }
    }
}

/// The sidebar as a native NSOutlineView. AppKit supplies what SwiftUI drag-and-drop lacks:
/// the insertion line, auto-scroll at the edges while dragging, and a plain "move" cursor.
struct SidebarOutline: NSViewRepresentable {
    let store: Store
    let categories: [Category]
    let selection: UUID?
    let onSelect: (UUID) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let outline = NSOutlineView()
        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("main"))
        outline.addTableColumn(column)
        outline.outlineTableColumn = column
        outline.headerView = nil
        outline.style = .inset // not .sourceList: its translucent backdrop differs from the rest of the window
        outline.backgroundColor = .clear
        outline.indentationPerLevel = 8
        outline.dataSource = context.coordinator
        outline.delegate = context.coordinator
        outline.registerForDraggedTypes([Coordinator.dragType])
        outline.setDraggingSourceOperationMask(.move, forLocal: true)
        context.coordinator.outline = outline
        let scroll = NSScrollView()
        scroll.documentView = outline
        scroll.hasVerticalScroller = true
        scroll.drawsBackground = false
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.sync()
    }

    /// Outline items must be objects with a stable identity; one node per category or token id.
    final class Node: NSObject {
        let id: UUID
        let isCategory: Bool
        init(id: UUID, isCategory: Bool) {
            self.id = id
            self.isCategory = isCategory
        }
    }

    final class Coordinator: NSObject, NSOutlineViewDataSource, NSOutlineViewDelegate {
        static let dragType = NSPasteboard.PasteboardType("com.totpass.node")
        var parent: SidebarOutline
        weak var outline: NSOutlineView?
        private var categories: [Category] = []
        private var nodes: [UUID: Node] = [:]
        private var collapsed: Set<UUID> = []
        private var loaded = false
        private var syncing = false // our own reload/selection must not echo back as user actions

        init(_ parent: SidebarOutline) { self.parent = parent }

        private func node(_ id: UUID, category: Bool) -> Node {
            if let node = nodes[id] { return node }
            let node = Node(id: id, isCategory: category)
            nodes[id] = node
            return node
        }

        private func category(_ id: UUID) -> Category? { categories.first { $0.id == id } }
        private func categoryID(ofToken id: UUID) -> UUID? { categories.first { $0.tokens.contains { $0.id == id } }?.id }

        func sync() {
            guard let outline else { return }
            syncing = true
            defer { syncing = false }
            if !loaded || categories != parent.categories {
                loaded = true
                categories = parent.categories
                outline.reloadData()
                for category in categories where !collapsed.contains(category.id) {
                    outline.expandItem(node(category.id, category: true))
                }
            }
            let row = parent.selection.map { outline.row(forItem: node($0, category: false)) } ?? -1
            if row != outline.selectedRow {
                if row >= 0 { outline.selectRowIndexes([row], byExtendingSelection: false) } else { outline.deselectAll(nil) }
            }
        }

        // MARK: Data

        func outlineView(_ outlineView: NSOutlineView, numberOfChildrenOfItem item: Any?) -> Int {
            guard let node = item as? Node else { return categories.count }
            return category(node.id)?.tokens.count ?? 0
        }

        func outlineView(_ outlineView: NSOutlineView, child index: Int, ofItem item: Any?) -> Any {
            guard let parentNode = item as? Node, let category = category(parentNode.id) else {
                return node(categories[index].id, category: true)
            }
            return node(category.tokens[index].id, category: false)
        }

        func outlineView(_ outlineView: NSOutlineView, isItemExpandable item: Any) -> Bool {
            (item as? Node)?.isCategory == true
        }

        // MARK: Rows

        func outlineView(_ outlineView: NSOutlineView, viewFor tableColumn: NSTableColumn?, item: Any) -> NSView? {
            guard let node = item as? Node else { return nil }
            if node.isCategory, let category = category(node.id) {
                return NSHostingView(rootView: HStack {
                    Text(category.name).font(.subheadline.bold())
                    Spacer()
                    Text("\(category.tokens.count)").font(.caption)
                }
                .foregroundStyle(.secondary)
                .padding(.trailing, 4)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading))
            }
            guard let token = categories.flatMap(\.tokens).first(where: { $0.id == node.id }) else { return nil }
            return NSHostingView(rootView: VStack(alignment: .leading, spacing: 1) {
                if !token.issuer.isEmpty { Text(token.issuer).fontWeight(.medium).lineLimit(1) }
                if !token.account.isEmpty {
                    Text(token.account)
                        .font(token.issuer.isEmpty ? .body : .caption)
                        .foregroundStyle(token.issuer.isEmpty ? .primary : .secondary)
                        .lineLimit(1).truncationMode(.middle)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading))
        }

        func outlineView(_ outlineView: NSOutlineView, heightOfRowByItem item: Any) -> CGFloat {
            guard let node = item as? Node, !node.isCategory,
                  let token = categories.flatMap(\.tokens).first(where: { $0.id == node.id }) else { return 26 }
            return token.issuer.isEmpty || token.account.isEmpty ? 26 : 38
        }

        func outlineView(_ outlineView: NSOutlineView, shouldSelectItem item: Any) -> Bool {
            (item as? Node)?.isCategory == false
        }

        func outlineViewSelectionDidChange(_ notification: Notification) {
            guard !syncing, let outline, let node = outline.item(atRow: outline.selectedRow) as? Node, !node.isCategory else { return }
            parent.onSelect(node.id)
        }

        func outlineViewItemDidCollapse(_ notification: Notification) {
            if !syncing, let node = notification.userInfo?["NSObject"] as? Node { collapsed.insert(node.id) }
        }

        func outlineViewItemDidExpand(_ notification: Notification) {
            if !syncing, let node = notification.userInfo?["NSObject"] as? Node { collapsed.remove(node.id) }
        }

        // MARK: Drag and drop

        func outlineView(_ outlineView: NSOutlineView, pasteboardWriterForItem item: Any) -> NSPasteboardWriting? {
            guard let node = item as? Node else { return nil }
            let pasteboardItem = NSPasteboardItem()
            pasteboardItem.setString((node.isCategory ? "c:" : "t:") + node.id.uuidString, forType: Coordinator.dragType)
            return pasteboardItem
        }

        private func dragged(_ info: NSDraggingInfo) -> Node? {
            guard let text = info.draggingPasteboard.string(forType: Coordinator.dragType),
                  let id = UUID(uuidString: String(text.dropFirst(2))) else { return nil }
            return node(id, category: text.hasPrefix("c:"))
        }

        /// Steers AppKit's proposal to a legal spot, so the insertion line always shows where the item will land:
        /// categories only between categories, tokens only inside a category.
        func outlineView(_ outlineView: NSOutlineView, validateDrop info: NSDraggingInfo,
                         proposedItem item: Any?, proposedChildIndex index: Int) -> NSDragOperation {
            guard let dragged = dragged(info), !categories.isEmpty else { return [] }
            let target = item as? Node
            if dragged.isCategory {
                if let target {
                    // Over a category or one of its tokens: line above that category.
                    let id = target.isCategory ? target.id : categoryID(ofToken: target.id)
                    guard let position = categories.firstIndex(where: { $0.id == id }) else { return [] }
                    outlineView.setDropItem(nil, dropChildIndex: position)
                } else if index < 0 {
                    outlineView.setDropItem(nil, dropChildIndex: categories.count) // empty area below: to the end
                }
                return .move
            }
            if let target {
                if target.isCategory { return .move } // between its tokens, or on the header = append
                // On a token: insert right above it.
                guard let id = categoryID(ofToken: target.id), let category = category(id),
                      let position = category.tokens.firstIndex(where: { $0.id == target.id }) else { return [] }
                outlineView.setDropItem(node(id, category: true), dropChildIndex: position)
                return .move
            }
            // Between two categories (or below all): end of the category above.
            let above = categories[index <= 0 ? (index < 0 ? categories.count - 1 : 0) : index - 1]
            outlineView.setDropItem(node(above.id, category: true), dropChildIndex: index == 0 ? 0 : above.tokens.count)
            return .move
        }

        func outlineView(_ outlineView: NSOutlineView, acceptDrop info: NSDraggingInfo, item: Any?, childIndex index: Int) -> Bool {
            guard let dragged = dragged(info) else { return false }
            if dragged.isCategory {
                parent.store.moveCategory(dragged.id, to: index < 0 ? categories.count : index)
            } else if let target = item as? Node, target.isCategory, let category = category(target.id) {
                collapsed.remove(target.id)
                parent.store.moveToken(dragged.id, toCategory: target.id, at: index < 0 ? category.tokens.count : index)
            } else {
                return false
            }
            return true
        }
    }
}

/// Categories with their tokens in a column grid (the popover content).
struct TokenGrid: View {
    @EnvironmentObject private var store: Store
    @AppStorage("columns") private var storedColumns = 3

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if store.categories.isEmpty {
                Text("Noch keine Tokens. Rechtsklick auf das Symbol → Neuer Eintrag.").foregroundStyle(.secondary)
            }
            ForEach(store.categories.filter { !$0.tokens.isEmpty }) { category in
                VStack(alignment: .leading, spacing: 6) {
                    Text(category.name).font(.subheadline.bold()).foregroundStyle(.secondary)
                    // Same tile height within a category: reserve the issuer line if any tile shows one.
                    let issuerLine = category.tokens.contains { !TokenTile.issuer(of: $0, in: category.name).isEmpty }
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: min(max(storedColumns, 1), 10)), spacing: 8) {
                        ForEach(category.tokens) { token in
                            TokenTile(token: token, categoryName: category.name, issuerLine: issuerLine)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Fills left to right over each 30 s window, red for the last 5 s.
/// Core Animation runs the fill in the render server: the app wakes only at the colour switch and the
/// period end instead of redrawing SwiftUI 10×/s (that cost ~15 % CPU while the bubble was open).
struct ProgressBar: View {
    var body: some View { Bar().frame(height: 5) }

    private struct Bar: NSViewRepresentable {
        func makeNSView(context: Context) -> BarView { BarView() }
        func updateNSView(_ view: BarView, context: Context) {}
    }

    /// Still image of the bar for `ImageRenderer`, which cannot draw AppKit views.
    static func still(at date: Date = .now) -> some View {
        let elapsed = date.timeIntervalSince1970.truncatingRemainder(dividingBy: TOTP.period)
        return GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(.quaternary)
                Capsule().fill(TOTP.period - elapsed <= 5 ? Color.red : Color.accentColor)
                    .frame(width: geo.size.width * elapsed / TOTP.period)
            }
        }
        .frame(height: 5)
    }
}

private final class BarView: NSView {
    private let track = CALayer(), fill = CALayer()
    private var timer: Timer?

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        fill.anchorPoint = .zero
        layer?.addSublayer(track)
        layer?.addSublayer(fill)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func layout() { super.layout(); restart() }
    override func viewDidMoveToWindow() { window == nil ? stop() : restart() }
    override func viewDidChangeEffectiveAppearance() { restart() }

    private func stop() {
        timer?.invalidate()
        fill.removeAllAnimations()
    }

    /// Draws the bar for now and animates it linearly to the next change: red at 25 s, empty at 30 s.
    private func restart() {
        stop()
        guard window != nil, bounds.width > 0 else { return }
        let now = Date().timeIntervalSince1970
        let elapsed = now.truncatingRemainder(dividingBy: TOTP.period)
        let red = TOTP.period - elapsed <= 5
        let next = red ? TOTP.period : TOTP.period - 5 // elapsed time at the next change
        let w = bounds.width, h = bounds.height
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        effectiveAppearance.performAsCurrentDrawingAppearance {
            track.backgroundColor = NSColor.quaternaryLabelColor.cgColor
            fill.backgroundColor = (red ? NSColor.systemRed : NSColor.controlAccentColor).cgColor
        }
        track.frame = bounds
        track.cornerRadius = h / 2
        fill.cornerRadius = h / 2
        fill.frame = CGRect(x: 0, y: 0, width: w * next / TOTP.period, height: h)
        CATransaction.commit()
        let grow = CABasicAnimation(keyPath: "bounds.size.width")
        grow.fromValue = w * elapsed / TOTP.period
        grow.toValue = w * next / TOTP.period
        grow.duration = next - elapsed
        fill.add(grow, forKey: "grow")
        // +10 ms so the next run is past the boundary, not just before it.
        timer = Timer.scheduledTimer(withTimeInterval: next - elapsed + 0.01, repeats: false) { [weak self] _ in self?.restart() }
    }
}

/// When a code tile redraws: at each period start (new code), and in the last 3 s once per second
/// dimmed for 0.1 s (the code flashes before it runs out).
struct CodeSchedule: TimelineSchedule {
    private static let offsets: [TimeInterval] = [0] + (27...29).flatMap { [Double($0), Double($0) + 0.1] }

    static func dimmed(at date: Date) -> Bool {
        let elapsed = date.timeIntervalSince1970.truncatingRemainder(dividingBy: TOTP.period)
        // Entry dates land exactly on .0 / .1, so 0.05 is safely between them.
        return elapsed >= TOTP.period - 3 && elapsed.truncatingRemainder(dividingBy: 1) < 0.05
    }

    func entries(from start: Date, mode: TimelineScheduleMode) -> AnyIterator<Date> {
        let p = TOTP.period, s = start.timeIntervalSince1970
        var periodStart = s - s.truncatingRemainder(dividingBy: p)
        // Begin at the last entry not after `start`, so the first frame shows the current state.
        var i = Self.offsets.lastIndex { periodStart + $0 <= s } ?? 0
        return AnyIterator {
            defer {
                i += 1
                if i == Self.offsets.count { i = 0; periodStart += p }
            }
            return Date(timeIntervalSince1970: periodStart + Self.offsets[i])
        }
    }
}

/// One token in the popover: issuer, account, current code. A click copies the code.
struct TokenTile: View {
    let token: Token
    let categoryName: String
    let issuerLine: Bool
    var codeOnly = false // just the code, centred (preview in the token form)
    @State private var copied = false
    @State private var hovering = false
    @AppStorage("tileRows") private var tileRows = false     // code beside the name instead of below it
    @AppStorage("digitPairs") private var digitPairs = false // 12 34 56 instead of 123 456
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var names: some View {
        VStack(alignment: .leading, spacing: 2) {
            if issuerLine {
                Text(shownIssuer.isEmpty ? " " : shownIssuer).font(.callout.weight(.semibold)).lineLimit(1)
            }
            if !codeOnly {
                Text(token.account.isEmpty ? " " : token.account)
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
            }
        }
    }

    private var code: some View {
        // Wakes only when something changes: the new code at the period start, and the flashes of the last 3 s.
        TimelineView(CodeSchedule()) { context in
            Text(copied ? tr("Kopiert") : display(TOTP.code(secret: token.secret, at: context.date)))
                .font(.system(size: 22, weight: .light, design: .monospaced))
                .lineLimit(1).fixedSize()
                .opacity(CodeSchedule.dimmed(at: context.date) && !reduceMotion ? 0.25 : 1)
                .animation(.easeInOut(duration: 0.05), value: CodeSchedule.dimmed(at: context.date))
        }
    }

    var body: some View {
        Button(action: copy) {
            Group {
                if tileRows && !codeOnly {
                    HStack(spacing: 8) { names; Spacer(minLength: 0); code }
                } else {
                    VStack(alignment: .leading, spacing: 2) { names; code }
                }
            }
            .frame(maxWidth: .infinity, alignment: codeOnly ? .center : .leading)
            .padding(codeOnly ? 14 : 8)
            // Lighter under the pointer.
            .background(Color.primary.opacity(hovering ? 0.2 : 0.08), in: RoundedRectangle(cornerRadius: 8))
            .contentShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .focusable(false)
        .onHover { hovering = $0 }
        .help("Klicken kopiert den Code")
    }

    /// The issuer to display: nothing when empty or when the category already says it.
    static func issuer(of token: Token, in categoryName: String) -> String {
        token.issuer.caseInsensitiveCompare(categoryName) == .orderedSame ? "" : token.issuer
    }

    private var shownIssuer: String { TokenTile.issuer(of: token, in: categoryName) }

    private func display(_ code: String?) -> String {
        guard let code else { return tr("ungültig") }
        return digitPairs ? [code.prefix(2), code.dropFirst(2).prefix(2), code.suffix(2)].joined(separator: " ")
                          : code.prefix(3) + " " + code.suffix(3)
    }

    private func copy() {
        guard let code = TOTP.code(secret: token.secret) else { return }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(code, forType: .string)
        // Asks clipboard managers not to keep the code in their history.
        pasteboard.setString("", forType: NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType"))
        copied = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { copied = false }
    }
}

/// Form for a new or an existing token. The secret stays masked unless the eye is clicked.
struct TokenForm: View {
    @EnvironmentObject private var store: Store
    let original: FormState
    let onSaved: (Token) -> Void
    var onCancel: (() -> Void)?
    var onDelete: (() -> Void)?
    @State private var state: FormState
    @State private var showSecret: Bool
    @State private var confirmDelete = false
    @State private var problem: String?

    init(original: FormState, onSaved: @escaping (Token) -> Void, onCancel: (() -> Void)? = nil, onDelete: (() -> Void)? = nil) {
        self.original = original
        self.onSaved = onSaved
        self.onCancel = onCancel
        self.onDelete = onDelete
        _state = State(initialValue: original)
        _showSecret = State(initialValue: original.isNew) // a new secret is pasted in, so show it
    }

    private var changed: Bool { state.token != original.token || state.category != original.category }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(original.isNew ? tr("Neues Token") : tr("Token bearbeiten")).font(.headline)
            Form {
                LabeledContent("Kategorie") {
                    HStack {
                        TextField("", text: $state.category, prompt: Text("leer = \(Store.unsorted)")).labelsHidden()
                        Menu {
                            ForEach(store.categories) { category in
                                Button(category.name) { state.category = category.name }
                            }
                        } label: {
                            EmptyView() // the system draws the menu arrow
                        }
                        .menuStyle(.borderlessButton)
                        .accessibilityLabel("Vorhandene Kategorie wählen")
                        .focusable(false) // otherwise Tab stops on the chevron instead of the next field
                        .fixedSize()
                        .disabled(store.categories.isEmpty)
                        .help("Vorhandene Kategorie wählen")
                    }
                }
                TextField("Issuer", text: $state.token.issuer, prompt: Text("optional, z. B. Amazon AWS"))
                TextField("Account", text: $state.token.account, prompt: Text("Benutzername oder E-Mail"))
                LabeledContent("Secret") {
                    HStack {
                        if showSecret {
                            TextField("", text: $state.token.secret, prompt: Text("Base32")).labelsHidden()
                        } else {
                            SecureField("", text: $state.token.secret, prompt: Text("Base32")).labelsHidden()
                        }
                        Button { showSecret.toggle() } label: { Image(systemName: showSecret ? "eye.slash" : "eye") }
                            .buttonStyle(.borderless)
                            .focusable(false)
                            .help(showSecret ? tr("Secret verbergen") : tr("Secret anzeigen"))
                    }
                }
                TextField("URL", text: $state.token.url, prompt: Text("für Browser-Ausfüllen, z. B. paypal.com"))
                TextField("Notizen", text: Binding(get: { state.token.notes ?? "" },
                                                   set: { state.token.notes = $0.isEmpty ? nil : $0 }),
                          prompt: Text("nur hier sichtbar"), axis: .vertical)
                    .lineLimit(3...8)
            }
            if let problem { Text(problem).font(.caption).foregroundStyle(.red) }
            HStack {
                if let onDelete {
                    // Two clicks to delete: a lost secret cannot be recovered.
                    Button(confirmDelete ? tr("Wirklich löschen?") : tr("Löschen"), role: .destructive) {
                        if confirmDelete { onDelete() } else { confirmDelete = true }
                    }
                }
                Spacer()
                if let onCancel { Button("Abbrechen", action: onCancel).keyboardShortcut(.cancelAction) }
                Button("Speichern", action: save).keyboardShortcut(.defaultAction).disabled(!changed)
            }
            // Live preview as soon as the secret is valid; a click copies the code, saved or not.
            if TOTP.code(secret: cleanSecret) != nil {
                TokenTile(token: Token(secret: cleanSecret), categoryName: "", issuerLine: false, codeOnly: true)
                ProgressBar() // how long this code is still valid, as in the bubble
            }
        }
        .textFieldStyle(.roundedBorder)
        .frame(maxWidth: 480)
    }

    private var cleanSecret: String { state.token.secret.filter { !$0.isWhitespace && $0 != "-" }.uppercased() }

    private func save() {
        var token = state.token
        token.issuer = token.issuer.trimmingCharacters(in: .whitespaces)
        token.account = token.account.trimmingCharacters(in: .whitespaces)
        token.url = token.url.trimmingCharacters(in: .whitespaces)
        token.secret = cleanSecret
        guard !token.issuer.isEmpty || !token.account.isEmpty else { problem = tr("Issuer oder Account angeben."); return }
        guard TOTP.code(secret: token.secret) != nil else { problem = tr("Secret ist kein gültiges Base32."); return }
        problem = nil
        store.upsert(token, category: state.category)
        onSaved(token)
    }
}
