import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking          // Windows 上联网的部分在单独的库里
#endif

/// 在线兑换码：新码加在 Supabase 的 promo_codes 表里，不用发新版本。
/// 表里和 App 里一样只有"加盐指纹"，没有兑换码原文；App 只能读到还开着（active）的码。
/// 加码：在 Supabase 的 SQL Editor 里运行 `select add_promo('兑换码', 小鱼干, 猫条, '备注');`
/// 停用：`update promo_codes set active = false where id = '…';`
/// 兑换时先查 App 里写好的码（不联网），查不到再联网取线上的列表核对。
extension PromoStore {
    static let onlineURL = URL(string: CloudConfig.restBase + "/promo_codes?select=id,salt,digest,fish,treats&active=eq.true")!

    /// 读服务器返回的 JSON 数组；格式不对的行跳过。整个不是数组就返回 nil
    static func parseOnline(_ data: Data) -> [Entry]? {
        guard let rows = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return nil }
        return rows.compactMap { r in
            guard let id = r["id"] as? String, !id.isEmpty,
                  let salt = r["salt"] as? String, !salt.isEmpty,
                  let digest = r["digest"] as? String, digest.count == 64, digest.allSatisfy(\.isHexDigit) else { return nil }
            let fish = max(0, (r["fish"] as? NSNumber)?.intValue ?? 0)
            let treats = max(0, (r["treats"] as? NSNumber)?.intValue ?? 0)
            return Entry(id: id, salt: salt, digestHex: digest.lowercased(), fishReward: fish, treatReward: treats)
        }
    }
}

/// 联网线程把结果放进来，主线程来取
private final class OnlineBox: @unchecked Sendable {
    private let lock = NSLock()
    private var finished = false
    private var list: [PromoStore.Entry]?

    func put(_ value: [PromoStore.Entry]?) {
        lock.lock()
        defer { lock.unlock() }
        list = value
        finished = true
    }

    /// nil = 还没好
    func take() -> [PromoStore.Entry]?? {
        lock.lock()
        defer { lock.unlock() }
        return finished ? .some(list) : nil
    }
}

extension PromoStore {
    /// 联网取线上的兑换码。没连上 / 服务器出错时给 nil。
    /// 每 0.1 秒看一眼结果：Windows 版的主循环靠定时器转，两边都用这个办法最稳
    @MainActor
    static func fetchOnline(_ done: @escaping @MainActor ([Entry]?) -> Void) {
        var request = URLRequest(url: onlineURL, timeoutInterval: 10)
        request.setValue(CloudConfig.apiKey, forHTTPHeaderField: "apikey")
        request.setValue("CatNest/\(AppVersion.current)", forHTTPHeaderField: "User-Agent")
        let box = OnlineBox()
        URLSession.shared.dataTask(with: request) { data, response, _ in
            let ok = (response as? HTTPURLResponse).map { (200..<300).contains($0.statusCode) } ?? false
            box.put(ok ? data.flatMap(parseOnline) : nil)
        }.resume()
        poll(box, triesLeft: 150, done)
    }

    @MainActor
    private static func poll(_ box: OnlineBox, triesLeft: Int, _ done: @escaping @MainActor ([Entry]?) -> Void) {
        if let result = box.take() {
            done(result)
        } else if triesLeft <= 0 {
            done(nil)
        } else {
            after(0.1) { poll(box, triesLeft: triesLeft - 1, done) }
        }
    }
}
