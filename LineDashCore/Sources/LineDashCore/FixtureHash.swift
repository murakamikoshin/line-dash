// Hashes used to compare this port with the JS prototype (see prototype/check/make_fixtures.js). Also handy for replays.

public enum FixtureHash {
    @inline(__always) static func H(_ h: UInt32, _ v: Double) -> UInt32 {
        let b = v.bitPattern
        var h = (h ^ UInt32(truncatingIfNeeded: b)) &* 16777619
        h = (h ^ UInt32(truncatingIfNeeded: b >> 32)) &* 16777619
        return h
    }
    static func hex(_ v: Double) -> String { let s = String(v.bitPattern, radix: 16); return String(repeating: "0", count: 16 - s.count) + s }

    public static func course(_ c: Course) -> String {
        var h: UInt32 = 2166136261
        func add(_ v: Double) { h = H(h, v) }
        for s in c.spikes { add(s.x); add(s.y) }
        for q in c.coins { add(q.x); add(q.y) }
        for q in c.pits { add(q.x0); add(q.x1); add(q.y); add(q.dp) }
        for q in c.guide { add(q.x); add(q.y) }
        for v in c.abyss { add(v) }
        for q in c.cps { add(q.x); add(q.y) }
        for s in c.secs { add(s.x0); add(s.len); add(s.regen); add(s.g); add(s.minS); add(s.minS2); add(s.reach); add(s.fade); add(s.dark) }
        return "\(c.spikes.count) \(c.coins.count) \(c.pits.count) \(c.guide.count) \(c.abyss.count) \(hex(c.end)) \(String(h, radix: 16))"
    }

    public static func trace(_ cfg: GameConfig, _ key: String, _ seed: Double) -> String {
        let a = Bots.arch[key]!, r = RNG(seed * 7919 + Double(key.count) * 31)
        let g = Game(cfg), bot = Bot(a, r)
        var h: UInt32 = 2166136261
        var i = 0
        while i < 60 * 300 && g.over == nil {
            let pen = bot.frame(g)
            if let p = pen { h = H(h, p.x); h = H(h, p.y) }
            g.step(pen)
            h = H(h, g.R.x); h = H(h, g.R.y); h = H(h, g.ink); h = H(h, g.R.sp)
            i += 1
        }
        let res = g.over == nil ? "timeout" : (g.over!.win ? "win" : "lose")
        return "\(res) \(g.frame) \(hex(g.R.x)) \(String(h, radix: 16))"
    }

    public static func rival(stage i: Int) -> String {
        let rv = Stages.sections[i].rival!
        let g = Game(.stage(i)), bot = Bot(rival: rv)
        var h: UInt32 = 2166136261
        while g.over == nil && g.frame < 7200 { g.step(bot.frame(g)); h = H(h, g.R.x); h = H(h, g.R.y) }
        return "\(g.over?.win == true ? "win" : "lose") \(g.frame) \(hex(g.R.x)) \(String(h, radix: 16))"
    }
}
