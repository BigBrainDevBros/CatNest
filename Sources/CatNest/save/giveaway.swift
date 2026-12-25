import Foundation

/// 送给别人的宠物：存档里留一份它的记录（起名时不和它重名）。狗每过几天会回来看你，猫不会
struct GivenPet: Codable {
    enum Kind: String, Codable { case cat, dog }
    var kind: Kind
    var cat: CatRecord? = nil       // kind == .cat 时有
    var dog: DogRecord? = nil       // kind == .dog 时有
    var givenAt: Date               // 哪天送走的
    var nextVisitAt: Date           // 下次回来看你的时间（真实时间，每过几天）
    var visits = 0                  // 回来看过几次
    var lastVisitAt: Date? = nil    // 上次回来是什么时候（老存档没有）

    /// 它的 id（猫和狗的 id 都是 UUID）
    var petID: UUID? { cat?.id ?? dog?.id }
    /// 它的名字
    var name: String { cat?.name ?? dog?.name ?? "" }

    enum CodingKeys: String, CodingKey {
        case kind, cat, dog, givenAt, nextVisitAt, visits, lastVisitAt
    }
}

extension GivenPet {
    /// 自己写读档：以后加的新字段读不到就用默认值，老存档也能读
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        kind = try c.decode(Kind.self, forKey: .kind)
        cat = try c.decodeIfPresent(CatRecord.self, forKey: .cat)
        dog = try c.decodeIfPresent(DogRecord.self, forKey: .dog)
        givenAt = try c.decodeIfPresent(Date.self, forKey: .givenAt) ?? Date()
        nextVisitAt = try c.decodeIfPresent(Date.self, forKey: .nextVisitAt) ?? givenAt
        visits = try c.decodeIfPresent(Int.self, forKey: .visits) ?? 0
        lastVisitAt = try c.decodeIfPresent(Date.self, forKey: .lastVisitAt)
    }
}

/// 送人的规则：都是不碰窗口的纯计算，方便写测试
enum GiveAwayRules {
    /// 一天有多少秒
    static let day: Double = 86400
    /// 两次回来看你隔多久：2 到 4 天（秒）
    static let visitGap: ClosedRange<Double> = (2 * day)...(4 * day)
    /// 每次回来待多久：20 到 40 分钟（秒，按陪伴时钟算）
    static let stayRange: ClosedRange<Double> = (20.0 * 60)...(40.0 * 60)
    /// --debug-giveaway：20 秒后就回来，待 60 秒
    static let debugGap: Double = 20
    static let debugStay: Double = 60

    /// 为什么不能送人
    enum Block: Equatable {
        case onlyPet        // 家里只剩它一只宠物
        case visitor        // 它是来串门 / 回来做客的，不是你家的
        case outOnWalk      // 狗正在外面散步
    }

    /// 下次回来的时间。roll 是 0...1 的随机数（测试时可以自己给）
    static func nextVisit(after now: Date, debug: Bool, roll: Double = Double.random(in: 0...1)) -> Date {
        if debug { return now.addingTimeInterval(debugGap) }
        let t: Double = min(max(roll, 0), 1)
        let gap: Double = visitGap.lowerBound + (visitGap.upperBound - visitGap.lowerBound) * t
        return now.addingTimeInterval(gap)
    }

    /// 这次待多少秒
    static func stay(debug: Bool, roll: Double = Double.random(in: 0...1)) -> Double {
        if debug { return debugStay }
        let t: Double = min(max(roll, 0), 1)
        return stayRange.lowerBound + (stayRange.upperBound - stayRange.lowerBound) * t
    }

    /// 到时间了没有
    static func isDue(_ pet: GivenPet, now: Date) -> Bool {
        now >= pet.nextVisitAt
    }

    /// 会不会回来做客：只有狗会。送走的猫就留在新家，不再回来（老存档里送走的猫也一样）
    static func comesBack(_ pet: GivenPet) -> Bool {
        pet.kind == .dog
    }

    /// 已经到时间的里面，等得最久的那一个（下标）。没有就是 nil。
    /// 关了好几天 App 也只回来一次：一次只挑一个。送走的猫不算
    static func nextDueIndex(_ list: [GivenPet], now: Date) -> Int? {
        var best: Int?
        for i in list.indices where comesBack(list[i]) && isDue(list[i], now: now) {
            if let b = best, list[b].nextVisitAt <= list[i].nextVisitAt { continue }
            best = i
        }
        return best
    }

    /// 能不能开始一次回访：App 正常在跑、没被你藏起来、不在专注 / 安静模式、也没有别的客人
    static func canStartVisit(running: Bool, hidden: Bool, normalContext: Bool, otherVisit: Bool) -> Bool {
        running && !hidden && normalContext && !otherVisit
    }

    /// 这只猫能不能送人。residentCats = 你家现在有几只猫（不算客人）；
    /// otherPets = 家里别的宠物（狗、蛇、鱼）有几只。最后一只宠物（不管是什么）不能送走
    static func catBlock(isStray: Bool, isVisitor: Bool, residentCats: Int, otherPets: Int = 0) -> Block? {
        if isStray || isVisitor { return .visitor }
        if residentCats + otherPets <= 1 { return .onlyPet }
        return nil
    }

    /// 这只狗能不能送人。residentPets = 家里一共几只自己的宠物（包括它）
    static func dogBlock(isVisitor: Bool, isOut: Bool, residentPets: Int = 2) -> Block? {
        if isVisitor { return .visitor }
        if residentPets <= 1 { return .onlyPet }
        if isOut { return .outOnWalk }
        return nil
    }

    /// --debug-giveaway 刚打开 App：每个都最晚在启动 20 秒后回来
    static func debugPrimed(_ list: [GivenPet], launchedAt: Date) -> [GivenPet] {
        let soon = launchedAt.addingTimeInterval(debugGap)
        return list.map { pet in
            var p = pet
            if p.nextVisitAt > soon { p.nextVisitAt = soon }
            return p
        }
    }
}
