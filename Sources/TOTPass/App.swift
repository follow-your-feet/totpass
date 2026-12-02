import ServiceManagement
import SwiftUI
import UniformTypeIdentifiers

@main
enum Main {
    static func main() {
        if CommandLine.arguments.contains("--selftest") {
            selfTest()
        } else if NativeHost.isInvokedByBrowser {
            NativeHost.run()
        } else {
            NativeHost.installManifests()
            let delegate = AppDelegate()
            NSApplication.shared.delegate = delegate
            NSApp.setActivationPolicy(.accessory)
            NSApp.run()
        }
    }

    /// `TOTPass --selftest`: RFC 6238 vectors, URL matching, keychain round trip, host reply.
    static func selfTest() {
        let secret = "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ" // RFC 6238 test key "12345678901234567890"
        precondition(TOTP.code(secret: secret, at: Date(timeIntervalSince1970: 59)) == "287082")
        precondition(TOTP.code(secret: secret, at: Date(timeIntervalSince1970: 1_111_111_109)) == "081804")
        precondition(TOTP.code(secret: "not base32!") == nil)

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

        let hit = NativeHost.reply(forURL: "https://www.paypal.com/", categories: cats)["matches"] as! [[String: String]]
        precondition(hit.count == 1 && hit[0]["code"]?.count == 6 && hit[0]["account"] == "a@b.c")
        precondition((NativeHost.reply(forURL: "https://example.com/", categories: cats)["matches"] as! [Any]).isEmpty)

        let store = Store.forTesting(cats)
        let second = Token(issuer: "Amazon", secret: secret)
        store.upsert(second, category: "")
        precondition(store.categories.map(\.name) == ["PayPal", Store.unsorted])
        precondition(store.categoryName(of: second.id) == Store.unsorted)
        store.moveToken(second.id, toCategory: cats[0].id, onto: token.id)
        precondition(store.categories[0].tokens.map(\.issuer) == ["Amazon", "PayPal"])
        store.moveToken(second.id, toCategory: cats[0].id, onto: token.id)
        precondition(store.categories[0].tokens.map(\.issuer) == ["PayPal", "Amazon"])
        store.moveCategory(store.categories[1].id, onto: cats[0].id)
        precondition(store.categories.map(\.name) == [Store.unsorted, "PayPal"])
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
        let summary = store.importOTPManager(Data(export.utf8))
        precondition(summary == "4 importiert, 1 schon vorhanden, 2 nicht unterstützt: Steam / s, Bad / b.", summary)
        precondition(store.categories.map(\.name) == ["PayPal", Store.unsorted, "GitLab"])
        precondition(store.categories.map(\.tokens.count) == [3, 1, 2])
        precondition(store.importOTPManager(Data("{}".utf8)).hasPrefix("Datei ist kein"))

        let merged = Store.mergingSingles([Category(name: "A", tokens: [token]), Category(name: "B", tokens: [token, second]),
                                           Category(name: "C", tokens: [second])])
        precondition(merged.map(\.name) == ["B", Store.unsorted] && merged[1].tokens.count == 2)
        print("selftest ok, keychain: \(Keychain.synced ? "iCloud-synced" : "local")")
    }
}

/// Which token form the Tokens tab shows; set from the status-item menu and from the tab itself.
final class Manager: ObservableObject {
    @Published var form: FormState?
}

/// Left click: popover bubble (display only). Right click: menu that opens the management window.
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let store = Store()
    private let manager = Manager()
    private let popover = NSPopover()
    private let tabs = NSTabViewController()
    private var statusItem: NSStatusItem!
    private var window: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "key.fill", accessibilityDescription: "TOTPass")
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
        NSApp.mainMenu = NSMenu()
        NSApp.mainMenu?.addItem(editItem)

        let host = NSHostingController(rootView: BubbleView().environmentObject(store))
        host.sizingOptions = .preferredContentSize // popover follows the SwiftUI content size
        popover.contentViewController = host
        popover.behavior = .transient
        if CommandLine.arguments.contains("--tabtest") { runTabTest() }
        if CommandLine.arguments.contains("--show") { DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.togglePopover() } }
    }

    @objc private func statusItemClicked() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true { showMenu() } else { togglePopover() }
    }

    private func togglePopover() {
        guard let button = statusItem.button else { return }
        if popover.isShown { return popover.performClose(nil) }
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }

    private func showMenu() {
        popover.performClose(nil)
        let menu = NSMenu()
        menu.addItem(withTitle: "Neuer Eintrag …", action: #selector(newToken), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Tokens bearbeiten …", action: #selector(showTokens), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Einstellungen …", action: #selector(showSettings), keyEquivalent: "").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "TOTPass beenden", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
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

    @objc private func showSettings() { showWindow(tab: 0) }

    @objc private func showTokens() {
        manager.form = nil
        showWindow(tab: 1)
    }

    @objc private func newToken() {
        manager.form = FormState(token: Token(), category: "", isNew: true)
        showWindow(tab: 1)
    }

    private func showWindow(tab: Int) {
        if window == nil {
            tabs.tabStyle = .toolbar // icon tabs in the title bar, like a classic preferences window
            let pages: [(String, String, AnyView)] = [
                ("Einstellungen", "gearshape", AnyView(SettingsTab().environmentObject(store))),
                ("Tokens", "key", AnyView(TokensTab().environmentObject(store).environmentObject(manager))),
            ]
            for (title, symbol, view) in pages {
                let host = NSHostingController(rootView: view)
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

/// The popover: progress bar and tokens, nothing else. Clicking a token copies its code.
struct BubbleView: View {
    @EnvironmentObject private var store: Store
    @AppStorage("columns") private var storedColumns = 3
    @AppStorage("width") private var storedWidth = 0.0 // 0 = derive from column count
    @State private var gridHeight: CGFloat = 20
    @State private var resizeStart: (mouseX: CGFloat, width: CGFloat)?

    private var screen: CGSize { NSScreen.main?.visibleFrame.size ?? CGSize(width: 1440, height: 800) }
    private var width: CGFloat {
        min(max(storedWidth > 0 ? storedWidth : Double(min(max(storedColumns, 1), 10)) * 200 + 28, 360), screen.width - 20)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ProgressBar()
            if let error = store.error {
                Text(error).font(.caption).foregroundStyle(.red)
            }
            // As tall as the grid; scrolls only once the screen height is used up.
            ScrollView {
                TokenGrid()
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { gridHeight = $0 }
            }
            .frame(height: min(max(gridHeight, 20), screen.height - 80))
        }
        .padding(14)
        .frame(width: width)
        .overlay(alignment: .bottomTrailing) { resizeGrip }
    }

    /// Drag sideways to change the width. The popover is centred under the icon and grows
    /// to both sides, hence the factor 2 to keep the grip under the pointer.
    private var resizeGrip: some View {
        Image(systemName: "arrow.left.and.right")
            .font(.system(size: 9, weight: .bold))
            .foregroundStyle(.secondary)
            .padding(4)
            .contentShape(Rectangle())
            .help("Ziehen ändert die Breite")
            .onHover { inside in if inside { NSCursor.resizeLeftRight.push() } else { NSCursor.pop() } }
            .gesture(DragGesture(minimumDistance: 1)
                .onChanged { _ in
                    let mouseX = NSEvent.mouseLocation.x // screen coordinates: stable while the window moves
                    let start = resizeStart ?? (mouseX, width)
                    resizeStart = start
                    storedWidth = min(max(start.width + (mouseX - start.mouseX) * 2, 360), screen.width - 20)
                }
                .onEnded { _ in resizeStart = nil })
    }
}

/// "Tokens" tab of the management window: sidebar with collapsible categories, form for the selected entry.
struct TokensTab: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var manager: Manager
    @State private var selection: UUID?
    @State private var collapsed: Set<UUID> = []
    /// Payload ("t:<uuid>" / "c:<uuid>") of what is being dragged, and of the row or header under the pointer.
    @State private var dragging: String?
    @State private var targeted: String?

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
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 4) {
                    ForEach(store.categories) { category in
                        VStack(alignment: .leading, spacing: 2) {
                            header(category)
                            if !collapsed.contains(category.id) {
                                ForEach(category.tokens) { token in row(token, in: category) }
                            }
                        }
                        // Line where a dragged category would land: above this one, or below it when coming from above.
                        .overlay(alignment: categoryLandsAfter(category) ? .bottom : .top) {
                            if categoryIsTarget(category) { dropLine }
                        }
                    }
                }
                .padding(8)
            }
            // A cancelled drag sends no "ended" event; the next plain mouse move clears its traces.
            .onContinuousHover { _ in
                if NSEvent.pressedMouseButtons == 0, dragging != nil || targeted != nil {
                    dragging = nil
                    targeted = nil
                }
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

    private var dropLine: some View {
        Capsule().fill(Color.accentColor).frame(height: 3).allowsHitTesting(false)
    }

    private var draggingToken: UUID? { dragging.flatMap { $0.hasPrefix("t:") ? UUID(uuidString: String($0.dropFirst(2))) : nil } }
    private var draggingCategory: UUID? { dragging.flatMap { $0.hasPrefix("c:") ? UUID(uuidString: String($0.dropFirst(2))) : nil } }

    /// A dragged category targets this one when the pointer is over its header or any of its rows.
    private func categoryIsTarget(_ category: Category) -> Bool {
        guard let dragged = draggingCategory, dragged != category.id, let targeted else { return false }
        return targeted == "c:\(category.id.uuidString)" || category.tokens.contains { targeted == "t:\($0.id.uuidString)" }
    }

    /// Mirrors Store.moveCategory: the dragged one takes the target's place, so coming from above it ends up below.
    private func categoryLandsAfter(_ category: Category) -> Bool {
        guard let from = store.categories.firstIndex(where: { $0.id == draggingCategory }),
              let to = store.categories.firstIndex(where: { $0.id == category.id }) else { return false }
        return from < to
    }

    /// Mirrors Store.moveToken: within one category a token dragged downwards lands below the target.
    private func tokenLandsAfter(_ token: Token, in category: Category) -> Bool {
        guard let from = category.tokens.firstIndex(where: { $0.id == draggingToken }),
              let to = category.tokens.firstIndex(where: { $0.id == token.id }) else { return false }
        return from < to
    }

    private func track(_ key: String) -> (Bool) -> Void {
        { inside in if inside { targeted = key } else if targeted == key { targeted = nil } }
    }

    private func dragPreview(_ text: String, payload: String) -> some View {
        Text(text)
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 6))
            .onAppear { dragging = payload } // the preview appears exactly when a drag starts
    }

    /// Click folds the category; drag sorts categories; tokens can be dropped onto it.
    private func header(_ category: Category) -> some View {
        let key = "c:\(category.id.uuidString)"
        let tokenDropsHere = draggingToken != nil && targeted == key
        return HStack(spacing: 6) {
            Image(systemName: "chevron.right")
                .font(.caption.bold())
                .rotationEffect(.degrees(collapsed.contains(category.id) ? 0 : 90))
            Text(category.name).font(.subheadline.bold())
            Spacer()
            Text("\(category.tokens.count)").font(.caption)
        }
        .foregroundStyle(.secondary)
        .padding(.vertical, 5)
        .padding(.horizontal, 6)
        // A token dropped on the header goes to the end of this category.
        .background(tokenDropsHere ? Color.accentColor.opacity(0.25) : .clear, in: RoundedRectangle(cornerRadius: 6))
        .opacity(dragging == key ? 0.4 : 1)
        .contentShape(Rectangle())
        .onTapGesture { collapsed.formSymmetricDifference([category.id]) }
        .draggable(key) { dragPreview(category.name, payload: key) }
        .dropDestination(for: String.self, action: { items, _ in drop(items, on: category) }, isTargeted: track(key))
    }

    private func row(_ token: Token, in category: Category) -> some View {
        let key = "t:\(token.id.uuidString)"
        let showLine = draggingToken != nil && draggingToken != token.id && targeted == key
        return VStack(alignment: .leading, spacing: 1) {
            if !token.issuer.isEmpty { Text(token.issuer).fontWeight(.medium).lineLimit(1) }
            if !token.account.isEmpty {
                Text(token.account)
                    .font(token.issuer.isEmpty ? .body : .caption)
                    .foregroundStyle(token.issuer.isEmpty ? .primary : .secondary)
                    .lineLimit(1).truncationMode(.middle)
            }
        }
        .padding(.vertical, 4)
        .padding(.leading, 24)
        .padding(.trailing, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(selection == token.id && manager.form == nil ? Color.accentColor.opacity(0.3) : .clear,
                    in: RoundedRectangle(cornerRadius: 6))
        .opacity(dragging == key ? 0.4 : 1)
        .overlay(alignment: tokenLandsAfter(token, in: category) ? .bottom : .top) {
            if showLine { dropLine.padding(.leading, 20) }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            manager.form = nil
            selection = token.id
        }
        .draggable(key) {
            dragPreview([token.issuer, token.account].filter { !$0.isEmpty }.joined(separator: " · "), payload: key)
        }
        .dropDestination(for: String.self, action: { items, _ in drop(items, on: category, onto: token) }, isTargeted: track(key))
    }

    /// Drag payloads are "t:<token uuid>" or "c:<category uuid>".
    private func drop(_ items: [String], on category: Category, onto token: Token? = nil) -> Bool {
        dragging = nil
        targeted = nil
        guard let item = items.first, let id = UUID(uuidString: String(item.dropFirst(2))) else { return false }
        if item.hasPrefix("t:") {
            store.moveToken(id, toCategory: category.id, onto: token?.id)
            collapsed.remove(category.id)
        } else if item.hasPrefix("c:") {
            store.moveCategory(id, onto: category.id)
        } else {
            return false
        }
        return true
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
struct ProgressBar: View {
    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.1)) { context in
            let elapsed = context.date.timeIntervalSince1970.truncatingRemainder(dividingBy: TOTP.period)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(.quaternary)
                    Capsule()
                        .fill(TOTP.period - elapsed <= 5 ? Color.red : Color.accentColor)
                        .frame(width: geo.size.width * elapsed / TOTP.period)
                }
            }
            .frame(height: 5)
        }
    }
}

/// One token in the popover: issuer, account, current code. A click copies the code.
struct TokenTile: View {
    let token: Token
    let categoryName: String
    let issuerLine: Bool
    @State private var copied = false
    @State private var hovering = false

    var body: some View {
        Button(action: copy) {
            VStack(alignment: .leading, spacing: 2) {
                if issuerLine {
                    Text(shownIssuer.isEmpty ? " " : shownIssuer).font(.callout.weight(.semibold)).lineLimit(1)
                }
                Text(token.account.isEmpty ? " " : token.account)
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    Text(copied ? "Kopiert" : display(TOTP.code(secret: token.secret, at: context.date)))
                        .font(.system(size: 22, weight: .light, design: .monospaced))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(8)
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
        guard let code else { return "ungültig" }
        return code.prefix(3) + " " + code.suffix(3)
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
            Text(original.isNew ? "Neues Token" : "Token bearbeiten").font(.headline)
            Form {
                LabeledContent("Kategorie") {
                    HStack {
                        TextField("", text: $state.category, prompt: Text("leer = \(Store.unsorted)")).labelsHidden()
                        Menu {
                            ForEach(store.categories) { category in
                                Button(category.name) { state.category = category.name }
                            }
                        } label: {
                            Image(systemName: "chevron.down")
                        }
                        .menuStyle(.borderlessButton)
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
                            .help(showSecret ? "Secret verbergen" : "Secret anzeigen")
                    }
                }
                TextField("URL", text: $state.token.url, prompt: Text("für Browser-Ausfüllen, z. B. paypal.com"))
            }
            if let problem { Text(problem).font(.caption).foregroundStyle(.red) }
            // Live preview as soon as the secret is valid; a click copies the code, saved or not.
            if TOTP.code(secret: cleanSecret) != nil {
                TokenTile(token: Token(issuer: state.token.issuer, account: state.token.account, secret: cleanSecret),
                          categoryName: "", issuerLine: true)
                    .frame(width: 220)
            }
            HStack {
                if let onDelete {
                    // Two clicks to delete: a lost secret cannot be recovered.
                    Button(confirmDelete ? "Wirklich löschen?" : "Löschen", role: .destructive) {
                        if confirmDelete { onDelete() } else { confirmDelete = true }
                    }
                }
                Spacer()
                if let onCancel { Button("Abbrechen", action: onCancel).keyboardShortcut(.cancelAction) }
                Button("Speichern", action: save).keyboardShortcut(.defaultAction).disabled(!changed)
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
        guard !token.issuer.isEmpty || !token.account.isEmpty else { problem = "Issuer oder Account angeben."; return }
        guard TOTP.code(secret: token.secret) != nil else { problem = "Secret ist kein gültiges Base32."; return }
        problem = nil
        store.upsert(token, category: state.category)
        onSaved(token)
    }
}

/// "Einstellungen" tab of the management window.
struct SettingsTab: View {
    @EnvironmentObject private var store: Store
    @AppStorage("columns") private var columns = 3
    @State private var importResult: String?
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var problem: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Stepper("Spalten: \(columns)", value: $columns, in: 1...10).fixedSize()
            Toggle("Beim Anmelden automatisch starten", isOn: Binding(
                get: { launchAtLogin },
                set: { enable in
                    do {
                        if enable { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                        launchAtLogin = enable
                        problem = nil
                    } catch {
                        problem = error.localizedDescription
                    }
                }))
            if let problem { Text(problem).font(.caption).foregroundStyle(.red) }
            Divider()
            Text("Import").font(.subheadline.bold())
            Button("OTP-Manager-Export (JSON) wählen …") {
                let panel = NSOpenPanel()
                panel.allowedContentTypes = [.json]
                guard panel.runModal() == .OK, let url = panel.url else { return }
                do { importResult = store.importOTPManager(try Data(contentsOf: url)) }
                catch { importResult = error.localizedDescription }
            }
            if let importResult {
                Text(importResult).font(.caption).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
