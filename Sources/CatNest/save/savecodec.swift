// Sources/CatNest/savecodec.swift — Savecodec implementation.

import Foundation

enum SaveCodecError: Error, Equatable {
    case invalidFormat
    case checksumMismatch
    case invalidPayload
}

/// Portable save code & JSON backup serializer (`CN1:<base64url>.<checksum12>`).
enum SaveCodec {
    private static let prefix = "CN1:"
    private static let salt = "catnest-save-v1"

    static func encode(_ save: SaveData) throws -> String {
        let data = try exportJSON(save, pretty: false)
        let b64 = data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        let sum = String(PromoStore.digestHex(salt: salt, normalizedCode: b64).prefix(12))
        return "\(prefix)\(b64).\(sum)"
    }

    static func decode(_ raw: String) throws -> SaveData {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix(prefix) else { throw SaveCodecError.invalidFormat }
        let body = String(trimmed.dropFirst(prefix.count))
        let parts = body.split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false)
        guard parts.count == 2 else { throw SaveCodecError.invalidFormat }
        let b64url = String(parts[0])
        let sum = String(parts[1]).lowercased()
        let expected = String(PromoStore.digestHex(salt: salt, normalizedCode: b64url).prefix(12))
        guard sum == expected else { throw SaveCodecError.checksumMismatch }

        var b64 = b64url
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let rem = b64.count % 4
        if rem != 0 { b64 += String(repeating: "=", count: 4 - rem) }
        guard let data = Data(base64Encoded: b64) else { throw SaveCodecError.invalidPayload }
        return try importJSON(data)
    }

    static func exportJSON(_ save: SaveData, pretty: Bool = true) throws -> Data {
        let encoder = JSONEncoder()
        if pretty { encoder.outputFormatting = [.prettyPrinted, .sortedKeys] }
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(save)
    }

    static func importJSON(_ data: Data) throws -> SaveData {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(SaveData.self, from: data)
    }
}
