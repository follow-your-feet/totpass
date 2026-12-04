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

    /// "Issuer / account" for messages and file names.
    var label: String { [issuer, account].filter { !$0.isEmpty }.joined(separator: " / ") }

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

/// All tokens live as one JSON blob in a single keychain item, either in the local keychain or in the
/// iCloud-synced data protection keychain. No access group is named in the queries, so the synced item
/// lands in the first group of `keychain-access-groups`; both targets sign with the same
/// `TOTPass.entitlements`, which lists exactly one group.
enum Keychain {
    /// The bundle id used to be com.totpass.app. The service name stays, so existing items remain readable.
    static let defaultService = "com.totpass.app"

    struct Failure: LocalizedError {
        let status: OSStatus
        var errorDescription: String? {
            "Keychain: " + (SecCopyErrorMessageString(status, nil) as String? ?? tr("Fehler %d", Int(status)))
        }
    }

    #if os(macOS)
    /// True when the build carries the keychain entitlement (Xcode build with provisioning profile).
    /// Without it only the local login keychain can be used.
    static let available: Bool = {
        guard let task = SecTaskCreateFromSelf(nil) else { return false }
        return SecTaskCopyValueForEntitlement(task, "keychain-access-groups" as CFString, nil) != nil
    }()

    /// Which keychain the app works in: the user's choice (Settings → iCloud), local unless chosen otherwise.
    static var synced: Bool {
        get { available && UserDefaults.standard.bool(forKey: "iCloud") }
        set { UserDefaults.standard.set(newValue, forKey: "iCloud") }
    }
    #else
    static let available = true
    // ponytail: the iPhone always syncs; add the switch when someone wants local-only tokens there.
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
}

final class Store: ObservableObject {
    // ponytail: the name is stored with the tokens. Devices in different languages each get their own
    // default category; give it a fixed id if that ever matters.
    static var unsorted: String { tr("Sonstiges") }

    @Published var categories: [Category] = [] { didSet { save() } }
    @Published var error: String?
    /// The keychain `categories` came from and is saved to.
    @Published private(set) var iCloud = Keychain.synced
    /// If loading failed we must never write, or we would overwrite the real tokens with nothing.
    private var canSave = false

    init() { load() }

    private func load() {
        canSave = false
        do {
            let stored = try Keychain.load()
            var cats = stored
            // The default category used to be called "Unsortiert".
            if let i = cats.firstIndex(where: { $0.name == "Unsortiert" }), !cats.contains(where: { $0.name == Store.unsorted }) {
                cats[i].name = Store.unsorted
            }
            // One-time: data from the "one group per issuer" version -> single-token groups collapse into "Sonstiges".
            // macOS only: that version never existed on iOS, and a fresh iPhone must not regroup synced tokens.
            #if os(macOS)
            if !UserDefaults.standard.bool(forKey: "singlesMerged") {
                UserDefaults.standard.set(true, forKey: "singlesMerged")
                cats = Store.mergingSingles(cats)
            }
            #endif
            if cats != stored { try Keychain.save(cats) }
            categories = cats
            canSave = true
            error = nil
        } catch {
            self.error = error.localizedDescription + tr(" — Tokens nicht geladen, Speichern gesperrt.")
        }
    }

    #if os(macOS)
    /// Switches the keychain the app works in. Tokens stay where they are; `moveTokens` moves them.
    func useICloud(_ on: Bool) {
        Keychain.synced = on
        iCloud = Keychain.synced
        load()
    }

    struct MoveFailure: LocalizedError {
        var errorDescription: String? { tr("Die verschobenen Tokens ließen sich nicht zurücklesen; im Quell-Schlüsselbund wurde nichts gelöscht.") }
    }

    /// Moves tokens from one keychain to the other, keeping their category names.
    func moveTokens(_ ids: Set<UUID>, fromICloud: Bool) throws {
        let (rest, grown) = Store.moving(ids, from: try Keychain.load(synced: fromICloud), into: try Keychain.load(synced: !fromICloud))
        // Target first and verified: a failure in between leaves a token in both keychains, never in none.
        try Keychain.save(grown, synced: !fromICloud)
        guard try Keychain.load(synced: !fromICloud) == grown else { throw MoveFailure() }
        try Keychain.save(rest, synced: fromICloud)
        load()
    }

    static func moving(_ ids: Set<UUID>, from: [Category], into: [Category]) -> (from: [Category], into: [Category]) {
        var from = from, into = into
        for category in from {
            for token in category.tokens where ids.contains(token.id) { into = inserting(token, category: category.name, into: into) }
        }
        for i in from.indices { from[i].tokens.removeAll { ids.contains($0.id) } }
        from.removeAll { $0.tokens.isEmpty }
        return (from, into)
    }
    #endif

    /// In-memory store for the self-test; never touches the keychain.
    static func forTesting(_ categories: [Category]) -> Store {
        let store = Store(categories)
        return store
    }

    private init(_ categories: [Category]) {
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

    /// Sorts tokens from a format without categories: an issuer with several accounts, or one that already
    /// has a category, becomes a category; the rest goes to "Sonstiges".
    func categorized(_ tokens: [Token]) -> [Category] {
        let perIssuer = Dictionary(grouping: tokens, by: { $0.issuer.lowercased() }).mapValues(\.count)
        var cats: [Category] = []
        for token in tokens {
            let hasCategory = categories.contains { $0.name.caseInsensitiveCompare(token.issuer) == .orderedSame }
            let grouped = !token.issuer.isEmpty && (hasCategory || perIssuer[token.issuer.lowercased()]! > 1)
            cats = Store.inserting(token, category: grouped ? token.issuer : "", into: cats)
        }
        return cats
    }

    /// Adds imported tokens to the list. Tokens that are already there are skipped.
    /// `unsupported` names what the file reader had to leave out. Returns a summary for the user.
    func importTokens(_ imported: [Category], unsupported: [String] = []) -> String {
        var cats = categories
        var unsupported = unsupported
        var added = 0, duplicates = 0
        for category in imported {
            for var token in category.tokens {
                let all = cats.flatMap(\.tokens)
                // Only what TOTP.code implements; anything else would show wrong codes.
                if TOTP.code(secret: token.secret) == nil { unsupported.append(token.label); continue }
                if all.contains(where: { $0.secret == token.secret && $0.account == token.account }) { duplicates += 1; continue }
                if all.contains(where: { $0.id == token.id }) { token.id = UUID() } // same id, other secret: keep both
                cats = Store.inserting(token, category: category.name, into: cats)
                added += 1
            }
        }
        if added > 0 { categories = cats }
        if let error { return tr("Import nicht gespeichert: ") + error }
        var parts = [tr("%d importiert", added)]
        if duplicates > 0 { parts.append(tr("%d schon vorhanden", duplicates)) }
        if !unsupported.isEmpty { parts.append(tr("%d nicht unterstützt: ", unsupported.count) + unsupported.joined(separator: ", ")) }
        return parts.joined(separator: ", ") + "."
    }
}
