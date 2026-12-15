import Foundation

/// 判断两只猫是不是近亲。近亲之间不会生小猫，免得一家子越生越像、越生越少花样。
///
/// 近亲 = 父母和孩子，或者兄弟姐妹（只要有一个爸爸或妈妈是同一只就算）。
/// 0.7.2 以前出生的猫只记了爸妈的名字，所以名字和 id 都拿来比；猫成年以后就不能改名了，
/// 而能当爸妈的都是成年猫，所以用名字比也靠得住。
enum Kinship {
    static func related(_ a: CatRecord, _ b: CatRecord) -> Bool {
        let pa = parentKeys(a), pb = parentKeys(b)
        if !selfKeys(a).isDisjoint(with: pb) { return true }    // a 是 b 的爸爸或妈妈
        if !selfKeys(b).isDisjoint(with: pa) { return true }    // b 是 a 的爸爸或妈妈
        return !pa.isDisjoint(with: pb)                         // 有同一个爸爸或妈妈
    }

    /// a 和 b 一起生过几只小猫（在 records 里数爸妈正好是它俩的猫）
    static func kittens(of a: CatRecord, and b: CatRecord, among records: [CatRecord]) -> Int {
        let ka = selfKeys(a), kb = selfKeys(b)
        return records.filter { kid in
            let p = parentKeys(kid)
            return !p.isDisjoint(with: ka) && !p.isDisjoint(with: kb)
        }.count
    }

    /// 能认出"这只猫"的记号：id 和名字
    private static func selfKeys(_ r: CatRecord) -> Set<String> {
        [r.id.uuidString, r.name]
    }

    /// 它爸妈的记号（领养来的、流浪猫没有爸妈记录 = 空）
    private static func parentKeys(_ r: CatRecord) -> Set<String> {
        Set((r.parentIDs ?? []) + (r.parents ?? []))
    }
}
