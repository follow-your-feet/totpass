import SwiftUI
import UniformTypeIdentifiers
import VisionKit
import AVFoundation

#if targetEnvironment(simulator)
// ponytail: App Store screenshots only. `-demo` shows made-up tokens in memory; never compiled for a device.
private let english = Language.shared.code == "en"
private let demoStore: Store? = CommandLine.arguments.contains("-demo") ? Store.forTesting([
    Category(name: english ? "Work" : "Arbeit", tokens: [
        Token(issuer: "GitHub", account: "anna@example.com", secret: "543ENDUT2XIVPJ6MOCDPGURMJRS7JGFG"),
        Token(issuer: "Amazon AWS", account: "anna.admin", secret: "CJI4UVGHBEVYAQIJCPYHHYZDFLWX6GDO"),
        Token(issuer: "Slack", account: "anna@example.com", secret: "PGJ6VI7RYJQHZJO35NX55265D5CEO4OM"),
    ]),
    Category(name: english ? "Personal" : "Privat", tokens: [
        Token(issuer: "PayPal", account: "anna@example.org", secret: "PPAJQV7B4KY3E7PXLTET3WFNZFUVNUZV"),
        Token(issuer: "Google", account: "anna@example.org", secret: "4M4HXNSLC2KQQ5XDTTTKRQTLPYMWN5JQ"),
        Token(issuer: "Discord", account: "anna", secret: "IHUUGWBUQW66J4G5S3VGJISWFCBRT2TD"),
    ]),
]) : nil
#else
private let demoStore: Store? = nil
#endif

@main
struct TOTPassApp: App {
    @StateObject private var store = demoStore ?? Store()
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("lockApp") private var lockApp = false
    @State private var unlocked = false

    var body: some Scene {
        WindowGroup {
            TokenList().environmentObject(store).followsLanguage()
                .overlay {
                    if lockApp && !unlocked {
                        // Opaque, so the app switcher shows no codes either.
                        ZStack {
                            Color(.systemBackground).ignoresSafeArea()
                            Button("Entsperren", systemImage: "lock", action: unlock).buttonStyle(.borderedProminent)
                        }
                    }
                }
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            switch phase {
            case .active:
                store.reload() // pick up what the Mac synced in the meantime
                if lockApp && !unlocked { unlock() }
            case .background: unlocked = false
            default: break
            }
        }
    }

    private func unlock() {
        Auth.require(tr("Codes anzeigen")) { if $0 { unlocked = true } }
    }
}

/// Sheet behind the gear: lock and backup.
struct SettingsSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LockToggle("TOTPass sperren", key: "lockApp")
                    LockToggle("Export sperren", key: "lockExport")
                } header: { Text("Sicherheit") } footer: {
                    Text("Verlangt Face ID, Touch ID oder den Gerätecode: beim Öffnen der App und vor dem Exportieren.")
                }
                Section("Import / Export") { BackupButtons() }
                Section { LanguagePicker() }
                Section {
                    LabeledContent("Version") { Text(verbatim: About.version) }
                    Link("Quellcode auf GitHub", destination: About.source)
                    Link("Datenschutzerklärung", destination: About.privacy)
                } header: { Text("Über TOTPass") } footer: { Text(verbatim: About.copyright) }
            }
            .navigationTitle("Einstellungen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { ConfirmButton("Fertig") { dismiss() } } }
        }
        .followsLanguage(rebuild: true) // the language is switched in here; alerts use tr()
    }
}

struct FormState: Identifiable {
    var token: Token
    var category: String
    var isNew: Bool
    var id: UUID { token.id }
}

/// Progress bar on top, below it the tokens grouped by category. A tap copies the code.
struct TokenList: View {
    @EnvironmentObject private var store: Store
    @State private var form: FormState?
    @State private var deleting: Token?
    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            List {
                if let error = store.error {
                    Section { Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(.red) }
                }
                ForEach(store.categories.filter { !$0.tokens.isEmpty }) { category in
                    Section(category.name) {
                        ForEach(category.tokens) { token in
                            TokenRow(token: token, categoryName: category.name)
                                .swipeActions(allowsFullSwipe: false) {
                                    Button("Löschen") { deleting = token }.tint(.red)
                                    Button("Bearbeiten") { form = FormState(token: token, category: category.name, isNew: false) }
                                }
                        }
                    }
                }
            }
            .overlay {
                if store.categories.allSatisfy(\.tokens.isEmpty), store.error == nil {
                    // Adding a token before the synced list has arrived would create a second keychain item,
                    // and iCloud would then keep only one of the two lists.
                    ContentUnavailableView("Keine Tokens", systemImage: "key",
                        description: Text("Nutzt du TOTPass schon auf dem Mac? Dann warte, bis iCloud die Tokens hierher synchronisiert hat, bevor du neue anlegst."))
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                ProgressBar().padding(.horizontal).padding(.vertical, 8).background(.bar)
            }
            .refreshable { store.reload() }
            .navigationTitle("TOTPass")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showSettings = true } label: { Label("Einstellungen", systemImage: "gearshape") }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { form = FormState(token: Token(), category: "", isNew: true) } label: {
                        Label("Neues Token", systemImage: "plus")
                    }
                }
            }
            .sheet(item: $form) { TokenForm(original: $0) }
            .sheet(isPresented: $showSettings) { SettingsSheet().environmentObject(store) }
            // A lost secret cannot be recovered, so deleting asks first.
            .confirmationDialog("Token löschen?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                                titleVisibility: .visible, presenting: deleting) { token in
                Button("\(token.label) löschen", role: .destructive) {
                    store.delete(token.id)
                    store.pruneEmptyCategories()
                }
            } message: { _ in Text("Das Secret lässt sich nicht wiederherstellen. Das Token verschwindet auch auf dem Mac.") }
        }
    }
}

/// Fills left to right over each 30 s window, red for the last 5 s.
struct ProgressBar: View {
    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.1)) { context in
            let elapsed = context.date.timeIntervalSince1970.truncatingRemainder(dividingBy: TOTP.period)
            ProgressView(value: elapsed, total: TOTP.period)
                .tint(TOTP.period - elapsed <= 5 ? Color.red : Color.accentColor)
        }
    }
}

/// One token: issuer, account, current code. A tap copies the code.
struct TokenRow: View {
    let token: Token
    let categoryName: String
    @State private var copied = false

    var body: some View {
        Button(action: copy) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    // The issuer is left out when the category already says it; the account then takes the title line.
                    let showIssuer = !token.issuer.isEmpty && token.issuer.caseInsensitiveCompare(categoryName) != .orderedSame
                    Text(showIssuer || token.account.isEmpty ? token.issuer : token.account)
                        .font(.callout.weight(.semibold)).lineLimit(1).truncationMode(.middle)
                    if showIssuer, !token.account.isEmpty {
                        Text(token.account).font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                    }
                }
                Spacer()
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    Text(copied ? tr("Kopiert") : display(TOTP.code(secret: token.secret, at: context.date)))
                        .font(.system(size: 24, weight: .light, design: .monospaced))
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Kopiert den Code")
    }

    private func display(_ code: String?) -> String {
        guard let code else { return tr("ungültig") }
        return code.prefix(3) + " " + code.suffix(3)
    }

    private func copy() {
        guard let code = TOTP.code(secret: token.secret) else { return }
        // Stays on this device and leaves the clipboard after a minute.
        UIPasteboard.general.setItems([[UTType.utf8PlainText.identifier: code]],
                                      options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(60)])
        copied = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { copied = false }
    }
}

/// Sheet for a new or an existing token. The secret stays masked unless the eye is tapped.
struct TokenForm: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    let original: FormState
    @State private var state: FormState
    @State private var notes: String
    @State private var showSecret: Bool
    @State private var problem: String?
    @State private var scanning = false

    init(original: FormState) {
        self.original = original
        _state = State(initialValue: original)
        _notes = State(initialValue: original.token.notes ?? "")
        _showSecret = State(initialValue: original.isNew) // a new secret is pasted in, so show it
    }

    var body: some View {
        NavigationStack {
            Form {
                if original.isNew, DataScannerViewController.isSupported {
                    Section {
                        Button("QR-Code scannen", systemImage: "qrcode.viewfinder") { scanning = true }
                    }
                }
                Section("Kategorie") {
                    HStack {
                        TextField("leer = \(Store.unsorted)", text: $state.category)
                        Menu {
                            ForEach(store.categories) { category in
                                Button(category.name) { state.category = category.name }
                            }
                        } label: {
                            Image(systemName: "chevron.down").accessibilityLabel("Vorhandene Kategorie wählen")
                        }
                        .disabled(store.categories.isEmpty)
                    }
                }
                Section("Token") {
                    TextField("Issuer (optional, z. B. Amazon AWS)", text: $state.token.issuer)
                    TextField("Account (Benutzername oder E-Mail)", text: $state.token.account)
                        .keyboardType(.emailAddress)
                    HStack {
                        Group {
                            if showSecret {
                                TextField("Secret (Base32)", text: $state.token.secret)
                            } else {
                                SecureField("Secret (Base32)", text: $state.token.secret)
                            }
                        }
                        .font(.body.monospaced())
                        Button { showSecret.toggle() } label: {
                            Image(systemName: showSecret ? "eye.slash" : "eye")
                                .accessibilityLabel(showSecret ? tr("Secret verbergen") : tr("Secret anzeigen"))
                        }
                        .buttonStyle(.borderless)
                    }
                    TextField("URL (für Browser-Ausfüllen am Mac)", text: $state.token.url)
                        .keyboardType(.URL)
                }
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                Section("Notizen") {
                    TextField("Notizen", text: $notes, axis: .vertical).lineLimit(3...8)
                }
                if let problem { Section { Text(problem).foregroundStyle(.red) } }
                // Live preview as soon as the secret is valid.
                if TOTP.code(secret: cleanSecret) != nil {
                    Section("Vorschau") {
                        TokenRow(token: Token(issuer: state.token.issuer, account: state.token.account, secret: cleanSecret),
                                 categoryName: "")
                    }
                }
            }
            .navigationTitle(original.isNew ? tr("Neues Token") : tr("Bearbeiten"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { CancelButton() }
                ToolbarItem(placement: .confirmationAction) { ConfirmButton("Speichern", action: save) }
            }
            .sheet(isPresented: $scanning) { ScannerSheet(found: fill) }
        }
    }

    /// Takes issuer, account and secret from a scanned otpauth:// code (or a one-token Google transfer code).
    private func fill(_ payload: String) {
        guard let found = Formats.otpauth(payload) ?? Formats.migration(payload) else { return }
        scanning = false
        guard let token = found.tokens.first else {
            problem = tr("Dieser Code wird nicht unterstützt (nur SHA-1, 6 Ziffern, 30 Sekunden).")
            return
        }
        state.token.issuer = token.issuer
        state.token.account = token.account
        state.token.secret = token.secret
        problem = nil
    }

    private var cleanSecret: String { state.token.secret.filter { !$0.isWhitespace && $0 != "-" }.uppercased() }

    private func save() {
        var token = state.token
        token.issuer = token.issuer.trimmingCharacters(in: .whitespaces)
        token.account = token.account.trimmingCharacters(in: .whitespaces)
        token.url = token.url.trimmingCharacters(in: .whitespaces)
        token.secret = cleanSecret
        let trimmedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        token.notes = trimmedNotes.isEmpty ? nil : trimmedNotes
        guard !token.issuer.isEmpty || !token.account.isEmpty else { problem = tr("Issuer oder Account angeben."); return }
        guard TOTP.code(secret: token.secret) != nil else { problem = tr("Secret ist kein gültiges Base32."); return }
        store.upsert(token, category: state.category)
        store.pruneEmptyCategories() // the category the token was moved out of may now be empty
        if let error = store.error { problem = error; return }
        dismiss()
    }
}

// MARK: Top bar buttons: icons, not words (see DESIGN.md)

/// Closes the sheet without saving. The title stays as the accessibility label.
struct CancelButton: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Button("Abbrechen", systemImage: "xmark") { dismiss() }
    }
}

/// Checkmark that confirms the sheet; tinted Liquid Glass from iOS 26 on.
struct ConfirmButton: View {
    let title: LocalizedStringKey
    let action: () -> Void

    init(_ title: LocalizedStringKey, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        if #available(iOS 26, *) {
            Button(title, systemImage: "checkmark", action: action).buttonStyle(.glassProminent)
        } else {
            Button(title, systemImage: "checkmark", action: action)
        }
    }
}

// MARK: QR scanner

/// Full-screen camera that reports the first QR code it recognises.
struct ScannerSheet: View {
    let found: (String) -> Void

    var body: some View {
        NavigationStack {
            // iOS asks for the camera only once; after a "no" only the Settings app can change it.
            Group {
                if [.denied, .restricted].contains(AVCaptureDevice.authorizationStatus(for: .video)) {
                    ContentUnavailableView {
                        Label("Kein Kamerazugriff", systemImage: "camera.badge.ellipsis")
                    } description: {
                        Text("Erlaube TOTPass in den Einstellungen den Zugriff auf die Kamera, um QR-Codes zu scannen.")
                    } actions: {
                        Button("Einstellungen öffnen") {
                            UIApplication.shared.open(URL(string: UIApplication.openSettingsURLString)!)
                        }
                        .buttonStyle(.borderedProminent)
                    }
                } else {
                    QRScanner(found: found).ignoresSafeArea()
                }
            }
                .navigationTitle("QR-Code scannen")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { CancelButton() } }
        }
    }
}

struct QRScanner: UIViewControllerRepresentable {
    let found: (String) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.qr])],
                                                qualityLevel: .balanced, isHighlightingEnabled: true)
        scanner.delegate = context.coordinator
        return scanner
    }

    // Asks for camera access on first use; scanning starts once the view is on screen.
    func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {
        context.coordinator.found = found
        if !scanner.isScanning { try? scanner.startScanning() }
    }

    func makeCoordinator() -> Coordinator { Coordinator(found: found) }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        var found: (String) -> Void
        init(found: @escaping (String) -> Void) { self.found = found }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem],
                         allItems: [RecognizedItem]) {
            for case .barcode(let code) in addedItems {
                if let payload = code.payloadStringValue { found(payload) }
            }
        }
    }
}
