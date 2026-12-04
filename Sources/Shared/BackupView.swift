import SwiftUI
import UniformTypeIdentifiers

/// What "Exportieren" can write. Only the TOTPass format keeps categories and notes and can be encrypted.
enum ExportFormat: String, CaseIterable, Identifiable {
    case totpass = "TOTPass-Backup (JSON, mit Passwort)"
    case otpManager = "OTP Manager (JSON)"
    case qrCodes = "QR-Codes (ein Bild pro Token)"
    case googleAuthenticator = "Google Authenticator (QR-Code)"

    var id: String { rawValue }

    /// The file (JSON) or folder (PNG images) to hand to the save dialog.
    func wrapper(_ categories: [Category], password: String) throws -> FileWrapper {
        let tokens = categories.flatMap(\.tokens)
        func folder(_ codes: [(name: String, content: String)]) -> FileWrapper {
            var files: [String: FileWrapper] = [:]
            for (index, code) in codes.enumerated() {
                guard let png = Formats.qrPNG(code.content) else { continue }
                let safe = code.name.map { "/:\\".contains($0) ? "_" : $0 }
                files[String(format: "%02d ", index + 1) + String(safe) + ".png"] = FileWrapper(regularFileWithContents: png)
            }
            return FileWrapper(directoryWithFileWrappers: files)
        }
        switch self {
        case .totpass: return FileWrapper(regularFileWithContents: try Backup.export(categories, password: password))
        case .otpManager: return FileWrapper(regularFileWithContents: try Formats.otpManager(for: tokens))
        case .qrCodes: return folder(tokens.map { ($0.label, Formats.otpauth(for: $0)) })
        case .googleAuthenticator: return folder(Formats.migration(for: tokens).map { ("Google Authenticator", $0) })
        }
    }

    var contentType: UTType { self == .totpass || self == .otpManager ? .json : .folder }

    var filename: String {
        switch self {
        case .totpass: "TOTPass-Backup"
        case .otpManager: "TOTPass-OTP-Manager"
        case .qrCodes: "TOTPass-QR-Codes"
        case .googleAuthenticator: "TOTPass-Google-Authenticator"
        }
    }
}

struct ExportDocument: FileDocument, @unchecked Sendable {
    static let readableContentTypes = [UTType.json, .folder]
    var wrapper: FileWrapper

    init(_ wrapper: FileWrapper) { self.wrapper = wrapper }
    init(configuration: ReadConfiguration) throws { wrapper = configuration.file }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { wrapper }
}

/// "Exportieren" and "Importieren …" with the password prompts. The import recognises the format itself.
struct BackupButtons: View {
    @EnvironmentObject private var store: Store
    @State private var format = ExportFormat.totpass
    @State private var askExport = false
    @State private var askImportPassword = false
    @State private var password = ""
    @State private var repeated = ""
    @State private var document: ExportDocument?
    @State private var exporting = false
    @State private var importing = false
    @State private var encrypted: Data? // chosen backup that still needs its password
    @State private var result: String?

    var body: some View {
        #if os(iOS)
        rows // inside a list section: every part its own row
        #else
        VStack(alignment: .leading, spacing: 6) { rows }
        #endif
    }

    @ViewBuilder private var rows: some View {
            #if os(iOS)
            buttons
            #else
            HStack { buttons }
            #endif
            Text("Import: TOTPass-Backup, OTP-Manager-JSON, Bilder mit QR-Code (otpauth oder Google Authenticator).")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            if let result { Text(result).font(.caption).fixedSize(horizontal: false, vertical: true) }
    }

    @ViewBuilder private var buttons: some View {
                Menu("Exportieren") {
                    ForEach(ExportFormat.allCases) { choice in
                        Button(tr(choice.rawValue) + " …") {
                            Auth.gate("lockExport", tr("Tokens exportieren")) { format = choice; askExport = true }
                        }
                    }
                }
                .fixedSize()
                .disabled(store.categories.allSatisfy(\.tokens.isEmpty))
                // The file dialogs sit on separate views: SwiftUI shows only one of two on the same view.
                .alert(format == .totpass ? tr("Passwort für die Exportdatei") : tr("Unverschlüsselt exportieren?"), isPresented: $askExport) {
                    if format == .totpass {
                        SecureField("Passwort", text: $password)
                        SecureField("Passwort wiederholen", text: $repeated)
                    }
                    Button("Exportieren", action: export)
                    Button("Abbrechen", role: .cancel) { password = ""; repeated = "" }
                } message: {
                    Text(format == .totpass
                         ? tr("Ohne Passwort enthält die Datei alle Secrets im Klartext. Ein vergessenes Passwort lässt sich nicht zurücksetzen.")
                         : tr("Dieses Format kennt keine Verschlüsselung: Wer die Dateien bekommt, kann alle Codes erzeugen. Kategorien und Notizen gehen nicht mit."))
                }
                .fileExporter(isPresented: $exporting, document: document, contentType: format.contentType,
                              defaultFilename: format.filename) { outcome in
                    document = nil
                    switch outcome {
                    case .success: result = tr("Exportiert.")
                    case .failure(let error): result = error.localizedDescription
                    }
                }
                Button("Importieren …") { importing = true }
                .alert("Passwort der Exportdatei", isPresented: $askImportPassword) {
                    SecureField("Passwort", text: $password)
                    Button("Importieren") {
                        if let encrypted { report { store.importTokens(try Backup.read(encrypted, password: password)) } }
                        password = ""
                        encrypted = nil
                    }
                    Button("Abbrechen", role: .cancel) { password = ""; encrypted = nil }
                }
                .fileImporter(isPresented: $importing, allowedContentTypes: [.json, .image], allowsMultipleSelection: true) { outcome in
                    report {
                        var found = Formats.Found()
                        var backups: [String] = []
                        for url in try outcome.get() {
                            let scoped = url.startAccessingSecurityScopedResource()
                            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                            let data = try Data(contentsOf: url)
                            if Backup.isEncrypted(data) {
                                encrypted = data // ponytail: one encrypted backup per import; pick the others again
                            } else if let categories = try? Backup.read(data) {
                                backups.append(store.importTokens(categories))
                            } else {
                                found = found + (try Formats.read(data))
                            }
                        }
                        if !found.tokens.isEmpty || !found.unsupported.isEmpty {
                            backups.append(store.importTokens(store.categorized(found.tokens), unsupported: found.unsupported))
                        }
                        if encrypted != nil { askImportPassword = true }
                        return backups.joined(separator: " ")
                    }
                }
    }

    private func report(_ work: () throws -> String) {
        do { result = try work() } catch { result = error.localizedDescription }
    }

    private func export() {
        defer { password = ""; repeated = "" }
        guard password == repeated else { result = tr("Die Passwörter stimmen nicht überein; nichts exportiert."); return }
        report {
            document = ExportDocument(try format.wrapper(store.categories, password: password))
            // The alert has to be gone before the file dialog can come up.
            DispatchQueue.main.async { exporting = true }
            return ""
        }
        if result == "" { result = nil }
    }
}
