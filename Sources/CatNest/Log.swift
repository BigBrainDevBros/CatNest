import Foundation

/// 调试日志：只有加了 --debug 才打印
enum Log {
    static var enabled = false

    static func debug(_ message: @autoclosure () -> String) {
        guard enabled else { return }
        print("[CatNest] \(message())")
        #if !os(Windows)
        fflush(stdout)                  // 马上输出，不等缓冲区满（Windows 上 stdout 是个宏，用不了）
        #endif
    }
}
