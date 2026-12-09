import Foundation
import LineDashCore

/// Saved progress and settings (UserDefaults, keys as in the prototype's localStorage "ld3-*").
final class Store {
    static let shared = Store()
    private let d = UserDefaults.standard

    /// stage index -> best time (seconds). A stage in `assist` was cleared only with a revive (pale striped tile).
    var cleared: [Int: Double] {
        get { (d.dictionary(forKey: "ld3-cleared") as? [String: Double] ?? [:]).reduce(into: [:]) { r, kv in if let k = Int(kv.key) { r[k] = kv.value } } }
        set { d.set(newValue.reduce(into: [String: Double]()) { $0[String($1.key)] = $1.value }, forKey: "ld3-cleared") }
    }
    var assist: Set<Int> {
        get { Set((d.array(forKey: "ld3-assist2") as? [Int]) ?? []) }
        set { d.set(Array(newValue).sorted(), forKey: "ld3-assist2") }
    }
    /// stages passed with "watch an ad to skip": the next one is open, but they stay uncleared
    var skipped: Set<Int> {
        get { Set((d.array(forKey: "ld3-skipped") as? [Int]) ?? []) }
        set { d.set(Array(newValue).sorted(), forKey: "ld3-skipped") }
    }
    /// deaths on a stage that is not cleared yet (for the skip offer)
    var fails: [Int: Int] {
        get { (d.dictionary(forKey: "ld3-fails") as? [String: Int] ?? [:]).reduce(into: [:]) { r, kv in if let k = Int(kv.key) { r[k] = kv.value } } }
        set { d.set(newValue.reduce(into: [String: Int]()) { $0[String($1.key)] = $1.value }, forKey: "ld3-fails") }
    }
    var endlessBest: Int {
        get { d.integer(forKey: "ld3-bests-endless") }
        set { d.set(newValue, forKey: "ld3-bests-endless") }
    }
    /// today's endless best: (day key, meters)
    var dayBest: (day: Int, m: Int) {
        get { (d.integer(forKey: "ld3-day-k"), d.integer(forKey: "ld3-day-m")) }
        set { d.set(newValue.day, forKey: "ld3-day-k"); d.set(newValue.m, forKey: "ld3-day-m") }
    }
    var skin: Int {
        get { let v = d.integer(forKey: "ld3-skin"); return Skins.all.indices.contains(v) && Skins.unlocked(v) ? v : 0 }
        set { d.set(newValue, forKey: "ld3-skin") }
    }
    /// the invite reward: got by running one race in a "みんなで遊ぶ" room with someone else
    var goldSkin: Bool {
        get { d.bool(forKey: "ld3-gold") }
        set { d.set(newValue, forKey: "ld3-gold") }
    }
    /// Game Center players I've run a room race with (5 different ones unlock the rainbow skin)
    var friendIDs: [String] {
        get { d.stringArray(forKey: "ld3-friends") ?? [] }
        set { d.set(newValue, forKey: "ld3-friends") }
    }
    var rainbowSkin: Bool { friendIDs.count >= Skins.rainbowFriends }
    /// first-time clears at which we ask for an App Store rating (Apple shows it at most 3 times a year)
    var reviewAsked: [Int] {
        get { d.array(forKey: "ld3-review") as? [Int] ?? [] }
        set { d.set(newValue, forKey: "ld3-review") }
    }
    var vibration: Bool {
        get { d.object(forKey: "ld3-vib") as? Bool ?? true }
        set { d.set(newValue, forKey: "ld3-vib") }
    }
    var nick: String {
        get { d.string(forKey: "ld3-nick") ?? "" }
        set { d.set(String(newValue.prefix(12)), forKey: "ld3-nick") }
    }
}

/// Runner colours (settings). `family` is used to skip the same colour family for other players in multiplayer.
enum Skins {
    struct Skin { let name: String; let hex: UInt32?; let family: String; var invite = false; var rainbow = false }
    static let all: [Skin] = [
        Skin(name: "くろ", hex: nil, family: "black"), Skin(name: "あお", hex: 0x2563eb, family: "blue"),
        Skin(name: "みどり", hex: 0x15803d, family: "green"), Skin(name: "むらさき", hex: 0x7c3aed, family: "purple"),
        Skin(name: "オレンジ", hex: 0xea580c, family: "orange"), Skin(name: "ピンク", hex: 0xdb2777, family: "pink"),
        Skin(name: "きん", hex: 0xc9a227, family: "orange", invite: true),
        Skin(name: "にじ", hex: 0xe3342f, family: "rainbow", invite: true, rainbow: true),
    ]
    static let rainbowFriends = 5
    static func unlocked(_ i: Int) -> Bool {
        let k = all[i]
        if k.rainbow { return Store.shared.rainbowSkin }
        return !k.invite || Store.shared.goldSkin
    }
    /// the rainbow skin's colour at time t (one lap of the hues every 2.5 s)
    static func rainbowHex(_ t: Double) -> UInt32 {
        let h = (t / 2.5).truncatingRemainder(dividingBy: 1) * 6, s = 0.85, v = 0.92
        let i = Int(h) % 6, f = h - Double(Int(h)), p = v * (1 - s), q = v * (1 - s * f), u = v * (1 - s * (1 - f))
        let (r, g, b): (Double, Double, Double) = [(v, u, p), (q, v, p), (p, v, u), (p, q, v), (u, p, v), (v, p, q)][i]
        return UInt32(r * 255) << 16 | UInt32(g * 255) << 8 | UInt32(b * 255)
    }
    static let appURL = URL(string: "https://apps.apple.com/app/id6840343445")!
}

/// The endless course changes every day at 5:00 JST (= 20:00 UTC): yyyymmdd of (now + 4 h) in UTC.
enum Daily {
    static func key(_ now: Date = Date()) -> Int {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let c = cal.dateComponents([.year, .month, .day], from: now.addingTimeInterval(4 * 3600))
        return c.year! * 10000 + c.month! * 100 + c.day!
    }
}
