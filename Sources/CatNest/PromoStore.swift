import CryptoKit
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

    private static let catalog: [Entry] = [
        Entry(
            id: "launch-gift",
            salt: "d665915a79029c1c",
            digestHex: "c502df6a89a8b8d72e3ccb2931ee532bfa7a4335d18ff03082bfa4b7b82ebedc",
            fishReward: 150,
            treatReward: 2
        )
    ]

    static func normalize(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    }

    static func digestHex(salt: String, normalizedCode: String) -> String {
        let payload = Data((salt + ":" + normalizedCode).utf8)
        let hash = SHA256.hash(data: payload)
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
