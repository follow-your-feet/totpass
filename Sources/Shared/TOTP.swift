import CryptoKit
import Foundation

enum TOTP {
    static let period: TimeInterval = 30

    static func base32Decode(_ s: String) -> Data? {
        let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ234567")
        var bits = 0, value = 0
        var out = Data()
        for ch in s.uppercased() where ch != "=" && ch != " " && ch != "-" {
            guard let i = alphabet.firstIndex(of: ch) else { return nil }
            value = (value << 5) | i
            bits += 5
            if bits >= 8 {
                bits -= 8
                out.append(UInt8((value >> bits) & 0xFF))
                value &= (1 << bits) - 1
            }
        }
        return out.isEmpty ? nil : out
    }

    // ponytail: SHA1 / 6 digits / 30 s only — what practically every site uses.
    // Add per-token algorithm/digits/period when a site needs something else.
    static func code(secret: String, at date: Date = Date()) -> String? {
        guard let key = base32Decode(secret) else { return nil }
        var counter = UInt64(date.timeIntervalSince1970 / period).bigEndian
        let mac = Data(HMAC<Insecure.SHA1>.authenticationCode(
            for: Data(bytes: &counter, count: 8), using: SymmetricKey(data: key)))
        let o = Int(mac[19] & 0x0F)
        let n = UInt32(mac[o] & 0x7F) << 24 | UInt32(mac[o + 1]) << 16 | UInt32(mac[o + 2]) << 8 | UInt32(mac[o + 3])
        return String(format: "%06d", n % 1_000_000)
    }
}
