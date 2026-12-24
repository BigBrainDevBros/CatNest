#if os(Windows)
import WinSDK

/// 播放内存里的一段 WAV（winmm.dll 里的 PlaySoundW）
@MainActor
enum WinSound {
    /// 边放边读这块内存，所以放完之前要一直留着；下一次播放时才换掉
    private static var buffer: UnsafeMutablePointer<UInt8>?

    static func play(_ wav: [UInt8]) {
        let name = Array("winmm.dll".utf16) + [0]
        guard !wav.isEmpty, let lib = LoadLibraryW(name), let f = GetProcAddress(lib, "PlaySoundW") else { return }
        typealias Fn = @convention(c) (UnsafeRawPointer?, UnsafeRawPointer?, UInt32) -> Int32
        let playSound = unsafeBitCast(f, to: Fn.self)
        _ = playSound(nil, nil, 0)                              // 停掉上一段，才能放掉它的内存
        buffer?.deallocate()
        let p = UnsafeMutablePointer<UInt8>.allocate(capacity: wav.count)
        p.initialize(from: wav, count: wav.count)
        buffer = p
        _ = playSound(p, nil, 0x0001 | 0x0002 | 0x0004)         // SND_ASYNC | SND_NODEFAULT | SND_MEMORY
    }
}
#elseif WINSHIM
@MainActor
enum WinSound {
    static func play(_ wav: [UInt8]) {}
}
#endif
