// The runner simulation: a line-for-line port of addSeg / newGame / step and helpers in prototype/engine.js.
// One call of `step` = one fixed 1/60 s tick. Same inputs give the same bits as the JS engine.

public final class Chain { public var h = 0.0 }

public final class Seg {
    public var ax: Double, ay: Double, bx: Double, by: Double, a: Double, born: Double, fade: Double
    public var chain: Chain? = nil
    public var dir: Double? = nil
    public var dead = false
    init(ax: Double, ay: Double, bx: Double, by: Double, a: Double, born: Double, fade: Double) {
        self.ax = ax; self.ay = ay; self.bx = bx; self.by = by; self.a = a; self.born = born; self.fade = fade
    }
    public init(line ax: Double, _ ay: Double, _ bx: Double, _ by: Double, born: Double) {
        self.ax = ax; self.ay = ay; self.bx = bx; self.by = by; self.a = 0; self.born = born; self.fade = 0
    }
}

public struct Runner {
    public var x: Double, y: Double, vx = 0.0, vy = 0.0, sp: Double
    public var seg: Seg? = nil
    public var ph = 0.0, air = 0.0, blocked = 0.0, a = 0.0
    public init(x: Double, y: Double, sp: Double) { self.x = x; self.y = y; self.sp = sp }
}

public enum Death: String {
    case wall, ceiling, pit, abyss, spike, fall, rival, timeout
}

public struct Over {
    public var win: Bool, why: Death?, x: Double, zone: Int, t: Double
    public init(win: Bool, why: Death?, x: Double, zone: Int, t: Double) {
        self.win = win; self.why = why; self.x = x; self.zone = zone; self.t = t
    }
}

public enum GameEvent {
    case form(zone: Int, t: Double)
    case inkout(t: Double)
    case coin(index: Int, t: Double)
}

public final class Game {
    public let cfg: GameConfig
    public let c: Course
    public var segs: [Seg] = []
    public var t = 0.0
    public var frame = 0
    public var ink: Double
    public var inkUsed = 0.0
    public var last: Pt? = nil
    public var over: Over? = nil
    public let startZone: Int
    public var zone: Int
    public var inkLock = 0.0
    public var events: [GameEvent] = []
    public var coinsTaken = Set<Int>()
    public var R: Runner
    public var prevSeg: Seg? = nil

    public static let HIT = 12.0, BODY = 22.0

    public init(_ cfg: GameConfig, zone: Int = 0) {
        self.cfg = cfg
        let c = cfg.course ?? Builder.buildCourse(cfg)
        self.c = c
        let cp = c.cps[zone]
        startZone = zone
        self.zone = zone
        ink = cfg.inkMax * c.secs[zone].inkMul
        R = Runner(x: zone != 0 ? cp.x + 40 : cp.x - 260, y: cp.y, sp: c.secs[zone].minS)
        addSeg(R.x - 400, cp.y, R.x + 140, cp.y)
        segs[0].fade = 0
        R.seg = segs[0]
        prevSeg = nil
    }

    // ---- lookups (also used by the bots and the renderer) ----
    public func zoneAt(_ x: Double) -> Int {
        let s = c.secs
        var lo = 0, hi = s.count - 1
        while lo < hi { let m = (lo + hi + 1) >> 1; if s[m].x0 <= x { lo = m } else { hi = m - 1 } }
        return lo
    }
    public func pitAt(_ x: Double) -> Pit? {
        for p in c.pits where x >= p.x0 && x <= p.x1 { return p }
        return nil
    }
    /// narrow-tunnel stages: ceiling and floor close in, easing in over the first stretch of the section
    public func tightAt(_ x: Double) -> Double {
        let z = zoneAt(x), f = c.secs[z]
        if !f.tight { return 0 }
        if z > 0 && c.secs[z - 1].tight { return 1 }
        return JS.clamp((x - f.x0) / 420, 0, 1)
    }
    @inline(__always) public func abyssAt(_ x: Double) -> Double {
        let i = (x - c.abyssX0) / c.abyssStep
        let i0 = Int(JS.clamp(i.rounded(.down), 0, Double(c.abyss.count - 1)))
        let i1 = min(i0 + 1, c.abyss.count - 1)
        let t = JS.clamp(i - Double(i0), 0, 1)
        return JS.lerp(c.abyss[i0], c.abyss[i1], t)
    }
    public func floorAt(_ x: Double) -> Double {
        if let p = pitAt(x) { return p.y + p.dp }
        return abyssAt(x) + JS.lerp(cfg.abyss, 270, tightAt(x))
    }
    /// y above which the runner's head hits the spiked ceiling
    public func ceilAt(_ x: Double) -> Double {
        return abyssAt(x) - JS.lerp(cfg.ceil, 230, tightAt(x))
    }
    /// moving spikes bob up and down; each column moves together
    public func spikeY(_ s: Spike, _ t: Double) -> Double {
        let f = c.secs[zoneAt(s.x)]
        return f.move ? s.y + DMath.sin(t * 1.3 + s.x * 0.013) * 45 : s.y
    }
    public static func guideAt(_ G: [Pt], _ x: Double) -> Double {
        if x <= G[0].x { return G[0].y }
        for i in 1..<G.count where x <= G[i].x {
            let p = G[i - 1], q = G[i]
            return p.y + (q.y - p.y) * ((x - p.x) / JS.or(q.x - p.x, 1))
        }
        return G[G.count - 1].y
    }
    @inline(__always) public static func yAt(_ s: Seg, _ x: Double) -> Double {
        s.ay + (s.by - s.ay) * ((x - s.ax) / JS.or(s.bx - s.ax, 1))
    }
    public var formIndex: Int { max(zoneAt(R.x), startZone) }
    public var section: Section { c.secs[formIndex] }
    public func inkCap() -> Double { cfg.inkMax * c.secs[formIndex].inkMul }
    /// how far ahead the pen may draw: at least ~1 second of travel
    public func reach() -> Double { JS.or(c.secs[formIndex].reach, cfg.reach) }
    public func penAllowed(_ x: Double) -> Bool { x >= R.x - 40 && x <= R.x + reach() && pitAt(x) == nil }

    @discardableResult
    func addSeg(_ x1i: Double, _ y1i: Double, _ x2i: Double, _ y2i: Double) -> Seg {
        var x1 = x1i, y1 = y1i, x2 = x2i, y2 = y2i
        let dy = y2 - y1, dir = JS.sign(dy)
        if x2 < x1 { swap(&x1, &x2); swap(&y1, &y2) }
        let a = DMath.atan2(y2 - y1, JS.or(x2 - x1, 1e-6)), f = c.secs[zoneAt(x1)]
        let s = Seg(ax: x1, ay: y1, bx: x2, by: y2, a: a, born: t, fade: f.fade)
        // a wall = a run of steep pieces going the same vertical way, at least WALL_H tall
        if Swift.abs(a) > 1.1 {
            let p = prevSeg
            if let p = p, let pc = p.chain, p.dir == dir { s.chain = pc } else { s.chain = Chain() }
            s.chain!.h += Swift.abs(dy)
            s.dir = dir
        }
        prevSeg = s
        segs.append(s)
        return s
    }

    // a line is a wall when it climbs too steeply or is nearly vertical; any downhill can be ridden
    @inline(__always) static func isWall(_ s: Seg, _ steep: Double) -> Bool { s.a < -steep || Swift.abs(s.a) > 1.48 }

    func groundAt(_ x: Double, _ yRef: Double, _ up: Double, _ down: Double, _ steep: Double) -> (y: Double, s: Seg)? {
        var best: (y: Double, s: Seg)? = nil
        for s in segs {
            if Game.isWall(s, steep) || x < s.ax || x > s.bx { continue }
            let y = Game.yAt(s, x)
            if y >= yRef - up && y <= yRef + down && (best == nil || y < best!.y) { best = (y, s) }
        }
        return best
    }
    // any drawn line that crosses the body (above the step-up window) blocks it, whatever its angle
    func wallHit(_ ox: Double, _ nx: Double, _ y: Double, _ stepUp: Double, _ steep: Double, _ air: Bool) -> Double? {
        let top = y - 50
        var hit: Double? = nil
        for s in segs {
            if s.bx < ox + 5 || s.ax > nx + 7 { continue }
            let wall = Game.isWall(s, steep)
            if air && !wall { continue }
            // gentle bumps are climbed up to stepUp; a real wall only needs to be above the ankle
            let bot = y - (wall && !air ? 12 : stepUp) - 2
            if bot <= top { continue }
            let sy0 = Swift.min(s.ay, s.by), sy1 = Swift.max(s.ay, s.by)
            let lo = JS.max(sy0, top), hi = JS.min(sy1, bot)
            if lo > hi { continue }
            if wall && !air && (s.chain == nil || s.chain!.h < 24) { continue }   // tiny jitters in a stroke are not walls
            var xm: Double
            if Swift.abs(s.by - s.ay) < 1e-6 { xm = s.ax } else {
                let xAtY = { (yy: Double) in s.ax + (s.bx - s.ax) * ((yy - s.ay) / (s.by - s.ay)) }
                xm = JS.min(xAtY(lo), xAtY(hi))
            }
            if xm > ox + 6 - 0.01 && xm <= nx + 6 && (hit == nil || xm < hit!) { hit = xm }
        }
        return hit
    }

    // pogo bounces off the line: downhill = long, low and fast; uphill = high and slow
    func hop(_ f: Section, _ a: Double) {
        let h = f.hop!
        let V0 = DMath.hypot(h.vx, h.vy)
        let phi = JS.clamp(DMath.atan2(h.vx, h.vy) + a * 0.9, 0.14, 1.22)
        let V = V0 * (1 + 0.25 * DMath.sin(a)) * (f.ice ? 1.15 : 1)
        R.vx = V * DMath.sin(phi); R.vy = -V * DMath.cos(phi); R.seg = nil; R.air = 0; R.sp = R.vx
    }

    func end(_ win: Bool, _ why: Death?) {
        over = Over(win: win, why: why, x: R.x, zone: formIndex, t: t)
    }

    /// One tick. `pen` is the finger in world coordinates (nil = not touching). Returns whether the pen may draw there.
    @discardableResult
    public func step(_ pen: Pt?) -> Bool {
        if over != nil { return false }
        let fi = formIndex, f = c.secs[fi]
        var penOk = false
        if fi != zone {
            zone = fi
            if cfg.refill { ink = cfg.inkMax * f.inkMul }
            events.append(.form(zone: fi, t: t))
        }
        if inkLock > 0 { inkLock -= 1 }
        if let pen = pen {
            let ok = penAllowed(pen.x) && ink > 0 && inkLock == 0
            penOk = ok
            if !ok { last = nil; prevSeg = nil }
            else if last == nil { last = pen; prevSeg = nil }
            else {
                let l = last!
                let d = DMath.hypot(pen.x - l.x, pen.y - l.y)
                if d >= 6 {
                    if ink >= d { addSeg(l.x, l.y, pen.x, pen.y); ink -= d; inkUsed += d; last = pen }
                    else if ink >= 3 {
                        let tt = ink / d, ex = l.x + (pen.x - l.x) * tt, ey = l.y + (pen.y - l.y) * tt
                        addSeg(l.x, l.y, ex, ey); inkUsed += ink; ink = 0; last = Pt(x: ex, y: ey)
                        if cfg.inkCool > 0 { inkLock = JS.round(cfg.inkCool * 60); events.append(.inkout(t: t)) }
                    }
                }
            }
        } else { last = nil; prevSeg = nil }
        if frame % 3 == 0 {
            var rm = false
            for s in segs where s.fade != 0 && t - s.born > s.fade { s.dead = true; rm = true }
            if rm {
                segs = segs.filter { !$0.dead }
                if let rs = R.seg, rs.dead {
                    R.seg = nil; R.vx = R.sp * DMath.cos(R.a); R.vy = R.sp * DMath.sin(R.a); R.air = 0
                }
            }
        }
        let tz = JS.clamp((R.x - f.x0) / f.len, 0, 1), minS = JS.lerp(f.minS, f.minS2, tz), px = R.x
        if let rs = R.seg, f.hop != nil { hop(f, rs.a) }
        if let rs = R.seg {
            let a = rs.a
            R.a = a
            // ice: no grip at all - slopes change speed hard and the speed stays; normal lines grip and settle back to cruising speed
            if f.ice {
                R.sp += f.g * DMath.sin(a) * JS.max(f.acc, 0.7) * 2.4
                R.sp = JS.clamp(R.sp, minS * 0.45, f.maxS * 1.5)
            } else {
                R.sp += f.g * DMath.sin(a) * f.acc
                R.sp -= (R.sp - minS) * 0.012
                R.sp = JS.clamp(R.sp, minS, f.maxS)
            }
            let nx = R.x + R.sp * DMath.cos(a), ny = R.y + R.sp * DMath.sin(a)
            let su = 28 + R.sp * 0.6   // bumps up to about waist height are simply climbed
            if let w = wallHit(R.x, nx, R.y, su, f.steep, false) {
                R.x = JS.max(R.x, w - 7); end(false, .wall); return penOk
            } else if let gr = groundAt(nx, ny, su, 6 + R.sp * 0.6, f.steep) {
                R.x = nx; R.y = gr.y; R.seg = gr.s
            } else {
                R.vx = R.sp * DMath.cos(a); R.vy = R.sp * DMath.sin(a); R.x = nx; R.y = ny; R.seg = nil; R.air = 0
            }
            R.ph += R.sp * 0.11
        } else {
            R.vy = JS.min(22, R.vy + f.g)
            if f.hop == nil && R.vx < minS * 0.5 { R.vx += 0.15 }
            let ox = R.x, oy = R.y, nx = R.x + R.vx
            if let w = wallHit(ox, nx, oy, R.vy > 0 ? 26 + R.vy : 14, f.steep, true) {
                R.x = JS.max(ox, w - 7); end(false, .wall); return penOk
            }
            R.x = nx; R.y += R.vy; R.air += 1; R.ph += 0.05
            var land: (y: Double, s: Seg)? = nil
            for s in segs {
                if Game.isWall(s, f.steep) || s.bx < ox || s.ax > R.x { continue }
                let xc = JS.clamp(R.x, s.ax, s.bx), xp = JS.clamp(ox, s.ax, s.bx)
                let yn = Game.yAt(s, xc), yp = Game.yAt(s, xp)
                if oy <= yp + (R.vy >= 0 ? 12 : 2) && R.y >= yn && (land == nil || yn < land!.y) { land = (yn, s) }
            }
            if let l = land {
                let a = l.s.a
                R.seg = l.s; R.y = l.y; R.a = a
                R.sp = JS.clamp(R.vx * DMath.cos(a) + R.vy * DMath.sin(a), minS, f.maxS)
            }
            if R.air > 360 { end(false, .fall); return penOk }
        }
        if R.y - 50 < ceilAt(R.x) { end(false, .ceiling); return penOk }
        if R.y > floorAt(R.x) { end(false, pitAt(R.x) != nil ? .pit : .abyss); return penOk }
        let cap = cfg.inkMax * f.inkMul
        ink = JS.min(cap, ink + JS.max(0, R.x - px) * f.regen * cfg.regenMul)
        let cx = R.x, cy = R.y - Game.BODY, sp = c.spikes
        var lo = 0, hi = sp.count
        while lo < hi { let m = (lo + hi) >> 1; if sp[m].x < cx - 40 { lo = m + 1 } else { hi = m } }
        var i = lo
        while i < sp.count && sp[i].x <= cx + 40 {
            let s = sp[i]
            if DMath.hypot(s.x - cx, spikeY(s, t) - cy) < s.r + Game.HIT { end(false, .spike); return penOk }
            i += 1
        }
        let cs = c.coins
        for (ci, cn) in cs.enumerated() where !coinsTaken.contains(ci) {
            if Swift.abs(cn.x - cx) < 34 && DMath.hypot(cn.x - cx, cn.y - cy) < 34 {
                coinsTaken.insert(ci); inkLock = 0; ink = cap; events.append(.coin(index: ci, t: t))
            }
        }
        if frame % 30 == 0 { let rs = R.seg; segs = segs.filter { $0.bx > R.x - 1100 || $0 === rs } }
        t += 1.0 / 60
        frame += 1
        if R.x >= c.goal { end(true, nil) }
        return penOk
    }

    /// Back on the road a little before where it went wrong, on a short starter line (revive / multiplayer respawn).
    /// `back`: how far before the spot; `clear`: free road ahead of the restart with no spike;
    /// `pitRunUp` / `bigPitRunUp`: road before a pit to pick up speed again (100人バトル asks for more room everywhere)
    public func respawn(back: Double = 110, clear: Double = 150, pitRunUp: Double = 330, bigPitRunUp: Double = 330) {
        let f = c.secs[formIndex]
        var x = JS.max(c.cps[0].x + 60, (over?.x ?? R.x) - back)
        for _ in 0..<50 {
            if let p = c.pits.first(where: { x + 200 > $0.x0 && x - 80 < $0.x1 }) { x = p.x0 - (p.big ? bigPitRunUp : pitRunUp); continue }
            if c.spikes.contains(where: { $0.x > x - 80 && $0.x < x + clear }) { x -= 30; continue }
            break
        }
        x = JS.max(c.cps[0].x - 200, x)
        let y = Game.guideAt(c.guide, x)
        let sg = Seg(line: x - 60, y, x + 120, y, born: t)
        over = nil
        // the lines that led to the death are wiped from the restart spot on, so the run is never stuck on them
        segs = segs.filter { JS.max($0.ax, $0.bx) < x - 60 }
        segs.append(sg)
        let ph = R.ph
        R = Runner(x: x, y: y, sp: f.minS)
        R.seg = sg; R.ph = ph
        ink = inkCap(); inkLock = 0; last = nil; prevSeg = nil
    }
}
