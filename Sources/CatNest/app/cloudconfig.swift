import Foundation

/// CatNest 用的 Supabase 项目：匿名安装统计（usagestats.swift）和在线兑换码（promoonline.swift）。
/// apiKey 是 Supabase 的"发布密钥"，本来就是给客户端公开用的：
/// 它只能调用 ping、只能读"开着的兑换码"的指纹，别的都读不到也写不了。
enum CloudConfig {
    static let restBase = "https://adsnypipxwyndzyjxcro.supabase.co/rest/v1"
    static let apiKey = "sb_publishable_KqMYixWYYS_dc3_xZkbBlg_py5rf1Lv"
}
