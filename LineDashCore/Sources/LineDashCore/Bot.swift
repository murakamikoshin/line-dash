// Human-like bots: a line-for-line port of prototype/sim.js (ARCH, plan, approach, makeBot, botFrame, run).
// Used for the red rival in race stages and for difficulty checks. Random draws happen in exactly the JS order.

public struct Arch {
    public let name: String
    let vision: Double, replan: Double, lead: Double, finger: Double, wob: Double, wobF: Double
    let liftP: Double, liftDur: (Double, Double), margin: Double, marginSd: Double, slopeUse: Double
    let inkW: Double, upW: Double, downW: Double, coinW: Double, fadeAware: Double, mistake: Double
    let gapSkill: Double, react: Double, landErr: Double
    var gapP = 0.0
    /// 100人バトル only: the height this person likes to draw at (offset from the middle of the course, + = lower)
    /// and how much they stick to it (0 = no habit, the stages and rivals)
    public var alt = 0.0, altW = 0.0
    /// …and how that height drifts along the way (amplitude, wavelength in x, phase)
    public var altAmp = 0.0, altLen = 1.0, altPh = 0.0, altAmp2 = 0.0
}

public enum Bots {
    public static let arch: [String: Arch] = {
        var a: [String: Arch] = [
            "beginner": Arch(name: "初心者", vision: 260, replan: 20, lead: 140, finger: 20, wob: 9, wobF: 0.22, liftP: 0.004, liftDur: (6, 16), margin: 6, marginSd: 10, slopeUse: 0.55, inkW: 0.2, upW: 0.3, downW: 0, coinW: 15, fadeAware: 0, mistake: 0.004, gapSkill: 0.2, react: 20, landErr: 30),
            "careful": Arch(name: "慎重派", vision: 380, replan: 10, lead: 200, finger: 28, wob: 5, wobF: 0.2, liftP: 0.001, liftDur: (4, 8), margin: 20, marginSd: 5, slopeUse: 0.45, inkW: 0.6, upW: 0.2, downW: 0, coinW: 40, fadeAware: 0.6, mistake: 0.001, gapSkill: 0.6, react: 10, landErr: 12),
            "speedy": Arch(name: "スピード狂", vision: 340, replan: 8, lead: 260, finger: 36, wob: 6, wobF: 0.3, liftP: 0.002, liftDur: (3, 8), margin: 8, marginSd: 6, slopeUse: 0.7, inkW: 0.4, upW: 1.2, downW: 0.8, coinW: 20, fadeAware: 0.5, mistake: 0.002, gapSkill: 0.9, react: 8, landErr: 15),
            "thrifty": Arch(name: "ケチ", vision: 380, replan: 10, lead: 220, finger: 30, wob: 4, wobF: 0.2, liftP: 0.001, liftDur: (3, 6), margin: 13, marginSd: 5, slopeUse: 0.5, inkW: 2.5, upW: 0.2, downW: 0, coinW: 120, fadeAware: 0.6, mistake: 0.0015, gapSkill: 0.6, react: 10, landErr: 12),
            "sloppy": Arch(name: "うねうね", vision: 320, replan: 12, lead: 170, finger: 26, wob: 12, wobF: 0.3, liftP: 0.003, liftDur: (4, 12), margin: 14, marginSd: 8, slopeUse: 0.5, inkW: 0.3, upW: 0.3, downW: 0, coinW: 30, fadeAware: 0.4, mistake: 0.002, gapSkill: 0.5, react: 12, landErr: 20),
            "expert": Arch(name: "上級者", vision: 400, replan: 6, lead: 320, finger: 42, wob: 4, wobF: 0.2, liftP: 0.0005, liftDur: (3, 5), margin: 15, marginSd: 3, slopeUse: 0.6, inkW: 0.8, upW: 0.4, downW: 0.2, coinW: 60, fadeAware: 0.7, mistake: 0.0005, gapSkill: 0.95, react: 5, landErr: 6),
        ]
        // the rival plays like a person saving ink: it lifts the pen on safe stretches and lets the runner fly a short gap
        var rv = a["expert"]!
        rv = Arch(name: "ライバル", vision: rv.vision, replan: rv.replan, lead: rv.lead, finger: rv.finger, wob: rv.wob, wobF: rv.wobF, liftP: rv.liftP, liftDur: rv.liftDur, margin: rv.margin, marginSd: rv.marginSd, slopeUse: rv.slopeUse, inkW: rv.inkW, upW: rv.upW, downW: rv.downW, coinW: rv.coinW, fadeAware: rv.fadeAware, mistake: rv.mistake, gapSkill: rv.gapSkill, react: rv.react, landErr: rv.landErr, gapP: 0.03)
        a["rival"] = rv
        return a
    }()

    /// One person of a crowd (100人バトル): the type's habits, each a little different, and a skill
    /// from clumsy (-1) to sharp (+1). Clumsy people wobble, react late and misjudge gaps; sharp ones look further ahead.
    /// Not used by the stages or the race rivals, so their results do not change.
    public static func person(_ key: String, _ r: RNG) -> Arch {
        let b = arch[key]!
        let s = r.next() * 2 - 1, bad = Swift.max(0, -s) * 0.7, good = Swift.max(0, s)
        func j() -> Double { 0.85 + r.next() * 0.3 }
        func w() -> Double { 0.6 + r.next() * 0.8 }   // habits differ more than skill
        // where this person likes to draw: some hug the bottom, some keep to the middle, some go up high, some just follow the course
        // any height from high up to the very bottom (not a few fixed lanes), and each drifts a little as they go
        let h = r.next()
        let alt = -320 + r.next() * 720
        let altW = h < 0.8 ? 0.03 + r.next() * 0.07 : 0
        // some keep roughly to their height; others roam the whole course, top to bottom and back, unevenly
        let roam = r.next() < 0.3
        let altAmp = roam ? 200 + r.next() * 180 : r.next() * 130
        let altLen = roam ? 900 + r.next() * 1500 : 1200 + r.next() * 2800, altPh = r.next() * 6.283
        let altAmp2 = altAmp * r.next() * 0.5
        var p = Arch(name: b.name,
                    vision: b.vision * (1 + 0.25 * good - 0.3 * bad) * j(), replan: b.replan,
                    lead: b.lead * (1 + 0.2 * good - 0.25 * bad) * j(),
                    finger: b.finger * (1 + 0.1 * good - 0.15 * bad) * j(),
                    wob: b.wob * (1 - 0.4 * good + 0.4 * bad) * j(), wobF: b.wobF,
                    liftP: b.liftP * (1 + 1.5 * bad) * j(), liftDur: b.liftDur,
                    margin: b.margin * j(), marginSd: b.marginSd, slopeUse: Swift.min(0.85, b.slopeUse * (0.8 + r.next() * 0.4)),
                    inkW: b.inkW * w(), upW: b.upW * w(), downW: b.downW * w() + (r.next() < 0.15 ? 0.3 : 0),
                    coinW: b.coinW * w(), fadeAware: b.fadeAware,
                    mistake: b.mistake * (1 - 0.5 * good + 1.5 * bad) * j(),
                    gapSkill: Swift.min(0.98, Swift.max(0.05, b.gapSkill * (1 + 0.15 * good - 0.5 * bad))),
                    react: b.react * (1 - 0.3 * good + 0.8 * bad) * j(),
                    landErr: b.landErr * (1 - 0.4 * good + 1 * bad) * j())
        p.alt = alt; p.altW = altW; p.altAmp = altAmp; p.altLen = altLen; p.altPh = altPh; p.altAmp2 = altAmp2
        return p
    }

    static func gauss(_ r: RNG) -> Double {
        let u = r.next()
        let a = (-2 * DMath.log(u + 1e-9)).squareRoot()
        return a * DMath.cos(2 * Double.pi * r.next())
    }

    struct Plan { var pts: [Pt] }

    static func plan(_ g: Game, _ a: Arch, _ ax: Double, _ ay: Double, _ margin: Double, _ maxX: Double, _ vision: Double) -> Plan {
        let dx = 16.0, dy = 8.0, L = 55, NL = 2 * L + 1
        let Nd = JS.max(1, JS.min((vision / dx).rounded(.up), ((maxX - ax) / dx).rounded(.down)))
        let N = Int(Nd)
        let sp = g.c.spikes, coins = g.c.coins, lowInk = g.ink < g.cfg.inkMax * 0.35
        var cost = [Double](repeating: .infinity, count: NL)
        cost[L] = 0
        var back: [[Int]] = []
        back.reserveCapacity(N)
        let clr = Game.HIT + 22 + margin
        var si = 0
        while si < sp.count && sp[si].x < ax - 60 { si += 1 }
        var cell = [Double](repeating: 0, count: NL)
        var nb = [Double](repeating: .infinity, count: NL)
        var near: [Spike] = [], nc: [Pt] = []
        for i in 1...N {
            let x = ax + Double(i) * dx, fi = max(g.zoneAt(x), g.startZone), f = g.c.secs[fi]
            let k = Int(JS.max(1, (DMath.tan(JS.or(f.planSteep, f.steep)) * a.slopeUse * dx / dy).rounded(.down)))
            let H = f.hop != nil ? f.hop!.vy * f.hop!.vy / (2 * f.g) : 0, fl = g.floorAt(x)
            let tp = g.t + (x - g.R.x) / (JS.max(2, g.R.sp * DMath.cos(g.R.a)) * 60)
            let nextPit = g.c.pits.first(where: { $0.x0 > x && $0.x0 - x < 900 })
            near.removeAll(keepingCapacity: true)
            var j = si
            while j < sp.count && sp[j].x < x + clr + 8 { if sp[j].x > x - clr - 8 { near.append(sp[j]) }; j += 1 }
            nc.removeAll(keepingCapacity: true)
            for (jj, cn) in coins.enumerated() where !g.coinsTaken.contains(jj) && Swift.abs(cn.x - x) < 20 { nc.append(cn) }
            let ceil = g.ceilAt(x)
            // settles into the habit after the start; forgets it while a pit is coming (the run-up matters more)
            let altW = nextPit != nil ? 0 : a.altW * JS.clamp((x - 500) / 900, 0, 1)
            for b in 0..<NL {
                let y = ay + Double(b - L) * dy, cy = y - Game.BODY
                var c = 0.0
                for s in near {
                    let sy = f.move ? g.spikeY(s, tp) : s.y, yy = JS.clamp(sy, cy - H, cy)
                    let d = DMath.hypot(s.x - x, sy - yy)
                    if d < clr { c += 1e6 } else if d < clr + 18 { c += 40 }
                }
                if y > fl - 60 { c += 1e6 }
                if let np = nextPit, y > np.y + 10 { c += (y - np.y - 10) * 0.6 }   // a pit is coming: get up to its level so there is room for the run-up
                if y - 50 - H < ceil + 30 { c += 1e6 }
                if altW > 0 { c += altW * Swift.abs(y - JS.clamp(g.abyssAt(x) + a.alt + a.altAmp * DMath.sin(x / a.altLen * 6.283 + a.altPh) + a.altAmp2 * DMath.sin(x / a.altLen * 17.1 + a.altPh * 1.7), ceil + 170 + H, fl - 150)) }   // a person's favourite height
                for cn in nc where DMath.hypot(cn.x - x, cn.y - cy) < 28 { c -= a.coinW * (lowInk ? 3 : 1) }
                cell[b] = c
            }
            var bk = [Int](repeating: 0, count: NL)
            for b in 0..<NL {
                var best = Double.infinity, bi = -1
                for d in -k...k {
                    let p = b - d
                    if p < 0 || p >= NL || cost[p] == .infinity { continue }
                    let vy = Double(d) * dy
                    let t = cost[p] + a.inkW * DMath.hypot(dx, vy) + (vy < 0 ? -vy * a.upW : 0) - (vy > 0 ? vy * a.downW : 0) + Double(Swift.abs(d)) * 0.5
                    if t < best { best = t; bi = p }
                }
                nb[b] = best + cell[b]; bk[b] = bi
            }
            swap(&cost, &nb)
            back.append(bk)
        }
        var b = 0, bv = Double.infinity
        for j in 0..<NL where cost[j] < bv { bv = cost[j]; b = j }
        var ys = [Int](repeating: 0, count: N + 1)
        ys[N] = b
        var i = N
        while i >= 1 { b = Swift.max(0, back[i - 1][b]); ys[i - 1] = b; i -= 1 }   // (-1 never happens: the start cell is always reachable)
        var pts = ys.enumerated().map { Pt(x: ax + Double($0.offset) * dx, y: ay + Double($0.element - L) * dy) }
        for _ in 0..<2 {
            var q = pts
            if pts.count > 2 { for i in 1..<(pts.count - 1) { q[i].y = (pts[i - 1].y + pts[i].y * 2 + pts[i + 1].y) / 4 } }
            pts = q
        }
        return Plan(pts: pts)
    }

    static func planY(_ pl: Plan, _ x: Double) -> Double {
        let p = pl.pts
        if p.isEmpty { return 0 }
        if x <= p[0].x { return p[0].y }
        for i in 1..<p.count where x <= p[i].x {
            let t = (x - p[i - 1].x) / JS.or(p[i].x - p[i - 1].x, 1)
            return p[i - 1].y + (p[i].y - p[i - 1].y) * t
        }
        return p[p.count - 1].y
    }

    static func line(_ x0: Double, _ y0: Double, _ x1: Double, _ slope: Double) -> Plan {
        var pts: [Pt] = []
        var x = x0
        while x <= x1 + 0.1 { pts.append(Pt(x: x, y: y0 + (x - x0) * slope)); x += 8 }
        if pts.count < 2 { pts.append(Pt(x: x1 + 1, y: y0)) }
        return Plan(pts: pts)
    }

    static func approach(_ g: Game, _ a: Arch, _ f: Section, _ ax: Double, _ ay: Double, _ x0: Double) -> Plan {
        if x0 - ax < 16 { return line(ax, ay, ax + 16, 0) }
        let P = g.c.pits.first(where: { $0.x0 >= x0 - 5 })
        let yt = P != nil ? P!.y + P!.dp - 150 : ay
        let steep = JS.or(f.planSteep, f.steep)
        if let P = P, P.big, f.hop == nil {   // long steep run-up, then a kicker
            let D = x0 - ax, Lr = JS.min(120, D * 0.3), xr = x0 - Lr, su = -0.62
            let yr = JS.min(ay + 1.0 * (xr - ax), yt - su * Lr + 120)
            var pts: [Pt] = []
            var x = ax
            while x <= x0 { pts.append(Pt(x: x, y: x < xr ? ay + (yr - ay) * ((x - ax) / JS.or(xr - ax, 1)) : yr + su * (x - xr))); x += 8 }
            return Plan(pts: pts)
        }
        if f.hop != nil {
            let sd = JS.min(P != nil && P!.big ? 1.1 : 0.8, DMath.tan(steep) * a.slopeUse * 0.7)
            return line(ax, ay, x0, JS.min(sd, JS.max(0, (yt - ay) / JS.or(x0 - ax, 1)) + 0.2))
        }
        let D = x0 - ax, Lr = JS.min(110, D * 0.4), ms = DMath.tan(steep) * a.slopeUse, sd = JS.min(1, ms * 0.9)
        let su = -DMath.tan(JS.min(f.steep * 0.55, 0.6))
        let xr = x0 - Lr
        var yr = JS.min(ay + sd * (xr - ax), yt - su * Lr)
        yr = JS.max(yr, ay - ms * (xr - ax))
        var pts: [Pt] = []
        var x = ax
        while x <= x0 { pts.append(Pt(x: x, y: x < xr ? ay + (yr - ay) * ((x - ax) / JS.or(xr - ax, 1)) : yr + su * (x - xr))); x += 8 }
        return Plan(pts: pts)
    }
}

public final class Bot {
    enum Mode { case fly, land, done, appr }
    let a: Arch
    let r: RNG
    var pen: Pt? = nil
    var lift = 0.0
    var plan: Bots.Plan? = nil
    var next = 0.0, t = 0.0
    let p1: Double, p2: Double
    var margin: Double
    var pit: Int? = nil
    var mode: Mode? = nil
    var seen = 0.0
    var retouch = false

    public init(_ a: Arch, _ r: RNG) {
        self.a = a; self.r = r
        p1 = r.next() * 6; p2 = r.next() * 6
        margin = a.margin
    }
    /// The red rival of a race stage: same type + seed as recorded in the stage data.
    public convenience init(rival rv: Rival) {
        self.init(Bots.arch[rv.k]!, RNG(rv.s * 7919 + Double(rv.k.count) * 31))
    }

    /// One frame of the bot's finger (nil = finger lifted). Call before Game.step with the same game.
    public func frame(_ g: Game) -> Pt? {
        let a = self.a, r = self.r, R = g.R
        let fi = max(g.zoneAt(R.x), g.startZone), f = g.c.secs[fi]
        t += 1
        let vision = f.dark != 0 ? JS.min(a.vision, f.dark + 30) : a.vision
        var lead = JS.min(JS.min(a.lead, g.reach() - 15), vision)
        if f.fade != 0 && a.fadeAware > 0 { lead = JS.min(lead, JS.max(70, R.sp * DMath.cos(R.a) * f.fade * 60 * a.fadeAware)) }
        if g.cfg.inkCool > 0 && g.ink < g.inkCap() * 0.3 { lead = JS.min(lead, 90 + R.sp * 6) }   // low on ink: draw only just ahead, waste nothing
        let tx = R.x + lead
        let Pi = g.c.pits.firstIndex(where: { $0.x1 > R.x - 5 })
        let P: Pit? = Pi != nil ? g.c.pits[Pi!] : nil
        var limitX = Double.infinity
        if let P = P, P.x0 - R.x < 700 {
            if pit != Pi { pit = Pi; mode = nil }
            if R.x < P.x0 { limitX = P.x0 - 3 }
            else if mode != .land && mode != .done {
                if mode != .fly { mode = .fly; seen = t }
                if t - seen < a.react { return nil }
                var x = R.x, y = R.y, vx = R.vx, vy = R.vy, n = 0
                while x < P.x1 + 6 && n < 400 { vy = JS.min(22, vy + f.g); x += JS.max(vx, 0.1); y += vy; n += 1 }
                let g1 = Swift.abs(Bots.gauss(r)) * a.landErr * 0.5
                let g2 = Bots.gauss(r) * a.landErr * 0.3
                let yl = y + 14 + g1 + g2
                let sl = JS.min(vy / JS.max(vx, 0.1), DMath.tan(JS.or(f.planSteep, f.steep)) * a.slopeUse)
                plan = Bots.line(P.x1 + 6, yl, P.x1 + 120, JS.max(0, sl * 0.7)); next = t + 999; mode = .land
                pen = Pt(x: P.x1 + 6, y: yl)
                return pen
            }
        }
        // (the prototype's "unstuck" branch is never reached: nothing increments R.blocked)
        if lift > 0 {
            lift -= 1
            if lift == 0, var p = pen {
                p.x = JS.min(p.x - 15 + Bots.gauss(r) * a.landErr * 0.5, limitX)
                p.y += Bots.gauss(r) * a.landErr * 0.25
                pen = p; retouch = true
            }
            return nil
        }
        if a.gapP != 0 && mode == nil && R.seg != nil && f.hop == nil && f.fade == 0 && pen != nil && g.last != nil && r.next() < a.gapP {
            let px = pen!.x
            let clear = !g.c.spikes.contains(where: { $0.x > px - 40 && $0.x < px + 330 }) && !g.c.pits.contains(where: { $0.x0 > px - 50 && $0.x0 < px + 600 })
            if clear {
                let gap = 60 + r.next() * 50, fr = gap / JS.max(3, R.sp), drop = 0.5 * f.g * fr * fr
                pen = Pt(x: px + gap + 15, y: pen!.y + drop + 8); plan = nil; lift = 2
                return nil
            }
        }
        if mode != .appr && r.next() < a.liftP { lift = JS.round(a.liftDur.0 + r.next() * (a.liftDur.1 - a.liftDur.0)); return nil }
        if pen == nil || pen!.x < R.x - 30 {
            pen = Pt(x: JS.max(R.x + 25, pen != nil ? pen!.x : -1e9), y: R.seg != nil ? R.y : R.y + JS.max(0, R.vy) * 4 + 10)
            if mode != .land { plan = nil }
        }
        if retouch { retouch = false; if mode != .land && mode != .appr { plan = nil }; return pen }
        let ax = g.last != nil ? g.last!.x : pen!.x, ay = g.last != nil ? g.last!.y : pen!.y
        if mode == .land, let pl = plan, pen!.x >= pl.pts[pl.pts.count - 1].x - 10 { mode = .done; next = 0 }
        if limitX < .infinity && mode != .appr && limitX - ax < (P != nil && P!.big ? 560 : 260) {
            mode = .appr
            plan = r.next() < a.gapSkill ? Bots.approach(g, a, f, ax, ay, limitX) : Bots.line(ax, ay, limitX, 0)
            next = t + 9999
        }
        let needPlan: Bool = {
            guard let pl = plan else { return true }
            return mode != .appr && mode != .land && (t >= next || pen!.x > pl.pts[pl.pts.count - 1].x - 20)
        }()
        if needPlan {
            margin = JS.max(0, a.margin + Bots.gauss(r) * a.marginSd)
            if r.next() < a.mistake * a.replan { margin = -10 }
            plan = Bots.plan(g, a, ax, ay, margin, limitX, vision); next = t + a.replan
        }
        let pl = plan!
        let nx = JS.min(pen!.x + JS.clamp(tx - pen!.x, 0, a.finger), limitX)
        var ny = (pl.pts.isEmpty ? pen!.y : Bots.planY(pl, nx)) + a.wob * (DMath.sin(t * a.wobF + p1) * 0.6 + DMath.sin(t * a.wobF * 2.3 + p2) * 0.4)
        let dyMax = a.finger * 1.2
        ny = JS.clamp(ny, pen!.y - dyMax, pen!.y + dyMax)
        pen = Pt(x: nx, y: ny)
        return pen
    }

    public struct Result { public let win: Bool, why: Death?, zone: Int, x: Double, t: Double, frames: Int }

    /// A full bot run (sim.js `run`).
    public static func run(_ key: String, seed: Double, cfg: GameConfig, zone: Int = 0) -> Result {
        let a = Bots.arch[key]!
        let r = RNG(seed * 7919 + Double(key.count) * 31 + Double(zone) * 101)
        let g = Game(cfg, zone: zone), bot = Bot(a, r)
        var i = 0
        while i < 60 * 300 && g.over == nil { let pen = bot.frame(g); g.step(pen); i += 1 }
        if g.over == nil { g.over = Over(win: false, why: .timeout, x: g.R.x, zone: g.zoneAt(g.R.x), t: g.t) }
        return Result(win: g.over!.win, why: g.over!.why, zone: g.over!.zone, x: g.R.x, t: g.t, frames: g.frame)
    }
}
