import Foundation

/// 调试日志：只有加了 --debug 才打印
enum Log {
    static var enabled = false

    static func debug(_ message: @autoclosure () -> String) {
        guard enabled else { return }
        // 直接写到标准输出（不经过缓冲，这样日志马上能看到；Windows 上也能用）
        FileHandle.standardOutput.write(Data("[CatNest] \(message())\n".utf8))
    }
}
