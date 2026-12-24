import Foundation

/// 宠物为什么叫。没有原因就不叫
enum CallReason: String, CaseIterable {
    case noWater, noFood, hungry, wantsWalk, lonely

    var text: String {
        switch self {
        case .noWater: return L10n.tr("the water is empty", "水喝光了", "水喝光了")
        case .noFood: return L10n.tr("the bowl is empty", "碗空了", "碗空了")
        case .hungry: return L10n.tr("I'm hungry", "肚子饿了", "肚子餓了")
        case .wantsWalk: return L10n.tr("let's go for a walk", "想出去玩", "想出去玩")
        case .lonely: return L10n.tr("come play with me", "陪我玩一会儿嘛", "陪我玩一會兒嘛")
        }
    }
}

/// 每种宠物的叫声
enum CallVoice: CaseIterable {
    case cat, dog, tiger, snake, bird, hamster

    var word: String {
        switch self {
        case .cat: return L10n.tr("Meow~", "喵～", "喵～")
        case .dog: return L10n.tr("Woof!", "汪！", "汪！")
        case .tiger: return L10n.tr("Rawr~", "嗷呜～", "嗷嗚～")
        case .snake: return L10n.tr("Hiss~", "嘶～", "嘶～")
        case .bird: return L10n.tr("Tweet!", "啾啾！", "啾啾！")
        case .hamster: return L10n.tr("Squeak!", "吱吱！", "吱吱！")
        }
    }
}

/// 什么时候叫：纯计算，方便写测试
struct CallClock {
    /// 两次叫之间最少隔多久（秒），实际在这个范围里随机
    static let gap: ClosedRange<Double> = 40 * 60...80 * 60
    /// 同一只宠物因为同一件事，隔这么久才会再叫
    static let sameReasonGap: Double = 3 * 3600
    /// 事情要持续这么久才叫（你可能正要去加水）
    static let patience: Double = 3 * 60

    struct Wish: Hashable {
        var pet: UUID
        var reason: CallReason
    }

    private(set) var nextAt: Double
    private var since: [Wish: Double] = [:]
    private var calledAt: [Wish: Double] = [:]

    /// 刚打开 App 的头 10 分钟不叫
    init(now: Double) { nextAt = now + 600 }

    /// 晚上 10 点到早上 8 点不叫
    static func isNight(hour: Int) -> Bool { hour >= 22 || hour < 8 }

    /// 现在谁该叫（没有就是 nil）。wishes 按要紧程度排好；quiet = 现在不该出声（安静模式、晚上……）
    mutating func pick(_ wishes: [Wish], now: Double, quiet: Bool, gap: Double = .random(in: Self.gap)) -> Wish? {
        let current = Set(wishes)
        since = since.filter { current.contains($0.key) }
        for w in wishes where since[w] == nil { since[w] = now }
        guard !quiet, now >= nextAt else { return nil }
        guard let w = wishes.first(where: { w in
            now - (since[w] ?? now) >= Self.patience && now - (calledAt[w] ?? -.infinity) >= Self.sameReasonGap
        }) else { return nil }
        calledAt[w] = now
        nextAt = now + gap
        return w
    }
}

/// 叫声用代码合成，不带声音文件。返回 -1...1 的采样
enum CallSynth {
    static let sampleRate = 22050.0

    static func samples(_ voice: CallVoice) -> [Float] {
        switch voice {
        case .cat: return meow(length: 0.62, low: 430, high: 690)
        case .tiger: return meow(length: 0.85, low: 150, high: 235)
        case .dog: return bark() + silence(0.09) + bark()
        case .bird: return chirp(0.09, 2300, 3300) + silence(0.05) + chirp(0.09, 2500, 3500) + silence(0.05) + chirp(0.13, 3300, 2300)
        case .hamster: return chirp(0.06, 1700, 2300) + silence(0.05) + chirp(0.07, 1800, 2400)
        case .snake: return hiss(0.55)
        }
    }

    private static func silence(_ seconds: Double) -> [Float] { [Float](repeating: 0, count: Int(seconds * sampleRate)) }

    /// 头尾淡入淡出，不会"啪"一声
    private static func envelope(_ p: Double, attack: Double, release: Double) -> Double {
        min(1, p / attack) * min(1, (1 - p) / release)
    }

    /// 喵：音高先升后降；嘴从"咿"张到"啊"再收成"呜"（共振峰跟着移动）
    private static func meow(length: Double, low: Double, high: Double) -> [Float] {
        let n = Int(length * sampleRate)
        let k = high / 690
        var phase = 0.0
        var raw: [Double] = []
        raw.reserveCapacity(n)
        for i in 0..<n {
            let p = Double(i) / Double(n)
            let wobble: Double = sin(2 * Double.pi * 6 * Double(i) / sampleRate)
            let rise: Double = sin(Double.pi * pow(p, 0.75))
            let f0: Double = (low + (high - low) * rise) * (1 + 0.012 * wobble)
            phase += 2 * Double.pi * f0 / sampleRate
            let mouth: Double = p < 0.45 ? 900 + 1000 * (p / 0.45) : 1900 - 1200 * ((p - 0.45) / 0.55)
            let formant: Double = mouth * k
            var v = 0.0
            for h in 1...10 {
                let f = f0 * Double(h)
                guard f < sampleRate * 0.45 else { break }
                let d: Double = (f - formant) / (650 * k)
                let loud: Double = exp(-d * d) + 0.35 / Double(h * h)
                v += sin(phase * Double(h)) * loud
            }
            raw.append(v * envelope(p, attack: 0.12, release: 0.35))
        }
        return normalized(raw)
    }

    private static func bark() -> [Float] {
        let n = Int(0.16 * sampleRate)
        var phase = 0.0, noise = Noise()
        return normalized((0..<n).map { i in
            let p = Double(i) / Double(n)
            phase += 2 * .pi * (420 - 210 * p) / sampleRate
            let tone = sin(phase) + 0.6 * sin(2 * phase) + 0.4 * sin(3 * phase)
            return (tone + 0.35 * noise.next()) * envelope(p, attack: 0.06, release: 0.7)
        })
    }

    private static func chirp(_ seconds: Double, _ from: Double, _ to: Double) -> [Float] {
        let n = Int(seconds * sampleRate)
        var phase = 0.0
        return normalized((0..<n).map { i in
            let p = Double(i) / Double(n)
            phase += 2 * .pi * (from + (to - from) * p) / sampleRate
            return sin(phase) * sin(.pi * p)
        }, peak: 0.6)
    }

    private static func hiss(_ seconds: Double) -> [Float] {
        let n = Int(seconds * sampleRate)
        var noise = Noise(), last = 0.0
        return normalized((0..<n).map { i in
            let x = noise.next(), y = x - last          // 去掉低音，只留"嘶"
            last = x
            return y * envelope(Double(i) / Double(n), attack: 0.2, release: 0.5)
        }, peak: 0.35)
    }

    private static func normalized(_ v: [Double], peak: Double = 0.9) -> [Float] {
        let top = v.reduce(0) { max($0, abs($1)) }
        return top > 0 ? v.map { Float($0 / top * peak) } : v.map { _ in 0 }
    }

    /// 固定种子的噪声：每次听起来一样，测试也好写
    private struct Noise {
        var s: UInt32 = 0x2545F491
        mutating func next() -> Double {
            s ^= s << 13; s ^= s >> 17; s ^= s << 5
            return Double(s) / Double(UInt32.max) * 2 - 1
        }
    }

    /// 16 位单声道 WAV（Windows 播放用）
    static func wav(_ samples: [Float], volume: Float) -> [UInt8] {
        var out: [UInt8] = []
        func put32(_ v: UInt32) { for k in 0..<4 { out.append(UInt8((v >> (8 * UInt32(k))) & 255)) } }
        func put16(_ v: UInt16) { out.append(UInt8(v & 255)); out.append(UInt8(v >> 8)) }
        let bytes = UInt32(samples.count * 2), rate = UInt32(sampleRate)
        out += Array("RIFF".utf8); put32(36 + bytes); out += Array("WAVEfmt ".utf8)
        put32(16); put16(1); put16(1); put32(rate); put32(rate * 2); put16(2); put16(16)
        out += Array("data".utf8); put32(bytes)
        for s in samples { put16(UInt16(bitPattern: Int16(max(-1, min(1, s * volume)) * 32767))) }
        return out
    }
}
