import Foundation

/// 送给别人的宠物：存档里留一份它的记录，它每过几天会回来看你
struct GivenPet: Codable {
    enum Kind: String, Codable { case cat, dog }
    var kind: Kind
    var cat: CatRecord? = nil       // kind == .cat 时有
    var dog: DogRecord? = nil       // kind == .dog 时有
    var givenAt: Date               // 哪天送走的
    var nextVisitAt: Date           // 下次回来看你的时间（真实时间，每过几天）
    var visits = 0                  // 回来看过几次
}
