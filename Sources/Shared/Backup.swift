import CommonCrypto
import CryptoKit
import Foundation

/// TOTPass's own export format: one JSON file. With a password the token list is encrypted
/// (PBKDF2-HMAC-SHA256 -> AES-256-GCM), without one it is stored in plain text.
enum Backup {
    enum Failure: LocalizedError {
        case notABackup, passwordNeeded, wrongPassword
        var errorDescription: String? {
            switch self {
            case .notABackup: tr("Datei ist kein TOTPass-Export.")
            case .passwordNeeded: tr("Die Datei ist verschlüsselt; Passwort nötig.")
            case .wrongPassword: tr("Falsches Passwort oder beschädigte Datei.")
            }
        }
    }

    private struct File: Codable {
        var format = "totpass"
        var version = 1
        var categories: [Category]?
        var salt: Data?
        var iterations: Int?
        var sealed: Data?
    }

    static func export(_ categories: [Category], password: String) throws -> Data {
        var file = File()
        if password.isEmpty {
            file.categories = categories
        } else {
            let salt = Data((0..<16).map { _ in UInt8.random(in: .min ... .max) })
            file.salt = salt
            file.iterations = 600_000
            file.sealed = try AES.GCM.seal(JSONEncoder().encode(categories), using: key(password, salt, 600_000)).combined
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(file)
    }

    static func isEncrypted(_ data: Data) -> Bool {
        (try? JSONDecoder().decode(File.self, from: data))?.sealed != nil
    }

    static func read(_ data: Data, password: String = "") throws -> [Category] {
        guard let file = try? JSONDecoder().decode(File.self, from: data), file.format == "totpass" else { throw Failure.notABackup }
        if let categories = file.categories { return categories }
        // The iteration count comes from the file: bounded, so a crafted file cannot hang the app.
        guard let sealed = file.sealed, let salt = file.salt, let iterations = file.iterations, (1...5_000_000).contains(iterations) else {
            throw Failure.notABackup
        }
        guard !password.isEmpty else { throw Failure.passwordNeeded }
        guard let box = try? AES.GCM.SealedBox(combined: sealed),
              let plain = try? AES.GCM.open(box, using: key(password, salt, iterations)),
              let categories = try? JSONDecoder().decode([Category].self, from: plain) else { throw Failure.wrongPassword }
        return categories
    }

    private static func key(_ password: String, _ salt: Data, _ iterations: Int) -> SymmetricKey {
        var out = [UInt8](repeating: 0, count: 32)
        let status = salt.withUnsafeBytes { s in
            CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2), password, password.utf8.count,
                                 s.bindMemory(to: UInt8.self).baseAddress, salt.count,
                                 CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), UInt32(iterations), &out, out.count)
        }
        precondition(status == kCCSuccess)
        return SymmetricKey(data: out)
    }
}
