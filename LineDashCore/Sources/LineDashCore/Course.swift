// Course generation: a line-for-line port of FORMS / GIMMICKS / courseSpec / makeSec / buildCourse in prototype/engine.js.
// Every arithmetic expression keeps the JS evaluation order, so the generated course is bit-identical.
// (The prototype's unused "water / swim" pieces are left out: no stage uses them.)

public struct Form {
    public let id: String, minS: Double, minS2: Double, maxS: Double, g: Double, steep: Double, acc: Double
    public let hop: (vx: Double, vy: Double)?
}

public enum Forms {
    public static let all: [String: Form] = [
        "walk": Form(id: "walk", minS: 3.0, minS2: 3.8, maxS: 10, g: 0.5, steep: 1.25, acc: 0.85, hop: nil),
        "run": Form(id: "run", minS: 4.8, minS2: 6.2, maxS: 13, g: 0.5, steep: 1.25, acc: 0.85, hop: nil),
        "pogo": Form(id: "pogo", minS: 3, minS2: 3, maxS: 9, g: 0.5, steep: 1.25, acc: 0, hop: (5, 8.6)),
        "bike": Form(id: "bike", minS: 6.5, minS2: 7.5, maxS: 16, g: 0.55, steep: 1.25, acc: 0.6, hop: nil),
        "car": Form(id: "car", minS: 8.5, minS2: 9.5, maxS: 19, g: 0.65, steep: 1.25, acc: 0.8, hop: nil),
    ]
    static let len: [String: Double] = ["walk": 1500, "run": 2000, "pogo": 1800, "bike": 2600, "car": 3200]
    static let pitW: [String: [Double]] = ["walk": [80], "run": [95], "pogo": [90, 320], "bike": [130], "car": [200, 320]]
    static let big: [String: Double] = ["walk": 1.3, "run": 1.55, "pogo": 1.4, "bike": 1.6, "car": 1.4]
    static let v: [String: Double] = ["walk": 3.4, "run": 5.5, "pogo": 5, "bike": 7, "car": 9]
    static let planSteep: [String: Double] = ["walk": 1.25, "run": 1.15, "pogo": 1.15, "bike": 1.05, "car": 0.95]
}

/// The ten course gimmicks (ids as in the prototype).
public enum Gimmick: String, CaseIterable {
    case fade, dark, lowg, ice, move, jump, ink, heavy, tight, accel
    static let lowgMul = 0.45, heavyMul = 1.6, inkMul = 0.75, accelMul = 1.7
}

public struct Rival: Equatable {
    public let k: String, s: Double, t: Double, slow: Double?
}

public struct Diff {
    public var sp: [Double], gate: Double, gap: [Double], coin: Double
}

public struct PitSpec {
    public var fr: Double, w: Double, dp: Double?, big: Bool
}

public struct CourseSpec {
    public var form: String, gim: String?, len: Double, regen: Double, diff: Diff, pits: [PitSpec]
    public var no: Int = 0, key: Int? = nil, rival: Rival? = nil, ex: Bool = false
    func has(_ g: Gimmick) -> Bool { gim?.split(separator: "+").contains(Substring(g.rawValue)) ?? false }
}

/// A course section = form x gimmicks, with everything the engine and bots read (makeSec).
public struct Section {
    public var id: String, gim: String?
    public var minS: Double, minS2: Double, maxS: Double, g: Double, steep: Double, acc: Double
    public var hop: (vx: Double, vy: Double)?
    public var ice = false, move = false, jump = false, tight = false
    public var fade = 0.0, dark = 0.0, inkMul = 1.0, gMul = 1.0
    public var planSteep: Double, reach: Double, speed: Double
    public var len: Double, regen: Double, diff: Diff, pits: [PitSpec]
    public var x0 = 0.0
    public var no = 0, key = 0, rival: Rival? = nil, ex = false
    public var gimmicks: [Gimmick] { (gim ?? "").split(separator: "+").compactMap { Gimmick(rawValue: String($0)) } }
}

public enum Stages {
    public static func tierOf(_ i: Int) -> Int { i < 30 ? i / 3 : 6 + (i - 30) / 6 }

    public static func courseSpec(_ form: String, _ gim: String?, _ tier: Int, _ ease: Double) -> CourseSpec {
        let t = Double(tier), e = ease
        let T = t < 1 ? 11.0 : 14 + t
        let len = JS.round(Forms.v[form]! * 60 * T / 20) * 20
        var diff = Diff(
            sp: [JS.max(125, 215 - 10 * t) * (1 + 0.08 * e), JS.max(105, 175 - 8 * t) * (1 + 0.08 * e)],
            gate: t < 1 ? 0 : JS.min(0.85, JS.min(0.8, 0.12 + 0.085 * t) * (1 - 0.06 * e)),
            gap: [JS.max(120, JS.max(150, 215 - 8 * t) * (1 + 0.06 * e)), JS.max(118, JS.max(132, 190 - 7 * t) * (1 + 0.06 * e))],
            coin: JS.max(0.3, 0.42 - 0.012 * t))
        let pw = Forms.pitW[form]!
        let k = JS.max(0.65, JS.min(1.15, 1 - 0.05 * e))
        let w = pw[0] * (1 + 0.015 * t) * k * (t < 2 ? 0.75 : t < 3 ? 0.9 : 1)
        let n: Int = (t < 1 || (form == "walk" && t < 3)) ? 0 : (t < 3 ? 1 : Int(JS.max(1, JS.round(T / 7.5))))
        var pits: [PitSpec] = []
        for i in 0..<n {
            let di = Double(i), dn = Double(n)
            pits.append(PitSpec(fr: (di + 0.75) / (dn + 0.45), w: w * (1 + 0.05 * di), dp: pw.count > 1 ? pw[1] : nil, big: false))
        }
        var spec = CourseSpec(form: form, gim: gim, len: len, regen: 0, diff: diff, pits: [])
        if spec.has(.heavy) { pits = pits.map { PitSpec(fr: $0.fr, w: $0.w * 0.7, dp: $0.dp, big: false) } }
        if spec.has(.jump) {
            pits = pits.enumerated().map { i, p in
                PitSpec(fr: p.fr, w: pw[0] * (1 + (Forms.big[form]! - 1) * k) * (1 + 0.04 * Double(i)), dp: 340, big: true)
            }
            diff.gate *= 0.5
        }
        if form == "pogo" {
            let H = 74 / (spec.has(.lowg) ? Gimmick.lowgMul : spec.has(.heavy) ? Gimmick.heavyMul : 1)
            let m = JS.min(330, 165 + H * 0.75)
            diff.gap = diff.gap.map { JS.max($0, m) }
            diff.sp = diff.sp.map { $0 * 1.25 }
            diff.gate *= 0.6
        }
        let cap = 1000 * (spec.has(.ink) ? Gimmick.inkMul : 1), D = 5.5 * Forms.v[form]! * 60
        let regen = (t < 1 || form == "pogo") ? 0.85 : JS.min(0.85, JS.max(0.3, 1.22 - cap / D))
        if spec.has(.ink) { diff.coin = JS.min(0.7, diff.coin + 0.2) }
        spec.regen = regen; spec.diff = diff; spec.pits = pits
        return spec
    }

    static func legacyKey(_ st: Int) -> Int {
        st >= StageData.coursePlan.count ? st - StageData.coursePlan.count + 30 : (st >= 30 ? st + 100 : st)
    }

    /// All 80 stages in play order: 60 normal, then 20 EX.
    public static let courses: [CourseSpec] = {
        var out: [CourseSpec] = []
        for (i, o) in StageData.orderMain.enumerated() {
            let p = StageData.coursePlan[o]
            var s = courseSpec(p.0, p.1, tierOf(o), StageData.ease[o])
            s.no = i + 1; s.key = legacyKey(o)
            out.append(s)
        }
        let normal = out.count
        for (i, o) in StageData.orderEx.enumerated() {
            let p = StageData.exPlan[o], x = StageData.ex[o]
            var s = courseSpec(p.0, p.1, 10, x.ease)
            s.no = normal + i + 1; s.key = legacyKey(normal + o); s.rival = p.2 ? x.rival : nil; s.ex = true
            out.append(s)
        }
        return out
    }()
    public static let normalCount = StageData.coursePlan.count
    public static var allCount: Int { courses.count }
    public static let sections: [Section] = courses.map { makeSec($0) }

    public static func makeSec(_ spec: CourseSpec) -> Section {
        let f0 = Forms.all[spec.form]!
        let gims = (spec.gim ?? "").split(separator: "+").compactMap { Gimmick(rawValue: String($0)) }
        let has = { (g: Gimmick) in gims.contains(g) }
        let gMulRaw: Double? = gims.reduce(nil) { acc, g in g == .lowg ? Gimmick.lowgMul : g == .heavy ? Gimmick.heavyMul : acc }
        let accel = has(.accel)
        let minS2 = (accel && f0.hop == nil) ? f0.minS * Gimmick.accelMul : f0.minS2
        let v = f0.hop != nil ? 5 : (f0.minS + minS2) / 2
        var s = Section(id: spec.form, gim: spec.gim, minS: f0.minS, minS2: minS2, maxS: f0.maxS,
                        g: f0.g * (gMulRaw ?? 1), steep: f0.steep, acc: f0.acc, hop: f0.hop,
                        planSteep: Forms.planSteep[spec.form]!,
                        reach: 522 / JS.max(0.76, JS.min(1, 1 - (v - 4) * 0.048)), speed: v,
                        len: spec.len, regen: spec.regen, diff: spec.diff, pits: spec.pits)
        s.ice = has(.ice); s.move = has(.move); s.jump = has(.jump); s.tight = has(.tight)
        s.fade = has(.fade) ? JS.max(1.1, JS.min(2.4, 10 / v)) : 0
        s.dark = has(.dark) ? 160 + 28 * v : 0
        s.inkMul = has(.ink) ? Gimmick.inkMul : 1
        s.gMul = gMulRaw ?? 1
        s.no = spec.no; s.key = spec.key ?? 0; s.rival = spec.rival; s.ex = spec.ex
        return s
    }
}

public struct Spike { public var x: Double, y: Double, r: Double }
public struct Pt { public var x: Double, y: Double; public init(x: Double, y: Double) { self.x = x; self.y = y } }
public struct Pit { public var x0: Double, x1: Double, y: Double, dp: Double, big: Bool }

public final class Course {
    public var secs: [Section]
    public var goal: Double, end: Double
    public var spikes: [Spike], coins: [Pt], cps: [Pt], pits: [Pit], guide: [Pt], abyss: [Double]
    public let abyssStep = 40.0, abyssX0 = -600.0
    init(secs: [Section], goal: Double, end: Double, spikes: [Spike], coins: [Pt], cps: [Pt], pits: [Pit], guide: [Pt], abyss: [Double]) {
        self.secs = secs; self.goal = goal; self.end = end; self.spikes = spikes; self.coins = coins
        self.cps = cps; self.pits = pits; self.guide = guide; self.abyss = abyss
    }
}

public struct GameConfig {
    public var seed = 7.0, inkMax = 1000.0, inkCool = 0.5, reach = 400.0, refill = true, regenMul = 1.0, diffMul = 1.0
    public var abyss = 520.0, ceil = 420.0, pitDepth = 170.0, endless = false, stage = 0, pitMul = 1.0
    public var course: Course? = nil, courseSpec: CourseSpec? = nil
    public init() {}
    public static func stage(_ n: Int) -> GameConfig { var c = GameConfig(); c.stage = n; return c }
    public static func endless(seed: Double) -> GameConfig { var c = GameConfig(); c.endless = true; c.seed = seed; return c }
}

public enum Builder {
    static let SPR = 22.0

    // story = the one stage; endless = stage order once, then shuffled & harder
    static func sectionList(_ cfg: GameConfig, _ r: RNG) -> [Section] {
        var out: [Section] = []
        var x = 0.0
        func push(_ sp: CourseSpec) { var s = Stages.makeSec(sp); s.x0 = x; out.append(s); x += s.len }
        let courses = Stages.courses, NORMAL = Stages.normalCount
        if cfg.endless {
            var pf: String? = nil
            for k in 0..<100 {
                var i = k
                if k > 1 {
                    for _ in 0..<5 {
                        if k < NORMAL {
                            i = Int(JS.max(0, JS.min(Double(NORMAL - 1), JS.round(Double(k) * 0.9 + (r.next() - 0.35) * 7))))
                        } else {
                            i = NORMAL - 20 + Int((r.next() * 20).rounded(.down))
                        }
                        if courses[i].form != pf { break }
                    }
                }
                pf = courses[i].form
                var sp = courses[i]
                sp.len = JS.round(sp.len * 0.5 / 20) * 20
                push(sp)
            }
        } else {
            push(cfg.courseSpec ?? courses[max(0, min(courses.count - 1, cfg.stage))])
        }
        return out
    }

    public static func buildCourse(_ cfg: GameConfig) -> Course {
        let st = cfg.stage
        let sp0: CourseSpec? = cfg.courseSpec ?? (cfg.endless || st < 0 || st >= Stages.courses.count ? nil : Stages.courses[st])
        let key = sp0?.key ?? Stages.legacyKey(st)   // JS: sp0&&sp0.key!=null ? sp0.key : legacyKey(st)
        let r = RNG(cfg.seed + Double(key) * 7919)
        var spikes: [Spike] = [], coins: [Pt] = [], cps: [Pt] = [], pits: [Pit] = [], guide: [Pt] = []
        var gy = 0.0
        let secs = sectionList(cfg, RNG(cfg.seed * 31 + 5))
        let last = secs[secs.count - 1]
        let end = last.x0 + last.len
        let goal = cfg.endless ? Double.infinity : end
        func gate(_ x: Double, _ cy: Double, _ gap: Double, _ top: Double, _ bot: Double) {
            var y = cy - gap / 2
            while y >= top { spikes.append(Spike(x: x, y: y, r: SPR)); y -= 40 }
            y = cy + gap / 2
            while y <= bot { spikes.append(Spike(x: x, y: y, r: SPR)); y += 40 }
        }
        guide.append(Pt(x: -600, y: 0))
        for z in 0..<secs.count {
            let f = secs[z], d = f.diff, x0 = f.x0, x1 = x0 + f.len
            cps.append(Pt(x: x0, y: gy)); guide.append(Pt(x: x0, y: gy))
            let ms = DMath.tan(f.planSteep) * (f.tight ? 0.15 : 0.3)
            struct PP { var at: Double, w: Double, dp: Double, big: Bool, done: Bool }
            var pp = f.pits.map { PP(at: x0 + f.len * $0.fr, w: $0.w * JS.or(cfg.pitMul, 1), dp: $0.dp ?? cfg.pitDepth, big: $0.big, done: false) }
            let fv = f.hop != nil ? 5 : (f.minS + f.minS2) / 2
            var x = x0 + (z == 0 ? 520 : JS.max(420, 100 * fv))
            var lastCoin = x0
            let vv = fv * 60, COIN_MIN = 3.2 * vv, COIN_MAX = 5.5 * vv   // one bottle every 3-5.5 seconds of travel
            var slot = 0
            while x < x1 - 150 {
                let t = (x - x0) / f.len, sp = JS.lerp(d.sp[0], d.sp[1], t) / cfg.diffMul
                if let pi = pp.firstIndex(where: { !$0.done && x >= $0.at - sp * 0.6 }) {
                    pp[pi].done = true
                    let pit = pp[pi], px = JS.max(x, pit.at)
                    // no obstacle slots exist around a pit, so make sure a bottle sits at the start of the run-up when one is due
                    if px - lastCoin > COIN_MIN * 0.6 {
                        let bx = px - (pit.big ? 600 : 230)
                        if bx > lastCoin + 200 { coins.append(Pt(x: bx, y: gy)); lastCoin = bx }
                    }
                    pits.append(Pit(x0: px, x1: px + pit.w, y: gy, dp: pit.dp, big: pit.big))
                    guide.append(Pt(x: px, y: gy)); gy += 30; guide.append(Pt(x: px + pit.w, y: gy))
                    x = px + pit.w + 260 + 28 * (f.minS + f.minS2) / 2
                    continue
                }
                if let np = pp.first(where: { !$0.done }), x > np.at - (np.big ? 600 : 230) { x = np.at; continue }
                gy += JS.clamp((r.next() - 0.42) * sp * ms * 1.4, -sp * ms, sp * ms)
                gy = JS.clamp(gy, -900, 2000)
                guide.append(Pt(x: x, y: gy))
                let u0 = r.next(), nth = slot
                slot += 1
                let u = z > 0 && nth < 3 ? 1 : u0
                let since = x - lastCoin, canCoin = since >= COIN_MIN, mustCoin = since >= COIN_MAX
                let v2 = r.next(), v3 = r.next(), v4 = r.next()
                if u < d.gate {
                    let gp = JS.lerp(d.gap[0], d.gap[1], t)
                    gate(x, gy, gp, gy - 700, gy + 760)
                    if mustCoin { coins.append(Pt(x: x, y: gy)); lastCoin = x }
                } else if u < d.gate + (1 - d.gate) * (1 - d.coin) && !mustCoin {
                    spikes.append(Spike(x: x, y: gy, r: SPR))
                    if v2 < 0.5 && canCoin { coins.append(Pt(x: x + (v3 - 0.5) * 50, y: gy + (v4 < 0.5 ? -110 : 115))); lastCoin = x }
                } else if canCoin || (z > 0 && nth == 0) {
                    coins.append(Pt(x: x, y: gy)); lastCoin = x
                } else {
                    spikes.append(Spike(x: x, y: gy, r: SPR))
                }
                x += JS.max(sp, 27 * fv) * (0.85 + r.next() * 0.3)   // never less than ~0.45s of travel between obstacles
            }
        }
        guide.append(Pt(x: end + 600, y: gy))
        JS.stableSort(&spikes) { $0.x }
        JS.stableSort(&guide) { $0.x }
        let step = 40.0
        var abyss: [Double] = []
        var gi = 0
        func gAt(_ x: Double) -> Double {
            while gi < guide.count - 2 && guide[gi + 1].x < x { gi += 1 }
            let p = guide[gi], q = guide[gi + 1]
            if x <= p.x { return p.y }
            return p.y + (q.y - p.y) * JS.clamp((x - p.x) / JS.or(q.x - p.x, 1), 0, 1)
        }
        var raw: [Double] = []
        var xx = -600 - 6 * step
        while xx <= end + 600 + 6 * step { raw.append(gAt(xx)); xx += step }
        if raw.count > 12 {
            for i in 6..<(raw.count - 6) {
                var s = 0.0
                for k in -6...6 { s += raw[i + k] }
                abyss.append(s / 13)
            }
        }
        return Course(secs: secs, goal: goal, end: end, spikes: spikes, coins: coins, cps: cps, pits: pits, guide: guide, abyss: abyss)
    }
}
