// 程序从这里开始。真正的入口是 CatNestLib 里的 CatNestApp.main()：
// Mac 版在 CatNestApp.swift，Windows 版在 WinSystem.swift。
import CatNestLib

MainActor.assumeIsolated {
    CatNestApp.main()
}
