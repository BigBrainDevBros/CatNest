// Sources/CatNest/Log.swift — Log implementation.

import Foundation

/// 调试日志：只有加了 --debug 才打印
enum Log {
    static var enabled = false

    static func debug(_ message: @autoclosure () -> String) {
        guard enabled else { return }
        print("[CatNest] \(message())")
        #if !os(Windows)
        fflush(stdout)
        #endif
    }
}
