// Sources/CatNest/PromoStore.swift — Promostore implementation.

#if canImport(CryptoKit)
import CryptoKit
#endif
import Foundation

/// Salted SHA-256 promo code validator. Plaintext codes are never stored in source code.
enum PromoStore {
    struct Entry {
        let id: String
        let salt: String
        let digestHex: String
        let fishReward: Int
        let treatReward: Int
    }

    enum Result: Equatable {
        case empty
        case invalid
        case alreadyRedeemed
        case redeemed(id: String, fishReward: Int, treatReward: Int)
    }

    /// 写在 App 里的兑换码（不联网也能用）。以后新加的码放在线上，见 promoonline.swift
    static let catalog: [Entry] = [
        Entry(
            id: "promo-2026-01",
            salt: "b3e272f1b3e5aedd",
            digestHex: "fd65e5944093fb03836155a5e0074aa3c473159457046b87ac23531376e0f837",
            fishReward: 2026,
            treatReward: 0
        ),
        Entry(
            id: "promo-2026-02",
            salt: "d6aa6e56c9889b39",
            digestHex: "bd5007a31ea27935c597c12bfdaa87f8c10e7a1123bbab56ed7f31eb8859c54f",
            fishReward: 7777,
            treatReward: 0
        )
    ]

    static func normalize(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    }

    static func digestHex(salt: String, normalizedCode: String) -> String {
        let payload = Array((salt + ":" + normalizedCode).utf8)
        #if canImport(CryptoKit)
        let hash = Array(SHA256.hash(data: Data(payload)))
        #else
        let hash = SHA256Lite.hash(payload)
        #endif
        return hash.map { String(format: "%02x", $0) }.joined()
    }

    /// Constant-time string comparison on fixed-length hex digests.
    private static func constantTimeEqual(_ a: String, _ b: String) -> Bool {
        let ab = Array(a.utf8)
        let bb = Array(b.utf8)
        guard ab.count == bb.count else { return false }
        var diff: UInt8 = 0
        for i in 0..<ab.count { diff |= ab[i] ^ bb[i] }
        return diff == 0
    }

    static func redeem(_ raw: String, alreadyRedeemed: Set<String>, entries: [Entry] = catalog) -> Result {
        let code = normalize(raw)
        guard !code.isEmpty else { return .empty }
        for entry in entries {
            let candidate = digestHex(salt: entry.salt, normalizedCode: code)
            if constantTimeEqual(candidate, entry.digestHex) {
                if alreadyRedeemed.contains(entry.id) { return .alreadyRedeemed }
                return .redeemed(id: entry.id, fishReward: entry.fishReward, treatReward: entry.treatReward)
            }
        }
        return .invalid
    }
}
