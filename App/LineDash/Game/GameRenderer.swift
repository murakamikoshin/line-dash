import SwiftUI
import LineDashCore

/// Draws a session into a SwiftUI Canvas. A port of render / drawWorld / drawRunner / stick / gravProp / drawInk /
/// drawDark / drawPen (src.html) and the effects layer (add.js), keeping the prototype's coordinates, colours and widths.
@MainActor
struct GameRenderer {
    let s: GameSession
    let now: TimeInterval
    var dyingStart: TimeInterval?
    struct Ghost { let x: Double, y: Double, color: UInt32, name: String, line: [Int]; var alpha = 0.5 }
    var ghosts: [Ghost]? = nil

    static let pencilHex: UInt32 = 0x24242c

    func draw(_ ctx: inout GraphicsContext, size: CGSize) {
        ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.white))
        var w = ctx
        let sh = s.shakeOffset
        w.translateBy(x: sh.width, y: sh.height)
        w.scaleBy(x: s.zoom, y: s.zoom)
        w.translateBy(x: -s.cam.x, y: -s.cam.y)
        drawWorld(&w)
        if !s.isDemo {
            drawDark(&ctx, size: size)
            drawPen(&ctx)
        }
        drawParticles(&ctx)
    }

    // MARK: world

    private func drawWorld(_ ctx: inout GraphicsContext) {
        let g = s.g, c = g.c, R = g.R
        let camX = Double(s.cam.x), camY = Double(s.cam.y), vw = s.vw, vh = s.vh
        let x0 = camX - 40, x1 = camX + vw + 40, y0 = camY, y1 = camY + vh
        // grid
        let gs = 32.0
        var grid = Path()
        var x = (camX / gs).rounded(.down) * gs
        while x < camX + vw { grid.move(to: CGPoint(x: x, y: y0)); grid.addLine(to: CGPoint(x: x, y: y1)); x += gs }
        var y = (y0 / gs).rounded(.down) * gs
        while y < y1 { grid.move(to: CGPoint(x: camX, y: y)); grid.addLine(to: CGPoint(x: camX + vw, y: y)); y += gs }
        ctx.stroke(grid, with: .color(Theme.grid), lineWidth: 1)
        let round = StrokeStyle(lineWidth: 4.5, lineCap: .round, lineJoin: .round)
        if s.isDemo {
            var p = Path()
            for sg in g.segs where !(sg.bx < x0 || sg.ax > x1) { p.move(to: CGPoint(x: sg.ax, y: sg.ay)); p.addLine(to: CGPoint(x: sg.bx, y: sg.by)) }
            ctx.stroke(p, with: .color(Theme.pencil), style: round)
            drawRunner(&ctx, g, color: s.skinHex ?? Self.pencilHex, isPlayer: true)
            return
        }
        // pits: no-draw zones
        for p in c.pits where !(p.x1 < x0 || p.x0 > x1) {
            var cl = ctx
            cl.clip(to: Path(CGRect(x: p.x0, y: y0, width: p.x1 - p.x0, height: vh)))
            var hatch = Path()
            var hx = p.x0 - vh
            while hx < p.x1 { hatch.move(to: CGPoint(x: hx, y: y1)); hatch.addLine(to: CGPoint(x: hx + vh, y: y0)); hx += 18 }
            cl.stroke(hatch, with: .color(Color(hex: 0xe3342f, alpha: 0.18)), lineWidth: 3)
            ctx.draw(Text("描けない").font(Theme.font(16)).foregroundColor(Theme.red),
                     at: CGPoint(x: (p.x0 + p.x1) / 2, y: max(y0 + 70, p.y - 120)), anchor: .bottom)
        }
        // abyss (floor of death)
        var ab = Path()
        var first = true
        x = (x0 / 16).rounded(.down) * 16
        while x <= x1 {
            let yy = g.floorAt(x) + (Int((x / 16).rounded()) % 2 != 0 ? 0 : -10)
            if first { ab.move(to: CGPoint(x: x, y: yy)); first = false } else { ab.addLine(to: CGPoint(x: x, y: yy)) }
            x += 16
        }
        ab.addLine(to: CGPoint(x: x1, y: y1 + 400)); ab.addLine(to: CGPoint(x: x0, y: y1 + 400)); ab.closeSubpath()
        ctx.fill(ab, with: .color(Theme.abyss))
        ctx.stroke(ab, with: .color(Theme.red), lineWidth: 3)
        // spiked ceiling
        var ce = Path()
        first = true
        x = (x0 / 16).rounded(.down) * 16
        while x <= x1 {
            let yy = g.ceilAt(x) + (Int((x / 16).rounded()) % 2 != 0 ? 0 : 10)
            if first { ce.move(to: CGPoint(x: x, y: y0 - 400)); ce.addLine(to: CGPoint(x: x, y: yy)); first = false } else { ce.addLine(to: CGPoint(x: x, y: yy)) }
            x += 16
        }
        if !first {
            ce.addLine(to: CGPoint(x: x1, y: y0 - 400)); ce.closeSubpath()
            ctx.fill(ce, with: .color(Theme.abyss))
            ctx.stroke(ce, with: .color(Theme.red), lineWidth: 3)
        }
        // section borders (endless)
        for sec in c.secs where !(sec.x0 < x0 || sec.x0 > x1 || sec.x0 == 0) {
            var l = Path(); l.move(to: CGPoint(x: sec.x0, y: y0)); l.addLine(to: CGPoint(x: sec.x0, y: y1))
            ctx.stroke(l, with: .color(Theme.pencil.opacity(0.5)), style: StrokeStyle(lineWidth: 2, dash: [6, 8]))
        }
        // goal
        if c.goal < x1 {
            let sq = 24.0
            var yy = (y0 / sq).rounded(.down) * sq
            var dark = Path(), light = Path()
            while yy < y1 {
                for k in 0..<2 {
                    let r = CGRect(x: c.goal + Double(k) * sq, y: yy, width: sq, height: sq)
                    let v = ((Int(JS.round(yy / sq)) + k) % 2 + 2) % 2
                    if v != 0 { dark.addRect(r) } else { light.addRect(r) }
                }
                yy += sq
            }
            ctx.fill(light, with: .color(.white)); ctx.fill(dark, with: .color(Theme.pencil))
        }
        // ink bottles
        for (i, cn) in c.coins.enumerated() where !g.coinsTaken.contains(i) && cn.x >= x0 && cn.x <= x1 {
            drawInk(&ctx, cn.x, cn.y + sin(g.t * 3 + Double(i)) * 3)
        }
        // spikes
        var lo = 0, hi = c.spikes.count
        while lo < hi { let m = (lo + hi) >> 1; if c.spikes[m].x < x0 { lo = m + 1 } else { hi = m } }
        let spikeStroke = StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round)
        var si = lo
        while si < c.spikes.count {
            let s0 = c.spikes[si]; si += 1
            if s0.x > x1 { break }
            let sy = g.spikeY(s0, g.t)
            if sy < y0 - 40 || sy > y1 + 40 { continue }
            if sy < g.ceilAt(s0.x) + 14 || sy > g.floorAt(s0.x) - 14 { continue }
            let n = 16
            var spikePath = Path()
            for i in 0..<n {
                let ang = Double(i) / Double(n) * Double.pi * 2 + g.t * 1.2, rr = i % 2 != 0 ? s0.r * 0.55 : s0.r + 6
                let pt = CGPoint(x: s0.x + cos(ang) * rr, y: sy + sin(ang) * rr)
                if i == 0 { spikePath.move(to: pt) } else { spikePath.addLine(to: pt) }
            }
            spikePath.closeSubpath()
            ctx.fill(spikePath, with: .color(Theme.red))   // each spike in turn, so an overlapping one covers the outline
            ctx.stroke(spikePath, with: .color(Theme.pencil), style: spikeStroke)
        }
        // drawn lines
        func isIce(_ sg: Seg) -> Bool { c.secs[g.zoneAt(sg.ax)].ice }
        var lines = Path()
        var ice: [Seg] = []
        for sg in g.segs where !(sg.bx < x0 || sg.ax > x1) {
            if isIce(sg) { ice.append(sg); continue }
            if sg.fade != 0 { continue }
            lines.move(to: CGPoint(x: sg.ax, y: sg.ay)); lines.addLine(to: CGPoint(x: sg.bx, y: sg.by))
        }
        ctx.stroke(lines, with: .color(Theme.pencil), style: round)
        // ice lines: frosty slab with a shine, icicles underneath and twinkles
        if !ice.isEmpty {
            var ip = Path()
            for sg in ice { ip.move(to: CGPoint(x: sg.ax, y: sg.ay)); ip.addLine(to: CGPoint(x: sg.bx, y: sg.by)) }
            ctx.stroke(ip, with: .color(Color(hex: 0x5aa9e6)), style: StrokeStyle(lineWidth: 9, lineCap: .round, lineJoin: .round))
            ctx.stroke(ip, with: .color(Color(hex: 0xdff4ff)), style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))
            var sh = ctx; sh.translateBy(x: 0, y: -1.6)
            sh.stroke(ip, with: .color(.white), style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
            var tw = Path()
            for sg in ice {
                var tx = (sg.ax / 110).rounded(.up) * 110
                while tx <= sg.bx {
                    let ty = Game.yAt(sg, tx) - 12, k = 0.5 + 0.5 * sin(g.t * 5 + tx), r = 3 + 4 * k
                    tw.move(to: CGPoint(x: tx, y: ty - r)); tw.addLine(to: CGPoint(x: tx + r * 0.3, y: ty - r * 0.3))
                    tw.addLine(to: CGPoint(x: tx + r, y: ty)); tw.addLine(to: CGPoint(x: tx + r * 0.3, y: ty + r * 0.3))
                    tw.addLine(to: CGPoint(x: tx, y: ty + r)); tw.addLine(to: CGPoint(x: tx - r * 0.3, y: ty + r * 0.3))
                    tw.addLine(to: CGPoint(x: tx - r, y: ty)); tw.addLine(to: CGPoint(x: tx - r * 0.3, y: ty - r * 0.3)); tw.closeSubpath()
                    tx += 110
                }
            }
            ctx.fill(tw, with: .color(.white)); ctx.stroke(tw, with: .color(Color(hex: 0x5aa9e6)), style: StrokeStyle(lineWidth: 1, lineCap: .round, lineJoin: .round))
        }
        // fading lines stay solid, then the oldest end turns red and gets eaten away
        for sg in g.segs where sg.fade != 0 && !(sg.bx < x0 || sg.ax > x1) {
            let left = sg.fade - (g.t - sg.born)
            var p = Path(); p.move(to: CGPoint(x: sg.ax, y: sg.ay)); p.addLine(to: CGPoint(x: sg.bx, y: sg.by))
            if left < 0.35 {
                ctx.stroke(p, with: .color(Theme.red.opacity(max(0, left / 0.35))), style: StrokeStyle(lineWidth: 4.5 * max(0.3, left / 0.35), lineCap: .round))
            } else { ctx.stroke(p, with: .color(Theme.pencil), style: round) }
        }
        // reach limit
        if s.phase != .over {
            let rx = R.x + g.reach()
            ctx.fill(Path(CGRect(x: rx, y: y0, width: max(0, x1 - rx), height: vh)), with: .color(Color(hex: 0x24242c, alpha: 0.06)))
            var l = Path(); l.move(to: CGPoint(x: rx, y: y0)); l.addLine(to: CGPoint(x: rx, y: y1))
            ctx.stroke(l, with: .color(Theme.pencil.opacity(0.3)), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round, dash: [10, 10]))
        }
        // the rival: its own colour for both the line and the stickman, playing the same stage with its own drawing
        if let g2 = s.g2 {
            var rc = ctx
            rc.opacity = 0.5
            var p = Path()
            for q in g2.segs where !(q.bx < x0 || q.ax > x1) { p.move(to: CGPoint(x: q.ax, y: q.ay)); p.addLine(to: CGPoint(x: q.bx, y: q.by)) }
            rc.stroke(p, with: .color(Theme.rival), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            if !(g2.over != nil && g2.over!.win == false) { drawRunner(&rc, g2, color: 0xe0245e, isPlayer: false) }
            let d = Int(JS.round((g2.R.x - R.x) / 10))
            if g2.R.x > x1 - 40 { rivalTag(&ctx, right: true, d: d) } else if g2.R.x < x0 + 40 { rivalTag(&ctx, right: false, d: d) }
        }
        if let ghosts = ghosts {   // multiplayer: the others as see-through runners with their lines and a name tag
            for gh in ghosts {
                var gc = ctx
                gc.opacity = 0.45
                var p = Path()
                var k = 0
                while k + 3 < gh.line.count {
                    p.move(to: CGPoint(x: gh.line[k], y: gh.line[k + 1])); p.addLine(to: CGPoint(x: gh.line[k + 2], y: gh.line[k + 3])); k += 4
                }
                if !gh.line.isEmpty { gc.stroke(p, with: .color(Color(hex: gh.color)), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round)) }
                if gh.x < x0 - 40 || gh.x > x1 + 40 { continue }
                gc.opacity = gh.alpha
                var r = Runner(x: gh.x, y: gh.y, sp: 5)
                r.vx = 5; r.ph = gh.x * 0.11; r.seg = Seg(line: gh.x - 1, gh.y, gh.x + 1, gh.y, born: 0)
                drawRunner(&gc, g, color: gh.color, isPlayer: false, runner: r, section: c.secs[g.zoneAt(gh.x)])
                if gh.name.isEmpty { continue }
                ctx.draw(Text(gh.name).font(Theme.font(13 / s.zoom)).foregroundColor(Color(hex: gh.color)), at: CGPoint(x: gh.x, y: gh.y - 84), anchor: .bottom)
            }
        }
        if !s.runnerHidden { drawRunner(&ctx, g, color: s.skinHex ?? Self.pencilHex, isPlayer: true) }
        for p in s.pops {
            var pc = ctx
            pc.opacity = max(0, 1 - Double(p.t) / 50)
            pc.draw(Text(p.text).font(Theme.font(p.big ? 34 : 18)).foregroundColor(p.big ? Theme.red : Theme.pencil),
                    at: CGPoint(x: p.x, y: p.y - Double(p.t) * (p.big ? 0.5 : 1)), anchor: .bottom)
        }
    }

    private func rivalTag(_ ctx: inout GraphicsContext, right: Bool, d: Int) {
        let u = 1 / s.zoom, camX = Double(s.cam.x), ty = Double(s.cam.y) + 86 * u, dir: Double = right ? 1 : -1
        let text = ctx.resolve(Text("\(abs(d))m").font(Theme.font(16 / s.zoom)).foregroundColor(.white))
        let tw = Double(text.measure(in: CGSize(width: 1000, height: 1000)).width)
        let h = 26 * u, w = tw + 36 * u, xl = right ? camX + s.vw - 10 * u - w : camX + 10 * u
        ctx.fill(Path(roundedRect: CGRect(x: xl, y: ty - h / 2, width: w, height: h), cornerRadius: h / 2), with: .color(Theme.rival))
        let cx = right ? xl + w - 14 * u : xl + 14 * u
        var ch = Path()
        ch.move(to: CGPoint(x: cx - dir * 3 * u, y: ty - 6 * u)); ch.addLine(to: CGPoint(x: cx + dir * 3 * u, y: ty)); ch.addLine(to: CGPoint(x: cx - dir * 3 * u, y: ty + 6 * u))
        ctx.stroke(ch, with: .color(.white), style: StrokeStyle(lineWidth: 3 * u, lineCap: .round, lineJoin: .round))
        ctx.draw(text, at: CGPoint(x: right ? xl + 12 * u : xl + 24 * u, y: ty), anchor: .leading)
    }

    // MARK: pieces

    /// ink bottle pickup: refills the pen
    private func drawInk(_ ctx: inout GraphicsContext, _ x: Double, _ y: Double) {
        let pencil = GraphicsContext.Shading.color(Theme.pencil)
        ctx.fill(Path(ellipseIn: CGRect(x: x - 24, y: y - 24, width: 48, height: 48)), with: .color(Color(hex: 0x8fd62a, alpha: 0.3)))
        let body = Path(roundedRect: CGRect(x: x - 12, y: y - 6, width: 24, height: 22), cornerRadius: 6)
        ctx.fill(body, with: .color(Theme.ink)); ctx.stroke(body, with: pencil, lineWidth: 2.5)
        ctx.fill(Path(roundedRect: CGRect(x: x - 8, y: y - 3, width: 4, height: 15), cornerRadius: 2), with: .color(.white.opacity(0.45)))
        let label = Path(CGRect(x: x - 6, y: y + 2, width: 13, height: 9))
        ctx.fill(label, with: .color(.white)); ctx.stroke(label, with: pencil, lineWidth: 1.5)
        ctx.fill(Path(CGRect(x: x - 1, y: y + 3.5, width: 3, height: 6)), with: .color(Theme.ink))
        ctx.fill(Path(CGRect(x: x - 3.5, y: y + 5, width: 8, height: 3)), with: .color(Theme.ink))
        let neck = Path(CGRect(x: x - 5, y: y - 12, width: 10, height: 6))
        ctx.fill(neck, with: .color(Color(hex: 0xf0fadc))); ctx.stroke(neck, with: pencil, lineWidth: 2.5)
        ctx.fill(Path(roundedRect: CGRect(x: x - 7, y: y - 18, width: 14, height: 6), cornerRadius: 2), with: pencil)
    }

    private func line(_ pts: [(Double, Double)]) -> Path {
        var p = Path()
        for (i, q) in pts.enumerated() { if i == 0 { p.move(to: CGPoint(x: q.0, y: q.1)) } else { p.addLine(to: CGPoint(x: q.0, y: q.1)) } }
        return p
    }
    private func circle(_ x: Double, _ y: Double, _ r: Double) -> Path { Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)) }

    private func stick(_ ctx: inout GraphicsContext, col: Color, p: Double, air: Bool, lean: Double, scarf: Bool, torch: Bool) {
        var c = ctx
        c.rotate(by: .radians(lean))
        let st = StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round)
        let hip = (0.0, -20.0), neck = (2.0, -36.0)
        var limbs = Path()
        for o in 0..<2 {
            let od = Double(o)
            let sv = air ? (o == 1 ? 0.6 : -0.3) : sin(p + od * .pi)
            let fx = sv * 12, fy = air ? -6 : -max(0, cos(p + od * .pi)) * 5, kx = sv * 6 + 4, ky = air ? -14.0 : -10.0
            limbs.addPath(line([hip, (kx, ky), (fx, fy)]))
        }
        for o in 0..<2 {
            if torch && o == 0 { continue }
            let sv = air ? (o == 1 ? -1.0 : 1.0) : sin(p + Double(o) * .pi + .pi)
            limbs.addPath(line([(1.5, -31), (sv * 7, air ? -40 : -24), (sv * 11 + 3, air ? -46 : -18)]))
        }
        limbs.addPath(line([hip, neck]))
        c.stroke(limbs, with: .color(col), style: st)
        let head = circle(4, -45, 8)
        c.fill(head, with: .color(.white)); c.stroke(head, with: .color(col), style: st)
        if torch {   // front arm always holds the flashlight out ahead, so it never floats
            let hx = 15.0, hy = -29 + (air ? -2 : sin(p * 2) * 1)
            c.fill(line([(hx + 13, hy), (hx + 95, hy - 34), (hx + 95, hy + 34)]), with: .color(Color(.sRGB, red: 1, green: 221 / 255, blue: 60 / 255, opacity: 0.28)))
            c.stroke(line([(1.5, -31), (8, -25), (hx, hy)]), with: .color(col), style: st)
            let handle = Path(roundedRect: CGRect(x: hx - 3, y: hy - 3, width: 11, height: 6), cornerRadius: 2)
            c.fill(handle, with: .color(Color(hex: 0x5b6170))); c.stroke(handle, with: .color(col), lineWidth: 2)
            var headP = line([(hx + 7, hy - 3), (hx + 12, hy - 6.5), (hx + 12, hy + 6.5), (hx + 7, hy + 3)]); headP.closeSubpath()
            c.fill(headP, with: .color(Color(hex: 0x8a90a0))); c.stroke(headP, with: .color(col), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            c.stroke(line([(hx + 13.5, hy - 5.5), (hx + 13.5, hy + 5.5)]), with: .color(Theme.coin), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            c.fill(Path(CGRect(x: hx, y: hy - 4.5, width: 3, height: 1.5)), with: .color(Theme.red))
        }
        if scarf {
            var sc = Path()
            sc.move(to: CGPoint(x: 0, y: -37))
            sc.addQuadCurve(to: CGPoint(x: -22, y: -34 + sin(p * 2) * 4), control: CGPoint(x: -12, y: -40 + sin(p * 2) * 3))
            c.stroke(sc, with: .color(Theme.red), style: st)
        }
    }

    // gravity stages show it on the runner before anything happens: a weight on the head (heavy) or a balloon (low gravity)
    private func gravProp(_ ctx: inout GraphicsContext, _ f: LineDashCore.Section, _ id: String, _ a: Double, _ p: Double, col: Color) {
        let gm = f.gMul
        if gm == 1 { return }
        let hx: Double = id == "pogo" ? 1 : id == "bike" ? 7 : 5
        let top: Double = id == "pogo" ? -76 : id == "bike" ? -60 : id == "car" ? -38 : -53
        var c = ctx
        if id == "bike" || id == "car" { c.rotate(by: .radians(a)) }
        let st = { (w: CGFloat) in StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round) }
        if gm > 1 {
            var handle = Path()
            handle.addArc(center: CGPoint(x: hx, y: top - 16), radius: 3.5, startAngle: .radians(.pi), endAngle: .radians(0), clockwise: false)
            c.stroke(handle, with: .color(col), style: st(2.5))
            var wgt = line([(hx - 9, top - 15), (hx + 9, top - 15), (hx + 13, top), (hx - 13, top)]); wgt.closeSubpath()
            c.fill(wgt, with: .color(Color(hex: 0x5b6170))); c.stroke(wgt, with: .color(col), style: st(2.5))
            c.draw(Text("50kg").font(Theme.font(8)).foregroundColor(.white), at: CGPoint(x: hx, y: top - 1.5), anchor: .bottom)
        } else {
            let sw = sin(p * 0.35) * 3, bx = hx - 7 + sw, by = top - 34
            var str = Path(); str.move(to: CGPoint(x: hx, y: top)); str.addQuadCurve(to: CGPoint(x: bx, y: by + 13), control: CGPoint(x: hx - 5, y: top - 10))
            c.stroke(str, with: .color(col), style: st(1.5))
            let ball = Path(ellipseIn: CGRect(x: bx - 10, y: by - 12.5, width: 20, height: 25))
            c.fill(ball, with: .color(Color(hex: 0x8fd0ff))); c.stroke(ball, with: .color(col), style: st(2.5))
            var knot = line([(bx - 3, by + 15), (bx, by + 12.5), (bx + 3, by + 15)]); knot.closeSubpath()
            c.fill(knot, with: .color(Color(hex: 0x8fd0ff))); c.stroke(knot, with: .color(col), style: st(2.5))
            var shine = Path(); shine.addArc(center: CGPoint(x: bx - 1, y: by - 1), radius: 6, startAngle: .radians(3.5), endAngle: .radians(4.6), clockwise: false)
            c.stroke(shine, with: .color(.white.opacity(0.8)), style: st(2))
        }
    }

    func drawRunner(_ ctx: inout GraphicsContext, _ g: Game, color: UInt32, isPlayer: Bool, runner: Runner? = nil, section: LineDashCore.Section? = nil) {
        let R = runner ?? g.R, f = section ?? g.section, air = R.seg == nil
        let a = R.seg != nil ? R.seg!.a : atan2(R.vy, max(1, R.vx)) * 0.4, p = R.ph
        let col = Color(hex: color)
        var c = ctx
        c.translateBy(x: R.x, y: R.y)
        if isPlayer, let d0 = dyingStart {
            let u = min(1, (now - d0) / 0.45)
            c.translateBy(x: -30 * u, y: -44 * u * (1 - u)); c.rotate(by: .radians(-1.2 * u))
        }
        let id = f.id
        gravProp(&c, f, id, a, p, col: col)
        let st4 = StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round)
        switch id {
        case "pogo":
            let tilt = max(-0.35, min(0.35, (R.vx - 4) * 0.06 + (R.vy < 0 ? -0.06 : 0.06)))
            c.rotate(by: .radians(tilt))
            let fall = R.vy > 0, comp = fall ? max(0, 5 - R.vy * 0.5) : min(7, -R.vy * 0.7)   // spring stretches going up, squashes near landing
            let peg = -20 - comp, bar = peg - 30
            c.stroke(line([(0, 1), (0, -5)]), with: .color(col), style: st4)   // rubber tip
            var spring = Path()
            for i in 0...8 { let yy = -5 + (peg + 5) * Double(i) / 8; let pt = CGPoint(x: i % 2 != 0 ? 5 : -5, y: yy); if i == 0 { spring.move(to: pt) } else { spring.addLine(to: pt) } }
            c.stroke(spring, with: .color(Theme.red), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
            let k = fall ? 5.0 : 9.0
            c.stroke(line([(0, peg + 2), (4, bar)]), with: .color(Color(hex: 0x7d8494)), style: st4)   // pole
            c.stroke(line([(-6, peg), (7, peg)]), with: .color(Color(hex: 0x7d8494)), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))   // foot peg
            var body = line([(1, peg - 1), (k, peg - 11), (-6, peg - 19)])
            body.addPath(line([(-6, peg - 19), (-2, peg - 38)]))
            body.addPath(line([(-3, peg - 34), (-4, peg - 26), (4, bar)]))
            c.stroke(body, with: .color(col), style: st4)
            c.fill(circle(4, bar, 3), with: .color(col))
            let head = circle(1, peg - 47, 8)
            c.fill(head, with: .color(.white)); c.stroke(head, with: .color(col), style: StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round))
        case "bike":
            c.rotate(by: .radians(a))
            var fr = Path()
            for wx in [-15.0, 15.0] {
                fr.addPath(circle(wx, -10, 10))
                let sp = R.x * 0.12
                fr.addPath(line([(wx + cos(sp) * 10, -10 + sin(sp) * 10), (wx - cos(sp) * 10, -10 - sin(sp) * 10)]))
            }
            fr.addPath(line([(-15, -10), (-3, -26), (10, -26), (15, -10)]))
            fr.addPath(line([(-3, -26), (1, -10), (-15, -10)]))
            fr.addPath(line([(10, -26), (12, -32)]))
            c.stroke(fr, with: .color(col), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            let cr = (1 + cos(p) * 6, -10 + sin(p) * 6), cr2 = (1 - cos(p) * 6, -10 - sin(p) * 6)
            var legs = line([(-4, -28), (cr.0 + 3, (cr.1 - 28) / 2 - 2), cr])
            legs.addPath(line([(-4, -28), (cr2.0 + 3, (cr2.1 - 28) / 2 - 2), cr2]))
            legs.addPath(line([(-4, -28), (4, -44)]))
            legs.addPath(line([(2, -40), (12, -32)]))
            c.stroke(legs, with: .color(col), style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
            let head = circle(7, -52, 8)
            c.fill(head, with: .color(.white)); c.stroke(head, with: .color(col), lineWidth: 4)
        case "car":
            c.rotate(by: .radians(a))
            var body = line([(-28, -10), (-28, -24), (-12, -26), (-4, -38), (14, -38), (22, -26), (30, -22), (30, -10)]); body.closeSubpath()
            c.fill(body, with: .color(Theme.red)); c.stroke(body, with: .color(col), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            var win = line([(-1, -27), (4, -35), (13, -35), (18, -27)]); win.closeSubpath()
            c.fill(win, with: .color(Color(hex: 0xcfe6ff))); c.stroke(win, with: .color(col), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            let head = circle(9, -32, 4)
            c.fill(head, with: .color(.white)); c.stroke(head, with: .color(col), lineWidth: 3)
            for wx in [-17.0, 18.0] { c.fill(circle(wx, -9, 8), with: .color(col)); c.fill(circle(wx, -9, 3), with: .color(.white)) }
            if R.sp > 12 {
                var sl = Path()
                for yy in [-30.0, -20, -12] { sl.addPath(line([(-36, yy), (-56 - Double.random(in: 0..<10), yy)])) }
                c.stroke(sl, with: .color(col), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            }
        default:
            let lean = a * 0.5 + (id == "run" ? 0.22 : 0) + (R.sp > 8 ? 0.1 : 0)
            stick(&c, col: col, p: p, air: air, lean: lean, scarf: id == "run" && f.dark == 0, torch: f.dark != 0)
            if id == "run" {
                var sl = Path()
                for yy in [-40.0, -28, -16] { sl.addPath(line([(-20, yy), (-38, yy)])) }
                c.stroke(sl, with: .color(col), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            }
        }
    }

    // MARK: screen-space layers

    private func drawDark(_ ctx: inout GraphicsContext, size: CGSize) {
        if s.darkA < 0.02 { return }
        let f = s.g.section, dk = f.dark != 0 ? f.dark : 170
        let r = dk * s.zoom
        let sx = (s.g.R.x + dk * 0.3 - Double(s.cam.x)) * s.zoom, sy = (s.g.R.y - 30 - Double(s.cam.y)) * s.zoom
        let grad = Gradient(stops: [.init(color: Color(hex: 0x08080e, alpha: 0), location: 0),
                                    .init(color: Color(hex: 0x08080e, alpha: 0.97 * s.darkA), location: 1)])
        ctx.fill(Path(CGRect(origin: .zero, size: size)),
                 with: .radialGradient(grad, center: CGPoint(x: sx, y: sy), startRadius: r * 0.55, endRadius: r))
    }

    private func drawPen(_ ctx: inout GraphicsContext) {
        guard let pen = s.pen, s.phase == .run else { return }
        let g = s.g, w = s.toWorld(pen)
        let ok = g.penAllowed(w.x) && g.ink > 0 && g.inkLock == 0
        var c = ctx
        c.scaleBy(x: s.zoom, y: s.zoom); c.translateBy(x: -s.cam.x, y: -s.cam.y)
        let col: Color = ok ? (s.darkA > 0.5 ? .white : Theme.pencil) : Theme.red
        var p = circle(w.x, w.y, 14)
        if !ok { p.addPath(line([(w.x - 8, w.y - 8), (w.x + 8, w.y + 8)])); p.addPath(line([(w.x + 8, w.y - 8), (w.x - 8, w.y + 8)])) }
        c.stroke(p, with: .color(col), lineWidth: 2.5)
    }

    private func drawParticles(_ ctx: inout GraphicsContext) {
        if s.particles.isEmpty { return }
        var world = ctx
        world.scaleBy(x: s.zoom, y: s.zoom); world.translateBy(x: -s.cam.x, y: -s.cam.y)
        for q in s.particles {
            var c = q.screen ? ctx : world
            let k = 1 - q.t / q.life
            c.opacity = max(0, min(1, k * 1.6))
            let col = Color(hex: q.col)
            switch q.kind {
            case .ring: c.stroke(circle(q.x, q.y, 10 + q.t * 5), with: .color(col), lineWidth: 5 * k + 1)
            case .dot: c.fill(circle(q.x, q.y, q.len * k + 1), with: .color(col))
            case .bar:
                c.translateBy(x: q.x, y: q.y); c.rotate(by: .radians(q.rot))
                c.stroke(line([(-q.len / 2, 0), (q.len / 2, 0)]), with: .color(col), style: StrokeStyle(lineWidth: 4, lineCap: .round))
            case .flake:
                c.translateBy(x: q.x, y: q.y); c.rotate(by: .radians(q.rot))
                let cs = cos(q.t * 0.2 + q.rot)
                c.fill(Path(CGRect(x: -q.len / 2, y: -q.len / 3 * cs, width: q.len, height: q.len * 0.66 * cs).standardized), with: .color(col))
            }
        }
    }
}
