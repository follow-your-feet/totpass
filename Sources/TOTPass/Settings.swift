import Carbon.HIToolbox
import ServiceManagement
import SwiftUI

/// "Allgemein" tab of the management window.
struct GeneralTab: View {
    @AppStorage("showDock") private var showDock = false
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var problem: String?

    var body: some View {
        Form {
            LabeledContent("Start:") {
                VStack(alignment: .leading) {
                    Toggle("TOTPass beim Anmelden starten", isOn: Binding(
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
                    Toggle("Symbol im Dock anzeigen", isOn: Binding(get: { showDock }, set: { show in
                        showDock = show
                        NSApp.setActivationPolicy(show ? .regular : .accessory)
                        // Hiding the Dock icon also sends the app to the background; keep this window in front.
                        NSApp.activate(ignoringOtherApps: true)
                    }))
                    Text("Ein Klick auf das Dock-Symbol öffnet dieses Fenster. Ohne Dock-Symbol läuft TOTPass nur in der Menüleiste.")
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
            LabeledContent("Globales Kürzel:") { ShortcutRecorder() }
            LabeledContent("Sprache:") {
                VStack(alignment: .leading) { LanguagePicker().labelsHidden().fixedSize() }
            }
            Divider().padding(.vertical, 6)
            LabeledContent("Import / Export:") { BackupButtons() }
        }
        .settingsPage()
    }
}

/// "Über" tab: version, website, source code, privacy policy.
struct AboutTab: View {
    var body: some View {
        Form {
            LabeledContent("Version:") { Text(verbatim: About.version).textSelection(.enabled) }
            LabeledContent("Website:") { Link(destination: About.website) { Text(verbatim: "follow-your-feet.com/totpass") } }
            LabeledContent("Quellcode:") { Link(destination: About.source) { Text(verbatim: "github.com/follow-your-feet/totpass") } }
            LabeledContent("Datenschutz:") { Link("Datenschutzerklärung", destination: About.privacy) }
            #if !APP_STORE // Apple doesn't allow donation links outside in-app purchase; `release.sh appstore` sets APP_STORE.
            LabeledContent("Unterstützen:") { Link("Spendier uns einen Kaffee", destination: About.donate) }
            #endif
            Divider().padding(.vertical, 6)
            Text(verbatim: About.copyright).font(.caption).foregroundStyle(.secondary)
        }
        .settingsPage()
    }
}

/// "Ansicht" tab: how the bubble looks.
struct ViewTab: View {
    @AppStorage("columns") private var columns = 3
    @AppStorage("showProgress") private var showProgress = true
    @AppStorage("showKeychain") private var showKeychain = false
    @AppStorage("showGear") private var showGear = true
    @AppStorage("tileRows") private var tileRows = false
    @AppStorage("digitPairs") private var digitPairs = false

    var body: some View {
        Form {
            LabeledContent("Spalten:") {
                HStack {
                    Stepper("Spalten", value: $columns, in: 1...10).labelsHidden()
                    Text("\(columns) Spalten")
                }
            }
            LabeledContent("Karten:") {
                VStack(alignment: .leading) {
                    Picker("Karten", selection: $tileRows) {
                        Text("Code unter dem Namen").tag(false)
                        Text("Code neben dem Namen").tag(true)
                    }
                    .pickerStyle(.segmented).labelsHidden().fixedSize()
                    Text("Die Mindestbreite der Blase ergibt sich aus Kartenform und Spaltenzahl.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            LabeledContent("Zifferngruppen:") {
                Picker("Zifferngruppen", selection: $digitPairs) {
                    Text(verbatim: "123 456").tag(false)
                    Text(verbatim: "12 34 56").tag(true)
                }
                .pickerStyle(.segmented).labelsHidden().fixedSize()
            }
            LabeledContent("Blase:") {
                // Same order as in the bubble's top row, left to right.
                VStack(alignment: .leading) {
                    Toggle("Fortschrittsbalken anzeigen", isOn: $showProgress)
                    Toggle("Schlüsselbund-Umschalter anzeigen (iCloud / Lokal)", isOn: $showKeychain)
                    Toggle("Einstellungen-Symbol anzeigen", isOn: $showGear)
                }
            }
        }
        .settingsPage()
    }
}

/// "iCloud" tab: which keychain the app works in, and moving tokens between the two.
struct ICloudTab: View {
    @EnvironmentObject private var store: Store
    @State private var fromICloud = false
    @State private var iCloudTokens: [Category] = []
    @State private var localTokens: [Category] = []
    @State private var selected: Set<UUID> = []
    @State private var problem: String?

    private var source: [Category] { fromICloud ? iCloudTokens : localTokens }

    var body: some View {
        Form {
            LabeledContent("Schlüsselbund:") {
                VStack(alignment: .leading, spacing: 6) {
                    Picker("", selection: Binding(get: { store.iCloud }, set: { store.useICloud($0); refresh() })) {
                        Text("iCloud").tag(true)
                        Text("Lokal").tag(false)
                    }
                    .pickerStyle(.segmented).labelsHidden().fixedSize()
                    .disabled(!Keychain.available)
                    Text("**iCloud:** Tokens werden über den iCloud-Schlüsselbund mit deinen Geräten abgeglichen.")
                    Text("**Lokal:** Tokens bleiben auf diesem Mac.")
                    Text(Keychain.available
                         ? tr("Umschalten verschiebt nichts: Jeder Schlüsselbund hat seine eigenen Tokens.")
                         : tr("Dieser Build hat keine iCloud-Berechtigung. Dafür muss die App über das Xcode-Projekt gebaut werden (siehe README)."))
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            if Keychain.available {
                Divider().padding(.vertical, 6)
                LabeledContent("Tokens verschieben:") {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("aus")
                            Picker("", selection: $fromICloud) {
                                Text("iCloud (\(iCloudTokens.flatMap(\.tokens).count))").tag(true)
                                Text("Lokal (\(localTokens.flatMap(\.tokens).count))").tag(false)
                            }
                            .pickerStyle(.segmented).labelsHidden().fixedSize()
                            Spacer()
                            Button("Keine") { selected = [] }
                            Button("Alle") { selected = Set(source.flatMap(\.tokens).map(\.id)) }
                        }
                        List {
                            ForEach(source) { category in
                                Section(category.name) {
                                    ForEach(category.tokens) { token in
                                        Toggle(token.label, isOn: Binding(
                                            get: { selected.contains(token.id) },
                                            set: { if $0 { selected.insert(token.id) } else { selected.remove(token.id) } }))
                                    }
                                }
                            }
                        }
                        .frame(minHeight: 160)
                        HStack {
                            if let problem { Text(problem).font(.caption).foregroundStyle(.red) }
                            Spacer()
                            Button(tr(fromICloud ? "Auswahl (%d) in den lokalen Schlüsselbund verschieben" : "Auswahl (%d) in den iCloud-Schlüsselbund verschieben", selected.count), action: move)
                                .disabled(selected.isEmpty)
                        }
                    }
                }
            }
        }
        .settingsPage()
        .onAppear {
            fromICloud = store.iCloud
            refresh()
        }
        .onChange(of: fromICloud) { _ in selected = [] }
    }

    private func refresh() {
        selected = []
        guard Keychain.available else { return }
        do {
            iCloudTokens = try Keychain.load(synced: true)
            localTokens = try Keychain.load(synced: false)
            problem = nil
        } catch {
            problem = error.localizedDescription
        }
    }

    private func move() {
        do { try store.moveTokens(selected, fromICloud: fromICloud) } catch { problem = error.localizedDescription; return }
        refresh()
    }
}

/// "Sicherheit" tab.
struct SecurityTab: View {
    @State private var links = ExtensionLink.all

    var body: some View {
        Form {
            LabeledContent("Sperre:") {
                VStack(alignment: .leading, spacing: 4) {
                    LockToggle("TOTPass sperren", key: "lockApp")
                    Text("Blase und dieses Fenster öffnen sich erst nach Touch ID oder Passwort.")
                        .font(.caption).foregroundStyle(.secondary)
                    LockToggle("Export sperren", key: "lockExport").padding(.top, 8)
                    Text("Exportieren verlangt Touch ID oder Passwort.")
                        .font(.caption).foregroundStyle(.secondary)
                    Text("Die Sperre gilt auch für die Browser-Erweiterung: Vor dem Ausfüllen eines Codes fragt der Mac nach Touch ID oder Passwort.")
                        .font(.caption).foregroundStyle(.secondary).padding(.top, 8)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Divider().padding(.vertical, 6)
            LabeledContent("Browser-Erweiterungen:") {
                VStack(alignment: .leading, spacing: 8) {
                    if links.isEmpty { Text("Bisher hat sich keine Erweiterung gemeldet.").foregroundStyle(.secondary) }
                    ForEach(links) { link in
                        HStack(alignment: .top) {
                            Image(systemName: link.allowed ? "checkmark.circle.fill" : "questionmark.circle.fill")
                                .foregroundStyle(link.allowed ? .green : .orange)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(verbatim: link.browser)
                                Text(verbatim: link.origin).font(.caption2).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                                Text(link.allowed ? tr("zuletzt benutzt: %@", link.lastUsed.formatted(date: .abbreviated, time: .shortened))
                                                  : tr("wartet auf Freigabe"))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if !link.allowed {
                                Button("Erlauben") {
                                    Auth.require(tr("die Browser-Erweiterung freigeben")) { ok in if ok { update(link) { $0.allowed = true } } }
                                }
                            }
                            Button(link.allowed ? tr("Trennen") : tr("Entfernen")) { update(link, nil) }
                        }
                    }
                    Text("Eine Erweiterung bekommt erst Codes, nachdem du sie freigegeben hast: hier oder per Touch ID beim ersten Ausfüllen. Eine getrennte Erweiterung muss neu freigegeben werden.")
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .settingsPage()
        // The list is written by the host processes the browsers start, so look again whenever the app comes forward.
        .onAppear { links = ExtensionLink.all }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in links = ExtensionLink.all }
    }
}

private extension View {
    func settingsPage() -> some View {
        padding(24).frame(maxWidth: 640, maxHeight: .infinity, alignment: .top).frame(maxWidth: .infinity)
    }
}

private extension SecurityTab {
    /// Changes one entry, or removes it when `change` is nil. Reads the list fresh: a browser may have written meanwhile.
    func update(_ link: ExtensionLink, _ change: ((inout ExtensionLink) -> Void)?) {
        var all = ExtensionLink.all
        guard let index = all.firstIndex(where: { $0.id == link.id }) else { return }
        if let change { change(&all[index]) } else { all.remove(at: index) }
        ExtensionLink.all = all
        links = all
    }
}

/// System-wide shortcut that opens the bubble. Carbon hot keys need no accessibility permission.
enum HotKey {
    static var action: () -> Void = {}
    private static var ref: EventHotKeyRef?
    private static var installed = false

    /// Registers the shortcut stored in the settings; false if the system refuses it (already taken).
    @discardableResult static func apply() -> Bool {
        if let ref { UnregisterEventHotKey(ref) }
        ref = nil
        let defaults = UserDefaults.standard
        // Out of the box: ⌥⇧⌘O. Removing the shortcut stores an empty label, which wins over this default.
        defaults.register(defaults: ["hotKeyLabel": "⌥⇧⌘O", "hotKeyCode": kVK_ANSI_O, "hotKeyMods": optionKey | shiftKey | cmdKey])
        guard defaults.string(forKey: "hotKeyLabel")?.isEmpty == false else { return true }
        if !installed {
            installed = true
            var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
            InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in HotKey.action(); return noErr }, 1, &spec, nil, nil)
        }
        let id = EventHotKeyID(signature: 0x544F_5450 /* "TOTP" */, id: 1)
        return RegisterEventHotKey(UInt32(defaults.integer(forKey: "hotKeyCode")), UInt32(defaults.integer(forKey: "hotKeyMods")),
                                   id, GetApplicationEventTarget(), 0, &ref) == noErr
    }
}

/// Click, then press the key combination. Esc cancels, the x removes the shortcut.
struct ShortcutRecorder: View {
    @AppStorage("hotKeyLabel") private var label = ""
    @State private var monitor: Any?
    @State private var problem: String?

    var body: some View {
        HStack {
            Button(monitor != nil ? tr("Kürzel drücken …") : label.isEmpty ? tr("Kürzel aufnehmen") : label) {
                if monitor == nil { start() } else { stop() }
            }
            if !label.isEmpty {
                Button {
                    label = ""
                    HotKey.apply()
                } label: { Image(systemName: "xmark.circle.fill") }
                    .buttonStyle(.borderless)
                    .help("Kürzel entfernen")
            } else if monitor == nil {
                Button {
                    // Without stored values the registered default (⌥⇧⌘O) applies again.
                    for key in ["hotKeyLabel", "hotKeyCode", "hotKeyMods"] { UserDefaults.standard.removeObject(forKey: key) }
                    problem = HotKey.apply() ? nil : tr("Dieses Kürzel ist schon vergeben.")
                } label: { Image(systemName: "arrow.counterclockwise.circle.fill") }
                    .buttonStyle(.borderless)
                    .help("Standardkürzel wiederherstellen")
            }
            if let problem { Text(problem).font(.caption).foregroundStyle(.red) }
        }
        .onDisappear(perform: stop)
    }

    private func start() {
        problem = nil
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == UInt16(kVK_Escape) { stop(); return nil }
            let flags = event.modifierFlags
            guard !flags.intersection([.command, .option, .control]).isEmpty else {
                problem = tr("Mit ⌘, ⌥ oder ⌃ kombinieren.")
                return nil
            }
            let parts: [(NSEvent.ModifierFlags, Int, String)] = [(.control, controlKey, "⌃"), (.option, optionKey, "⌥"),
                                                                 (.shift, shiftKey, "⇧"), (.command, cmdKey, "⌘")]
            let held = parts.filter { flags.contains($0.0) }
            let key = event.keyCode == UInt16(kVK_Space) ? tr("Leertaste") : (event.charactersIgnoringModifiers ?? "").uppercased()
            UserDefaults.standard.set(Int(event.keyCode), forKey: "hotKeyCode")
            UserDefaults.standard.set(held.reduce(0) { $0 | $1.1 }, forKey: "hotKeyMods")
            label = held.map(\.2).joined() + (key.isEmpty ? tr("Taste %d", Int(event.keyCode)) : key)
            problem = HotKey.apply() ? nil : tr("Dieses Kürzel ist schon vergeben.")
            stop()
            return nil
        }
    }

    private func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }
}
