import CoreImage
import Foundation

/// The formats of other authenticator apps: otpauth:// URIs (also as QR code images), Google Authenticator's
/// transfer QR codes and the JSON export of "OTP Manager". None of them knows categories or notes.
enum Formats {
    /// What a file yielded: the tokens TOTPass can show, and the names of those it cannot.
    struct Found {
        var tokens: [Token] = []
        var unsupported: [String] = []

        static func + (a: Found, b: Found) -> Found {
            Found(tokens: a.tokens + b.tokens, unsupported: a.unsupported + b.unsupported)
        }
    }

    struct NothingFound: LocalizedError {
        var errorDescription: String? { tr("Keine Tokens gefunden (erwartet: JSON-Export oder Bild mit QR-Code).") }
    }

    /// Reads any supported file except the TOTPass backup, which `Backup` handles.
    static func read(_ data: Data) throws -> Found {
        if let json = otpManager(data) { return json }
        let codes = qrStrings(inImage: data)
        let found = codes.compactMap { otpauth($0) ?? migration($0) }
        guard !found.isEmpty else { throw NothingFound() }
        return found.reduce(Found(), +)
    }

    /// TOTP.code only does SHA-1, 6 digits and 30 seconds; everything else would show wrong codes.
    private static func found(_ token: Token, supported: Bool) -> Found {
        supported && TOTP.code(secret: token.secret) != nil ? Found(tokens: [token]) : Found(unsupported: [token.label])
    }

    // MARK: otpauth://totp/Issuer:account?secret=…&issuer=…

    static func otpauth(_ uri: String) -> Found? {
        guard let parts = URLComponents(string: uri), parts.scheme == "otpauth" else { return nil }
        var query: [String: String] = [:]
        for item in parts.queryItems ?? [] { query[item.name.lowercased()] = item.value }
        let label = parts.path.hasPrefix("/") ? String(parts.path.dropFirst()) : parts.path
        var token = named(label, issuer: query["issuer"] ?? "")
        token.secret = (query["secret"] ?? "").filter { !$0.isWhitespace && $0 != "=" }.uppercased()
        return found(token, supported: parts.host == "totp" && (query["algorithm"] ?? "SHA1").uppercased() == "SHA1"
                     && (query["digits"] ?? "6") == "6" && (query["period"] ?? "30") == "30")
    }

    static func otpauth(for token: Token) -> String {
        var parts = URLComponents()
        parts.scheme = "otpauth"
        parts.host = "totp"
        parts.path = "/" + (token.issuer.isEmpty ? token.account : token.issuer + ":" + token.account)
        parts.queryItems = [URLQueryItem(name: "secret", value: token.secret)]
            + (token.issuer.isEmpty ? [] : [URLQueryItem(name: "issuer", value: token.issuer)])
        return parts.string ?? ""
    }

    /// Labels read "Issuer:account"; the issuer parameter wins over the prefix.
    private static func named(_ label: String, issuer: String) -> Token {
        let pieces = label.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
        if pieces.count == 2 { return Token(issuer: issuer.isEmpty ? pieces[0] : issuer, account: pieces[1]) }
        return Token(issuer: issuer, account: label.trimmingCharacters(in: .whitespaces))
    }

    // MARK: Google Authenticator: otpauth-migration://offline?data=<base64 protobuf>
    // MigrationPayload { repeated OtpParameters otp_parameters = 1; version = 2; batch_size = 3; batch_index = 4; batch_id = 5 }
    // OtpParameters { bytes secret = 1; string name = 2; string issuer = 3; algorithm = 4 (1 = SHA1);
    //                 digits = 5 (1 = six); type = 6 (2 = TOTP) }

    static func migration(_ uri: String) -> Found? {
        guard let parts = URLComponents(string: uri), parts.scheme == "otpauth-migration",
              let base64 = parts.queryItems?.first(where: { $0.name == "data" })?.value,
              let payload = Data(base64Encoded: base64.replacingOccurrences(of: " ", with: "+")),
              let fields = protobuf(payload) else { return nil }
        var all = Found()
        for case (1, .bytes(let entry)) in fields {
            guard let entry = protobuf(entry) else { return nil }
            var secret = Data(), name = "", issuer = ""
            var algorithm = 1, digits = 1, type = 2 // unset fields: assume the usual
            for (number, value) in entry {
                switch (number, value) {
                case (1, .bytes(let d)): secret = d
                case (2, .bytes(let d)): name = String(decoding: d, as: UTF8.self)
                case (3, .bytes(let d)): issuer = String(decoding: d, as: UTF8.self)
                case (4, .number(let n)): algorithm = n
                case (5, .number(let n)): digits = n
                case (6, .number(let n)): type = n
                default: break
                }
            }
            var token = named(name, issuer: issuer)
            token.secret = TOTP.base32Encode(secret)
            all = all + found(token, supported: algorithm == 1 && digits == 1 && type == 2)
        }
        return all
    }

    /// One URI per 10 tokens: more does not fit into a QR code a phone camera still reads.
    static func migration(for tokens: [Token]) -> [String] {
        let batches = stride(from: 0, to: tokens.count, by: 10).map { Array(tokens[$0..<min($0 + 10, tokens.count)]) }
        let batchID = Int.random(in: 1..<Int(Int32.max))
        return batches.enumerated().map { index, batch in
            var payload = Data()
            for token in batch {
                var entry = Data()
                entry.field(1, TOTP.base32Decode(token.secret) ?? Data())
                entry.field(2, Data((token.issuer.isEmpty ? token.account : token.issuer + ":" + token.account).utf8))
                entry.field(3, Data(token.issuer.utf8))
                entry.field(4, 1)
                entry.field(5, 1)
                entry.field(6, 2)
                payload.field(1, entry)
            }
            payload.field(2, 1)
            payload.field(3, batches.count)
            payload.field(4, index)
            payload.field(5, batchID)
            var parts = URLComponents()
            parts.scheme = "otpauth-migration"
            parts.host = "offline"
            // "+" must be escaped by hand: URLComponents leaves it alone and readers take it for a space.
            parts.percentEncodedQuery = "data=" + payload.base64EncodedString()
                .addingPercentEncoding(withAllowedCharacters: .alphanumerics)!
            return parts.string ?? ""
        }
    }

    private enum Value { case number(Int), bytes(Data) }

    /// Just enough protobuf: varint and length-delimited fields; nil if the data is malformed.
    private static func protobuf(_ data: Data) -> [(Int, Value)]? {
        let bytes = [UInt8](data)
        var i = 0
        func varint() -> Int? {
            var result: UInt64 = 0, shift: UInt64 = 0
            while i < bytes.count, shift < 64 {
                let byte = bytes[i]
                i += 1
                result |= UInt64(byte & 0x7F) << shift
                if byte < 0x80 { return Int(truncatingIfNeeded: result) }
                shift += 7
            }
            return nil
        }
        var fields: [(Int, Value)] = []
        while i < bytes.count {
            guard let tag = varint() else { return nil }
            switch tag & 7 {
            case 0:
                guard let n = varint() else { return nil }
                fields.append((tag >> 3, .number(n)))
            case 2:
                guard let length = varint(), length >= 0, i + length <= bytes.count else { return nil }
                fields.append((tag >> 3, .bytes(Data(bytes[i..<i + length]))))
                i += length
            case 1: i += 8
            case 5: i += 4
            default: return nil
            }
        }
        return i == bytes.count ? fields : nil
    }

    // MARK: OTP Manager JSON: [{"Issuer": …, "Username": …, "Secret": …, "Algorithm": …, "Period": 30, "Digits": 6}]

    private struct OTPManagerEntry: Codable {
        var Issuer: String?, Username: String?, Secret: String?, Algorithm: String?
        var Period: Int?, Digits: Int?, RowIndex: Int?
    }

    static func otpManager(_ data: Data) -> Found? {
        guard let entries = try? JSONDecoder().decode([OTPManagerEntry].self, from: data) else { return nil }
        return entries.map { e in
            let token = Token(issuer: (e.Issuer ?? "").trimmingCharacters(in: .whitespaces),
                              account: (e.Username ?? "").trimmingCharacters(in: .whitespaces),
                              secret: (e.Secret ?? "").filter { !$0.isWhitespace }.uppercased())
            return found(token, supported: (e.Period ?? 30) == 30 && (e.Digits ?? 6) == 6
                         && ["HMAC-SHA1", "SHA1"].contains((e.Algorithm ?? "SHA1").uppercased()))
        }.reduce(Found(), +)
    }

    static func otpManager(for tokens: [Token]) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(tokens.enumerated().map { index, token in
            OTPManagerEntry(Issuer: token.issuer, Username: token.account, Secret: token.secret,
                            Algorithm: "HMAC-SHA1", Period: 30, Digits: 6, RowIndex: index)
        })
    }

    // MARK: QR codes

    static func qrStrings(inImage data: Data) -> [String] {
        guard let image = CIImage(data: data),
              let detector = CIDetector(ofType: CIDetectorTypeQRCode, context: nil,
                                        options: [CIDetectorAccuracy: CIDetectorAccuracyHigh]) else { return [] }
        return detector.features(in: image).compactMap { ($0 as? CIQRCodeFeature)?.messageString }
    }

    /// PNG with the QR code of `string`, 8 pixels per module on a white margin of 4 modules.
    static func qrPNG(_ string: String) -> Data? {
        guard let filter = CIFilter(name: "CIQRCodeGenerator", parameters: ["inputMessage": Data(string.utf8),
                                                                           "inputCorrectionLevel": "M"]),
              let code = filter.outputImage, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let scaled = code.transformed(by: CGAffineTransform(scaleX: 8, y: 8))
        let frame = scaled.extent.insetBy(dx: -32, dy: -32)
        let image = scaled.composited(over: CIImage(color: .white).cropped(to: frame))
        return CIContext().pngRepresentation(of: image, format: .RGBA8, colorSpace: space)
    }
}

private extension Data {
    mutating func varint(_ value: Int) {
        var v = UInt64(value)
        while v >= 0x80 {
            append(UInt8(v & 0x7F) | 0x80)
            v >>= 7
        }
        append(UInt8(v))
    }

    mutating func field(_ number: Int, _ value: Int) {
        varint(number << 3)
        varint(value)
    }

    mutating func field(_ number: Int, _ bytes: Data) {
        varint(number << 3 | 2)
        varint(bytes.count)
        append(bytes)
    }
}
