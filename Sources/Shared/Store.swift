import Foundation
import Security

struct Token: Codable, Identifiable, Equatable {
    var id = UUID()
    var issuer = ""
    var account = ""
    var secret = ""
    var url = ""
    /// Optional so that tokens saved before this field existed still decode.
    var notes: String?

    /// True if `pageURL` is on the token's host or a subdomain of it.
    func matches(pageURL: String) -> Bool {
        func host(_ s: String) -> String? {
            let t = s.trimmingCharacters(in: .whitespaces).lowercased()
            guard !t.isEmpty, let h = URL(string: t.contains("://") ? t : "https://" + t)?.host else { return nil }
            return h.hasPrefix("www.") ? String(h.dropFirst(4)) : h
        }
        guard let mine = host(url), let page = host(pageURL) else { return false }
        return page == mine || page.hasSuffix("." + mine)
    }
}

struct Category: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var tokens: [Token] = []
}

/// All tokens live as one JSON blob in a single keychain item.
/// Synced builds (macOS via Xcode, iOS) keep it in the iCloud-synced data protection keychain. No access
/// group is named in the queries, so the item lands in the first group of `keychain-access-groups`;
/// both targets sign with the same `TOTPass.entitlements`, which lists exactly one group.
enum Keychain {
    static let defaultService = "com.totpass.app"

    struct Failure: LocalizedError {
        let status: OSStatus
        var errorDescription: String? {
            "Keychain: " + (SecCopyErrorMessageString(status, nil) as String? ?? "Fehler \(status)")
        }
    }

    /// True when the build carries the keychain entitlement (Xcode build with provisioning profile).
    /// Then tokens go to the iCloud-synced keychain; otherwise to the local login keychain.
    /// iOS has no login keychain and every app has an access group, so it always syncs.
    #if os(macOS)
    static let synced: Bool = {
        guard let task = SecTaskCreateFromSelf(nil) else { return false }
        return SecTaskCopyValueForEntitlement(task, "keychain-access-groups" as CFString, nil) != nil
    }()
    #else
    static let synced = true
    #endif

    private static func query(_ service: String, _ synced: Bool) -> [String: Any] {
        var q: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                kSecAttrService as String: service,
                                kSecAttrAccount as String: "tokens"]
        if synced {
            q[kSecUseDataProtectionKeychain as String] = true
            q[kSecAttrSynchronizable as String] = true
        }
        return q
    }

    static func load(service: String = defaultService, synced: Bool = synced) throws -> [Category] {
        var q = query(service, synced)
        q[kSecReturnData as String] = true
        var out: CFTypeRef?
        let status = SecItemCopyMatching(q as CFDictionary, &out)
        if status == errSecItemNotFound { return [] }
        guard status == errSecSuccess, let data = out as? Data else { throw Failure(status: status) }
        return try JSONDecoder().decode([Category].self, from: data)
    }

    static func save(_ categories: [Category], service: String = defaultService, synced: Bool = synced) throws {
        let data = try JSONEncoder().encode(categories)
        var status = SecItemUpdate(query(service, synced) as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if status == errSecItemNotFound {
            var q = query(service, synced)
            if synced { q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock }
            q[kSecValueData as String] = data
            q[kSecAttrLabel as String] = "TOTPass Tokens"
            status = SecItemAdd(q as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw Failure(status: status) }
    }

    static func delete(service: String = defaultService, synced: Bool = synced) {
        SecItemDelete(query(service, synced) as CFDictionary)
    }

    #if os(macOS)
    struct LocalNotEmpty: LocalizedError {
        var errorDescription: String? { "The local keychain already holds different tokens; nothing was changed." }
    }

    /// Moves the tokens from the synced keychain back to the local login keychain and returns how many.
    /// The synced copy is deleted only after the local one is proven readable.
    static func moveSyncedToLocal(service: String = defaultService) throws -> Int {
        let tokens = try load(service: service, synced: true)
        guard !tokens.isEmpty else { return 0 }
        let local = try load(service: service, synced: false)
        guard local.isEmpty || local == tokens else { throw LocalNotEmpty() }
        try save(tokens, service: service, synced: false)
        guard try load(service: service, synced: false) == tokens else { throw LocalNotEmpty() }
        delete(service: service, synced: true)
        return tokens.flatMap(\.tokens).count
    }
    #endif
}

final class Store: ObservableObject {
    static let unsorted = "Sonstiges"

    @Published var categories: [Category] = [] { didSet { save() } }
    @Published var error: String?
    /// If loading failed we must never write, or we would overwrite the real tokens with nothing.
    private var canSave = true

    init() {
        do {
            categories = try Keychain.load()
            // First run of a synced build: move tokens over from the local keychain.
            if Keychain.synced, categories.isEmpty, let local = try? Keychain.load(synced: false), !local.isEmpty {
                try Keychain.save(local)
                categories = local
                Keychain.delete(synced: false)
            }
            // The default category used to be called "Unsortiert".
            if let i = categories.firstIndex(where: { $0.name == "Unsortiert" }),
               !categories.contains(where: { $0.name == Store.unsorted }) {
                var renamed = categories
                renamed[i].name = Store.unsorted
                try Keychain.save(renamed)
                categories = renamed
            }
            // One-time: data from the "one group per issuer" version -> single-token groups collapse into "Sonstiges".
            // macOS only: that version never existed on iOS, and a fresh iPhone must not regroup synced tokens.
            #if os(macOS)
            if !UserDefaults.standard.bool(forKey: "singlesMerged") {
                UserDefaults.standard.set(true, forKey: "singlesMerged")
                let merged = Store.mergingSingles(categories)
                if merged != categories { try Keychain.save(merged); categories = merged }
            }
            #endif
        } catch {
            canSave = false
            self.error = error.localizedDescription + " — Tokens nicht geladen, Speichern gesperrt."
        }
    }

    /// In-memory store for the self-test; never touches the keychain.
    static func forTesting(_ categories: [Category]) -> Store {
        let store = Store(categories)
        return store
    }

    private init(_ categories: [Category]) {
        canSave = false
        self.categories = categories
    }

    private func save() {
        guard canSave else { return }
        do { try Keychain.save(categories); error = nil } catch { self.error = error.localizedDescription }
    }

    /// Picks up what another device synced into the keychain. Call when the UI comes to the front.
    // ponytail: the whole list is one item, so the last writer wins. Reloading before showing keeps
    // the window small; per-token items if two devices ever get edited at the same time.
    func reload() {
        guard canSave, let fresh = try? Keychain.load(), fresh != categories else { return }
        canSave = false
        categories = fresh
        canSave = true
    }

    func categoryName(of tokenID: UUID) -> String {
        categories.first { $0.tokens.contains { $0.id == tokenID } }?.name ?? ""
    }

    /// Adds or updates a token. Empty category -> "Sonstiges"; unknown category gets created.
    func upsert(_ token: Token, category: String) {
        categories = Store.inserting(token, category: category, into: categories)
    }

    private static func inserting(_ token: Token, category rawName: String, into categories: [Category]) -> [Category] {
        let trimmed = rawName.trimmingCharacters(in: .whitespaces)
        let name = trimmed.isEmpty ? unsorted : trimmed
        var cats = categories
        let target = cats.firstIndex { $0.name.caseInsensitiveCompare(name) == .orderedSame }
        if let ci = target, let ti = cats[ci].tokens.firstIndex(where: { $0.id == token.id }) {
            cats[ci].tokens[ti] = token
        } else {
            for i in cats.indices { cats[i].tokens.removeAll { $0.id == token.id } }
            if let ci = target { cats[ci].tokens.append(token) } else { cats.append(Category(name: name, tokens: [token])) }
        }
        return cats
    }

    func delete(_ tokenID: UUID) {
        var cats = categories
        for i in cats.indices { cats[i].tokens.removeAll { $0.id == tokenID } }
        categories = cats
    }

    /// Moves a token to `index` of a category. The index counts the list as it is before the move
    /// (drag-and-drop convention), so moving down within one category is corrected by one.
    func moveToken(_ id: UUID, toCategory categoryID: UUID, at index: Int) {
        var cats = categories
        guard let to = cats.firstIndex(where: { $0.id == categoryID }),
              let from = cats.firstIndex(where: { $0.tokens.contains { $0.id == id } }),
              let fromIndex = cats[from].tokens.firstIndex(where: { $0.id == id }) else { return }
        let token = cats[from].tokens.remove(at: fromIndex)
        let target = from == to && fromIndex < index ? index - 1 : index
        cats[to].tokens.insert(token, at: min(max(target, 0), cats[to].tokens.count))
        categories = cats
    }

    /// Same convention as `moveToken`: `index` refers to the order before the move.
    func moveCategory(_ id: UUID, to index: Int) {
        guard let from = categories.firstIndex(where: { $0.id == id }) else { return }
        var cats = categories
        let category = cats.remove(at: from)
        cats.insert(category, at: min(max(from < index ? index - 1 : index, 0), cats.count))
        categories = cats
    }

    func pruneEmptyCategories() {
        if categories.contains(where: { $0.tokens.isEmpty }) { categories.removeAll { $0.tokens.isEmpty } }
    }

    /// Moves the tokens of all single-token categories into "Sonstiges".
    static func mergingSingles(_ categories: [Category]) -> [Category] {
        func isSingle(_ c: Category) -> Bool { c.tokens.count == 1 && c.name != unsorted }
        let singles = categories.filter(isSingle).flatMap(\.tokens)
        guard !singles.isEmpty else { return categories }
        var cats = categories.filter { !isSingle($0) }
        if let i = cats.firstIndex(where: { $0.name == unsorted }) { cats[i].tokens += singles } else { cats.append(Category(name: unsorted, tokens: singles)) }
        return cats
    }

    /// Imports an "OTP Manager" JSON export. Issuers with several accounts become a category,
    /// the rest goes to "Sonstiges". Returns a summary for the user.
    func importOTPManager(_ data: Data) -> String {
        struct Entry: Decodable {
            var Issuer: String?, Username: String?, Secret: String?, Algorithm: String?
            var Period: Int?, Digits: Int?
        }
        guard let entries = try? JSONDecoder().decode([Entry].self, from: data) else {
            return "Datei ist kein OTP-Manager-Export (JSON-Liste erwartet)."
        }
        var valid: [Token] = [], unsupported: [String] = []
        for e in entries {
            let token = Token(issuer: (e.Issuer ?? "").trimmingCharacters(in: .whitespaces),
                              account: (e.Username ?? "").trimmingCharacters(in: .whitespaces),
                              secret: (e.Secret ?? "").filter { !$0.isWhitespace }.uppercased())
            // Only what TOTP.code implements; anything else would show wrong codes.
            if TOTP.code(secret: token.secret) != nil, (e.Period ?? 30) == 30, (e.Digits ?? 6) == 6,
               ["HMAC-SHA1", "SHA1"].contains((e.Algorithm ?? "SHA1").uppercased()) {
                valid.append(token)
            } else {
                unsupported.append([token.issuer, token.account].filter { !$0.isEmpty }.joined(separator: " / "))
            }
        }
        let perIssuer = Dictionary(grouping: valid, by: { $0.issuer.lowercased() }).mapValues(\.count)
        var cats = categories
        var added = 0, duplicates = 0
        for token in valid {
            if cats.flatMap(\.tokens).contains(where: { $0.secret == token.secret && $0.account == token.account }) {
                duplicates += 1
                continue
            }
            let hasCategory = cats.contains { $0.name.caseInsensitiveCompare(token.issuer) == .orderedSame }
            let grouped = !token.issuer.isEmpty && (hasCategory || perIssuer[token.issuer.lowercased()]! > 1)
            cats = Store.inserting(token, category: grouped ? token.issuer : "", into: cats)
            added += 1
        }
        if added > 0 { categories = cats }
        if let error { return "Import nicht gespeichert: " + error }
        var parts = ["\(added) importiert"]
        if duplicates > 0 { parts.append("\(duplicates) schon vorhanden") }
        if !unsupported.isEmpty { parts.append("\(unsupported.count) nicht unterstützt: " + unsupported.joined(separator: ", ")) }
        return parts.joined(separator: ", ") + "."
    }
}
