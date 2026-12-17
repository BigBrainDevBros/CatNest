import Foundation

/// 匿名使用统计：只为了知道"有多少人装了 CatNest、有多少人还在用"。
///
/// 发出去的只有三样东西：一个第一次打开时随机生成的 ID（和你的名字、电脑、存档都没关系），
/// CatNest 的版本号，和平台（"mac"）。同一台电脑每天最多发一次。
/// 不发：猫的名字、存档内容、电脑名、用户名、IP 以外的任何网络信息。
/// 服务器那边只能写不能读：这里用的发布密钥只能调用 `ping`，读不到表里的任何数据。
/// 设置 → 通用 里可以关掉；关掉后一个字节都不再发。
enum UsageStats {
    static let endpoint = URL(string: "https://adsnypipxwyndzyjxcro.supabase.co/rest/v1/rpc/ping")!
    /// Supabase 的"发布密钥"：本来就是给客户端公开用的，只能调用 ping
    static let apiKey = "sb_publishable_KqMYixWYYS_dc3_xZkbBlg_py5rf1Lv"

    static let idKey = "CatNestStatsID"
    static let dayKey = "CatNestStatsDay"
    static let offKey = "CatNestStatsOff"

    /// 统计开着吗（默认开；存在 UserDefaults 里，不进存档，这样存档码搬到别的电脑也不会共用 ID）
    static var enabled: Bool {
        get { !UserDefaults.standard.bool(forKey: offKey) }
        set { UserDefaults.standard.set(!newValue, forKey: offKey) }
    }

    /// UTC 日期，"2026-12-17"
    static func dayString(_ date: Date) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }

    /// 今天还要不要报一次
    static func shouldPing(enabled: Bool, lastDay: String?, today: String) -> Bool {
        enabled && lastDay != today
    }

    /// 发给服务器的 JSON
    static func body(id: String, version: String, platform: String) -> Data {
        let obj: [String: String] = ["p_id": id, "p_version": version, "p_platform": platform]
        return (try? JSONSerialization.data(withJSONObject: obj, options: [.sortedKeys])) ?? Data()
    }
}

#if canImport(AppKit) && !WINSHIM
import AppKit

extension UsageStats {
    @MainActor private static var timer: Timer?

    /// 打开 30 秒后报一次，之后每 6 小时看看是不是换了一天。
    /// 只有从 CatNest.app 打开时才统计：开发时直接跑 .build/debug/CatNest、跑测试都不算。
    @MainActor static func start() {
        guard Bundle.main.bundleURL.pathExtension == "app", timer == nil else { return }
        after(30) { pingIfNeeded() }
        timer = makeTimer(6 * 3600, tolerance: 600) { pingIfNeeded() }
    }

    @MainActor static func pingIfNeeded() {
        let defaults = UserDefaults.standard
        let today = dayString(Date())
        guard shouldPing(enabled: enabled, lastDay: defaults.string(forKey: dayKey), today: today) else { return }
        let id: String
        if let saved = defaults.string(forKey: idKey), UUID(uuidString: saved) != nil {
            id = saved
        } else {
            id = UUID().uuidString.lowercased()
            defaults.set(id, forKey: idKey)
        }
        var request = URLRequest(url: endpoint, timeoutInterval: 20)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(apiKey, forHTTPHeaderField: "apikey")
        request.httpBody = body(id: id, version: AppVersion.current, platform: "mac")
        URLSession.shared.dataTask(with: request) { _, response, _ in
            let ok = (response as? HTTPURLResponse).map { (200..<300).contains($0.statusCode) } ?? false
            // 没发成功就不记今天，下次（6 小时后或下次打开）再试
            if ok { Task { @MainActor in UserDefaults.standard.set(today, forKey: dayKey) } }
        }.resume()
    }
}
#endif
