import Foundation

/// 版本号比较："0.6.10" 比 "0.6.9" 新；前面带不带 v 都行。
enum AppVersion {
    static func parts(_ s: String) -> [Int] {
        var t = s.trimmingCharacters(in: .whitespaces)
        if t.hasPrefix("v") || t.hasPrefix("V") { t.removeFirst() }
        return t.split(separator: ".").map { Int($0.prefix { $0.isNumber }) ?? 0 }
    }

    static func isNewer(_ a: String, than b: String) -> Bool {
        let x = parts(a), y = parts(b)
        for i in 0..<max(x.count, y.count) {
            let p = i < x.count ? x[i] : 0, q = i < y.count ? y[i] : 0
            if p != q { return p > q }
        }
        return false
    }

    /// 正在运行的这个 CatNest 是几版（从 .app 里的 Info.plist 读；直接跑测试版时是 "0"）
    static var current: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
    }
}

/// GitHub 上最新发布的那一版
struct UpdateRelease: Sendable, Equatable {
    let version: String     // "0.6.4"
    let zipURL: URL         // 发布里的 CatNest.zip
    let pageURL: URL        // 发布页，自动更新不了时打开它
    var sha256: String? = nil   // GitHub 给 CatNest.zip 算好的指纹（小写十六进制）；老的发布没有就是 nil

    init(version: String, zipURL: URL, pageURL: URL, sha256: String? = nil) {
        self.version = version; self.zipURL = zipURL; self.pageURL = pageURL; self.sha256 = sha256
    }

    /// 读 GitHub "最新发布" 接口返回的 JSON
    static func parse(_ data: Data) -> UpdateRelease? {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tag = obj["tag_name"] as? String,
              let page = (obj["html_url"] as? String).flatMap(URL.init(string:)),
              let assets = obj["assets"] as? [[String: Any]],
              let asset = assets.first(where: { ($0["name"] as? String) == "CatNest.zip" }),
              let zip = asset["browser_download_url"] as? String,
              let zipURL = URL(string: zip) else { return nil }
        let version = tag.hasPrefix("v") ? String(tag.dropFirst()) : tag
        // digest 长这样："sha256:86c6…"；别的算法或格式不对就当没有
        var sha: String?
        if let d = asset["digest"] as? String, d.hasPrefix("sha256:") {
            let hex = String(d.dropFirst(7)).lowercased()
            if hex.count == 64, hex.allSatisfy({ $0.isHexDigit }) { sha = hex }
        }
        return UpdateRelease(version: version, zipURL: zipURL, pageURL: page, sha256: sha)
    }

    /// 下载下来的文件和 GitHub 给的指纹对得上吗？发布没给指纹时放行（老版本的发布）
    static func matches(_ bytes: [UInt8], sha256 expected: String?) -> Bool {
        guard let expected else { return true }
        let got = SHA256Lite.hash(bytes).map { String(format: "%02x", $0) }.joined()
        return got == expected
    }
}

/// 一键更新时新版装到哪里（纯计算，方便测试）
enum UpdateTarget {
    /// macOS 把从下载文件夹直接打开的 App 放在一个只读的临时位置跑（App Translocation）
    static func isTranslocated(_ appPath: String) -> Bool {
        appPath.contains("/AppTranslocation/")
    }

    /// 能原地替换就原地替换；被隔离运行、或者所在文件夹没有写权限，就装到自己的 ~/Applications（一定能写）
    static func choose(appPath: String, parentWritable: Bool, home: String) -> String {
        if parentWritable && !isTranslocated(appPath) { return appPath }
        return home + "/Applications/CatNest.app"
    }
}

#if canImport(AppKit) && !WINSHIM
import AppKit

/// 检查更新、一键更新（只有 Mac 版有）。
/// 打开 20 秒后去 GitHub 看一眼最新版本，之后每 6 小时看一次；有新版就告诉 AppDelegate。
/// 点"更新"：下载 CatNest.zip → 核对 SHA-256 → 解压 → 检查是不是 CatNest → 退出自己（会存档）→
/// 一个小脚本等我们退出后换掉旧的 .app，再把新的打开。存档在别的地方，不受影响。
@MainActor
final class Updater {
    enum State { case idle, downloading }

    private(set) var latest: UpdateRelease?     // 比现在新的版本；没有就是 nil
    private(set) var state = State.idle
    var onChange: (@MainActor () -> Void)?
    var onFound: (@MainActor (UpdateRelease) -> Void)?      // 发现了一个新版本（每个版本只调一次）
    var onFailed: (@MainActor (UpdateRelease, String) -> Void)?
    var beforeQuit: (@MainActor () -> Void)?                // 退出前存档

    static let api = URL(string: "https://api.github.com/repos/BigBrainDevBros/CatNest/releases/latest")!
    let current = AppVersion.current
    private var timer: Timer?

    /// 只有从 CatNest.app 打开时才能换掉自己；直接跑 .build/debug/CatNest 时不检查
    var appURL: URL { Bundle.main.bundleURL }
    var canSelfUpdate: Bool { appURL.pathExtension == "app" }

    func start(firstCheckAfter delay: Double = 20) {
        guard canSelfUpdate else {
            Log.debug("不是从 CatNest.app 打开的，不检查更新")
            return
        }
        after(delay) { [weak self] in self?.check() }
        timer = makeTimer(6 * 3600, tolerance: 600) { [weak self] in self?.check() }
    }

    func check() {
        var request = URLRequest(url: Self.api, timeoutInterval: 20)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("CatNest/\(current)", forHTTPHeaderField: "User-Agent")
        URLSession.shared.dataTask(with: request) { [weak self] data, _, _ in
            let release = data.flatMap(UpdateRelease.parse)
            Task { @MainActor [weak self] in self?.received(release) }
        }.resume()
    }

    private func received(_ release: UpdateRelease?) {
        guard let release else { Log.debug("检查更新：没连上 GitHub，下次再试"); return }
        guard AppVersion.isNewer(release.version, than: current) else {
            Log.debug("检查更新：已经是最新版 \(current)")
            return
        }
        let isNew = latest != release
        latest = release
        Log.debug("检查更新：有新版本 \(release.version)（现在是 \(current)）")
        onChange?()
        if isNew { onFound?(release) }
    }

    // MARK: - 一键更新

    func install() {
        guard let release = latest, state == .idle else { return }
        let fm = FileManager.default
        let here = appURL
        let dest = URL(fileURLWithPath: UpdateTarget.choose(
            appPath: here.path,
            parentWritable: fm.isWritableFile(atPath: here.deletingLastPathComponent().path),
            home: fm.homeDirectoryForCurrentUser.path))
        if dest.standardizedFileURL != here.standardizedFileURL {
            // 原来那个换不了（没写权限 / 被系统隔离运行）：装到 ~/Applications，先说一声
            guard confirmRelocate(to: dest) else { return }
            do {
                try fm.createDirectory(at: dest.deletingLastPathComponent(), withIntermediateDirectories: true)
            } catch {
                NSWorkspace.shared.open(release.pageURL)        // 连自己的文件夹都建不了：只好手动下载
                return
            }
        }
        state = .downloading
        onChange?()
        Log.debug("开始下载 \(release.version)：\(release.zipURL)")
        let bundleID = Bundle.main.bundleIdentifier ?? "com.catnest.app"
        URLSession.shared.downloadTask(with: release.zipURL) { [weak self] file, _, error in
            // 下载好的临时文件在这个回调结束后就会被删掉，所以解压也在这里做（后台线程）
            let result: Result<URL, UpdateError>
            if let file {
                result = Result {
                    // 先核对指纹：下载断了、被换了，都不解压
                    let bytes = [UInt8]((try? Data(contentsOf: file)) ?? Data())
                    guard UpdateRelease.matches(bytes, sha256: release.sha256) else { throw UpdateError.badChecksum }
                    return try Self.unpack(zip: file, version: release.version, bundleID: bundleID)
                }
                    .mapError { $0 as? UpdateError ?? .other($0.localizedDescription) }
            } else {
                result = .failure(.other(error?.localizedDescription ?? "download failed"))
            }
            Task { @MainActor [weak self] in self?.unpacked(result, release: release, dest: dest) }
        }.resume()
    }

    /// 新版要装到别的地方：问一下，顺便告诉你旧的那个可以删掉
    private func confirmRelocate(to dest: URL) -> Bool {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = L10n.tr("Install the update in your own Applications folder?",
                                    "把新版装到你自己的「应用程序」文件夹？",
                                    "把新版裝到你自己的「應用程式」檔案夾？")
        alert.informativeText = L10n.tr(
            "This copy of CatNest can't replace itself (its folder is read-only). The new version goes to \(dest.path), and later updates will work in one click there.\nAfterwards you can move the old CatNest to the Trash. Your cats and save are kept.",
            "现在这个 CatNest 所在的位置不能替换（只读或没有权限）。新版会装到 \(dest.path)，以后在那里都能一键更新。\n更新好以后，可以把旧的 CatNest 拖进废纸篓。猫和存档都会保留。",
            "現在這個 CatNest 所在的位置不能替換（唯讀或沒有權限）。新版會裝到 \(dest.path)，以後在那裡都能一鍵更新。\n更新好以後，可以把舊的 CatNest 拖進垃圾桶。貓和存檔都會保留。")
        alert.addButton(withTitle: L10n.tr("Update", "更新", "更新"))
        alert.addButton(withTitle: L10n.tr("Cancel", "取消", "取消"))
        return alert.runModal() == .alertFirstButtonReturn
    }

    enum UpdateError: Error {
        case notCatNest, wrongVersion(String), badChecksum, other(String)
        var text: String {
            switch self {
            case .notCatNest: return L10n.tr("the download is not CatNest", "下载到的不是 CatNest", "下載到的不是 CatNest")
            case .wrongVersion(let v): return L10n.tr("the download is version \(v)", "下载到的是 \(v) 版", "下載到的是 \(v) 版")
            case .badChecksum: return L10n.tr("the download is damaged, try again", "下载的文件不完整或被改过，请再试一次", "下載的檔案不完整或被改過，請再試一次")
            case .other(let s): return s
            }
        }
    }

    /// 解压，并确认里面真的是 CatNest、版本也对得上。返回新 .app 的位置
    nonisolated private static func unpack(zip: URL, version: String, bundleID: String) throws -> URL {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent("CatNestUpdate-\(UUID().uuidString)")
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        let ditto = Process()
        ditto.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        ditto.arguments = ["-x", "-k", zip.path, dir.path]
        try ditto.run()
        ditto.waitUntilExit()
        let app = dir.appendingPathComponent("CatNest.app")
        guard ditto.terminationStatus == 0, let info = Bundle(url: app)?.infoDictionary,
              info["CFBundleIdentifier"] as? String == bundleID else { throw UpdateError.notCatNest }
        let got = info["CFBundleShortVersionString"] as? String ?? "?"
        guard got == version else { throw UpdateError.wrongVersion(got) }
        return app
    }

    private func unpacked(_ result: Result<URL, UpdateError>, release: UpdateRelease, dest: URL) {
        switch result {
        case .failure(let e):
            state = .idle
            onChange?()
            Log.debug("更新失败：\(e.text)")
            onFailed?(release, e.text)
        case .success(let newApp):
            Log.debug("新版本解压好了，退出后换上：\(newApp.path)")
            do {
                try launchSwapScript(newApp: newApp, dest: dest)
            } catch {
                state = .idle
                onChange?()
                onFailed?(release, error.localizedDescription)
                return
            }
            beforeQuit?()
            NSApp.terminate(nil)
        }
    }

    /// 一个小脚本：等我们退出 → 旧的挪开 → 新的放进去（失败就把旧的挪回来）→ 打开
    private func launchSwapScript(newApp: URL, dest: URL) throws {
        let script = """
        #!/bin/bash
        PID="$1"; NEW="$2"; DEST="$3"
        for i in $(seq 1 150); do kill -0 "$PID" 2>/dev/null || break; sleep 0.2; done
        BAK="$DEST.old-$$"
        if [ ! -e "$DEST" ]; then
          mkdir -p "$(dirname "$DEST")" && ditto "$NEW" "$DEST"       # 装到新地方（~/Applications）
        elif mv "$DEST" "$BAK"; then
          if ditto "$NEW" "$DEST"; then rm -rf "$BAK"; else rm -rf "$DEST"; mv "$BAK" "$DEST"; fi
        fi
        xattr -dr com.apple.quarantine "$DEST" 2>/dev/null
        rm -rf "$(dirname "$NEW")"
        open "$DEST"
        """
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("catnest-update-\(UUID().uuidString).sh")
        try script.write(to: url, atomically: true, encoding: .utf8)
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/bash")
        p.arguments = [url.path, String(ProcessInfo.processInfo.processIdentifier), newApp.path, dest.path]
        try p.run()             // 我们退出以后它还会接着跑
    }
}
#endif
