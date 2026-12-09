import Foundation
import CoreGraphics
import UIKit
import LineDashCore

/// One play (or the title demo): the fixed-step loop, camera, input, effects and the run's end.
/// A port of the prototype's start / loop / handleEvents / finish (src.html) and the effects and revive in add.js.
@MainActor
final class GameSession {
    enum Mode: Equatable { case course(Int), endless(seed: Int), battle(seed: Int) }
    enum Phase { case demo, ready, run, dying, fx, over }

    struct Pop { var x: Double, y: Double, t: Int, text: String, big: Bool }
    struct Particle {
        enum Kind { case bar, ring, dot, flake }
        var screen: Bool, x: Double, y: Double, vx: Double, vy: Double, g: Double, life: Double, t: Double
        var col: UInt32, kind: Kind, len: Double, rot: Double, vr: Double
    }

    private(set) var g: Game
    private(set) var g2: Game? = nil          // the red rival of a race stage
    private var bot2: Bot? = nil
    private var rivalAcc = 0.0
    private(set) var mode: Mode = .course(0)
    private(set) var phase: Phase = .demo
    var isDemo: Bool { phase == .demo }

    // view / camera (points; the world is drawn scaled by `zoom`)
    private(set) var W: Double = 390, H: Double = 844
    private(set) var zoomBase = 0.61, zoomMul = 1.0
    var zoom: Double { zoomBase * zoomMul }
    var vw: Double { W / zoom }
    var vh: Double { H / zoom }
    var cam = CGPoint.zero
    private var orientationLandscape: Bool? = nil

    // input
    private(set) var pen: CGPoint? = nil      // finger on screen (points), nil = not touching
    private var penTouch: ObjectIdentifier? = nil
    private(set) var penOk = true

    // effects
    private(set) var shake = 0.0
    private(set) var pops: [Pop] = []
    private(set) var particles: [Particle] = []
    private(set) var darkA = 0.0
    private(set) var runnerHidden = false      // the runner burst into pieces
    private(set) var barPop: Date? = nil       // ink bar bump on a bottle
    private var evIdx = 0
    private var acc = 0.0
    private var prev: TimeInterval? = nil
    private var phaseT0: TimeInterval = 0
    private var now: TimeInterval = 0
    private(set) var revived = false           // this run used its one revive
    private(set) var showHint = false

    // demo (title background)
    private var demoNext = 6.0, demoX0 = 0.0, demoX = 0.0, demoK = 0
    private static let demoForms = [0, 1, 2, 3, 6]
    private var endlessCourse: (seed: Int, course: Course)? = nil

    /// Called when a run ends and the result card should appear.
    var onFinish: ((GameSession) -> Void)?
    // multiplayer: no rival, no result card; the room controller decides what happens after a goal or a death
    var multiplayer = false
    private(set) var touchLocked = false          // countdown / waiting to respawn
    var onMultiplayerEnd: ((Bool) -> Void)?       // true = reached the goal
    var onFrame: ((Game) -> Void)?                // after every display frame of a play
    // 100人バトル: one clock for everyone = engine frames + the time spent waiting after falls
    enum BattleEvent { case fell, goal, timeUp }
    var onBattleEvent: ((BattleEvent) -> Void)?
    private var battleExtra = 0.0
    /// fallen (or back on the road but not yet touched): the clock keeps going while the runner stands still
    private(set) var battleWaiting = false
    private(set) var battleOver = false
    private(set) var battleFalls = 0
    var battleClock: Int { g.frame + Int(battleExtra) }
    /// false on the title / menu demo even right after a battle (the demo keeps the last `mode`)
    var isBattle: Bool { if case .battle = mode, phase != .demo { return true }; return false }
    /// endless and 100人バトル show the distance
    var showsMeters: Bool { if case .course = mode { return false }; return true }
    /// replay export: no sound / vibration, and the pen comes from a recording instead of the finger
    var silent = false
    /// replay export: the sounds go to this log instead of the speaker (they become the video's audio track)
    var soundLog: ReplaySoundLog? = nil
    private var audio: SoundSink? { silent ? soundLog : AudioEngine.shared }
    private var replayPens: [Pt?]? = nil
    private var replayIndex = 0
    /// the finger of the current stage run, one entry per engine step (world coordinates, nil = lifted)
    private(set) var recording: [Pt?] = []
    /// the run can be replayed exactly: a stage, no revive, no multiplayer
    var replayable: Bool { if case .course = mode { return !revived && !multiplayer && g.over?.win == true }; return false }
    var calm: Bool { UIAccessibility.isReduceMotionEnabled }
    var skinHex: UInt32? = nil
    /// the rainbow skin: skinHex follows the hue wheel every frame
    var rainbow = false

    init() {
        g = Game(.stage(0))
        startDemo()
    }

    // MARK: - starting

    func startDemo() {
        g2 = nil; bot2 = nil
        zoomMul = 1
        let game = Game(.stage(0))
        let c = game.c
        c.spikes = []; c.coins = []; c.pits = []; c.goal = .infinity; c.abyss = c.abyss.map { _ in 0 }
        game.segs[0].ax -= 4000
        g = game
        phase = .demo
        demoNext = 6; demoX0 = g.R.x + 140; demoX = g.R.x + 100; demoK = 0
        cam = CGPoint(x: g.R.x - vw * 0.3, y: -vh * 0.52)
        darkA = 0; pops = []; shake = 0; particles = []; runnerHidden = false; showHint = false; pen = nil; penTouch = nil; touchLocked = false
    }

    private func demoStep() {
        if g.t > demoNext {
            demoNext = g.t + 6
            demoK = (demoK + 1) % Self.demoForms.count
            var s = Stages.sections[Self.demoForms[demoK]]
            s.x0 = g.c.secs[0].x0; s.len = 1e9; s.regen = 1
            g.c.secs[0] = s
        }
        g.ink = g.cfg.inkMax
        demoX = min(g.R.x + 260, demoX + 40)
        let x = demoX, k = max(0, min(1, (x - demoX0) / 400))
        g.step(Pt(x: x, y: k * (70 * sin(x / 260) + 30 * sin(x / 97 + 1))))
        if g.over != nil { startDemo() }
    }

    static let maxViewWidth = 1000.0
    static func zoomFor(_ s: LineDashCore.Section) -> Double { max(0.76, min(1, 1 - (s.speed - 4) * 0.048)) }

    func start(_ m: Mode) {
        mode = m
        g2 = nil; bot2 = nil; rivalAcc = 0; revived = false
        battleExtra = 0; battleWaiting = false; battleOver = false; battleFalls = 0
        recording = []; recording.reserveCapacity(60 * 120)
        switch m {
        case .course(let n):
            g = Game(.stage(n))
            if !multiplayer, let rv = g.c.secs[0].rival { g2 = Game(.stage(n)); bot2 = Bot(rival: rv) }
            audio?.bgm(n >= Stages.normalCount ? .ex : n >= 30 ? .stage2 : .stage1)
        case .endless(let seed), .battle(let seed):
            if endlessCourse?.seed != seed { endlessCourse = (seed, Builder.buildCourse(.endless(seed: Double(seed)))) }
            var cfg = GameConfig.endless(seed: Double(seed))
            cfg.course = endlessCourse!.course
            if case .battle = m { cfg.course!.goal = BattleRules.goalMeters * 10 }
            g = Game(cfg)
            audio?.bgm(.endless)
        }
        audio?.duck(false)
        phase = .ready
        evIdx = 0; pops = []; shake = 0; particles = []; runnerHidden = false; pen = nil; penTouch = nil; showHint = true; touchLocked = false
        darkA = g.c.secs[g.zone].dark != 0 ? 1 : 0
        zoomMul = Self.zoomFor(g.c.secs[g.zone])
        cam = CGPoint(x: g.R.x - vw * 0.2, y: g.R.y - vh * 0.5)
    }

    /// Once per run, back on the road just before the spot (stages and EX only).
    func revive() {
        guard phase == .over, !revived, case .course = mode else { return }
        revived = true
        runnerHidden = false
        g.respawn()
        pen = nil; phase = .ready; showHint = true
        audio?.duck(false)
    }

    /// multiplayer: hold the start until the countdown ends, then everyone runs at once
    func lockForCountdown() { touchLocked = true; showHint = false }
    func startRunning() { touchLocked = false; showHint = false; battleWaiting = false; if phase == .ready { phase = .run } }
    /// multiplayer: back on the road a little before the death, waiting for the next touch
    func multiplayerRespawn() {
        runnerHidden = false
        g.respawn()
        pen = nil; penTouch = nil; touchLocked = false
        phase = .ready; showHint = true
    }

    /// 100人バトル: back on the road a little before the fall, with room to get past it; the clock runs until the next touch
    func battleRespawn() {
        guard isBattle, !battleOver else { return }
        BattleRules.respawn(g)
        runnerHidden = false
        pen = nil; penTouch = nil; touchLocked = false
        phase = .ready; showHint = true
    }
    /// the 3 minutes are up (also while waiting after a fall)
    private func battleTimeUp() {
        battleOver = true
        if g.over == nil { g.over = Over(win: false, why: .timeout, x: g.R.x, zone: g.zoneAt(g.R.x), t: g.t) }
        audio?.draw(false)
        pen = nil; penTouch = nil; touchLocked = true
        phase = .over
        DispatchQueue.main.async { [weak self] in self?.onBattleEvent?(.timeUp) }
    }

    /// Replay export: play `pens` from the start of stage `n` with no sound; drive it with tick(t0 + k / fps).
    func startReplay(stage n: Int, pens: [Pt?]) {
        silent = true
        start(.course(n))
        replayPens = pens
        replayIndex = 0
        showHint = false
        phase = .run
        audio?.se(.start, vol: 0.45)
    }

    func quitRun() {
        audio?.draw(false)
        pen = nil; penTouch = nil
        phase = .over
    }

    // MARK: - input (screen points)

    func touchBegan(_ id: ObjectIdentifier, _ p: CGPoint) {
        guard phase == .ready || phase == .run, penTouch == nil, !touchLocked else { return }
        penTouch = id; pen = p; penOk = true
        if phase == .ready { phase = .run; showHint = false; battleWaiting = false; audio?.se(.start, vol: 0.45) }
    }
    func touchMoved(_ id: ObjectIdentifier, _ p: CGPoint) { if id == penTouch { pen = p } }
    func touchEnded(_ id: ObjectIdentifier) { if id == penTouch { penTouch = nil; pen = nil } }

    func toWorld(_ p: CGPoint) -> Pt { Pt(x: Double(cam.x) + Double(p.x) / zoom, y: Double(cam.y) + Double(p.y) / zoom) }

    /// App went to the background: a running play waits for the next touch.
    func pauseForBackground() {
        if phase == .run { phase = .ready; pen = nil; penTouch = nil; showHint = true; audio?.draw(false) }
    }

    // MARK: - frame

    func resize(_ size: CGSize) {
        W = max(1, Double(size.width)); H = max(1, Double(size.height))
        let o = W > H
        if let old = orientationLandscape, old != o, phase == .run {   // turning the phone mid-run pauses until the next touch
            phase = .ready; pen = nil; penTouch = nil; showHint = true; audio?.draw(false)
        }
        orientationLandscape = o
        zoomBase = max(0.5, min(1.1, min(W / 640, H / 640)))
        // never show more than ~1000 world units across (landscape / iPad see ahead, but not twice the reach)
        zoomBase = max(zoomBase, W / Self.maxViewWidth)
    }

    func tick(_ t: TimeInterval) {
        if let p = prev, t <= p { return }   // the same display frame drawn twice: don't advance anything
        now = t
        if rainbow { skinHex = Skins.rainbowHex(t) }
        let dt = min(0.05, t - (prev ?? t)); prev = t
        if isBattle && phase != .demo && !battleOver {
            if battleWaiting && phase != .run { battleExtra += dt * 60 }
            if battleClock >= BattleRules.limit && g.over?.win != true { battleTimeUp() }
        }
        if phase == .run {
            acc += dt
            while acc >= 1.0 / 60 - 0.001 && phase == .run {   // 1 ms slack: frame times jitter around 1/60
                acc -= 1.0 / 60
                let p: Pt?
                if let rp = replayPens { p = replayIndex < rp.count ? rp[replayIndex] : nil; replayIndex += 1 } else { p = pen.map(toWorld) }
                recording.append(p)
                let hadSeg = g.R.seg != nil
                let ok = g.step(p)
                if p != nil { penOk = ok }
                handleEvents()
                if g.over == nil, g.section.hop != nil, hadSeg, g.R.seg == nil {
                    audio?.se(.hopping, vol: 0.35, rate: 0.94 + Double.random(in: 0..<0.12), gap: 0.08)
                }
                audio?.draw(p != nil && ok && g.over == nil)
                if isBattle, g.over?.win == false { battleWaiting = true }   // the clock goes on from the moment of the fall
                if let g2 = g2, let bot2 = bot2, g2.over == nil {
                    rivalAcc += 1 / (g.c.secs[0].rival?.slow ?? 1.05)
                    if rivalAcc >= 1 {
                        rivalAcc -= 1
                        g2.step(bot2.frame(g2))
                        if g2.over?.win == true && g.over == nil { g.over = Over(win: false, why: .rival, x: g.R.x, zone: 0, t: g.t) }
                    }
                }
                if g.over != nil {
                    if g.over?.why == .wall {   // show the crash first, then the result
                        phase = .dying; phaseT0 = t
                        audio?.draw(false)
                        audio?.se(.gameover, vol: 0.4)
                        pen = nil; penTouch = nil; shake = 14
                        pops.append(Pop(x: g.R.x + 10, y: g.R.y - 64, t: 0, text: String(localized: "ゴンッ!"), big: true))
                    } else { finish() }
                    break
                }
            }
        } else if phase == .demo {
            acc += dt
            var n = 0
            while acc >= 1.0 / 60 - 0.001 && n < 4 { acc -= 1.0 / 60; n += 1; demoStep() }
            cam.x += (CGFloat(g.R.x - vw * 0.3) - cam.x) * 0.25
            cam.y += (CGFloat(-vh * 0.52) - cam.y) * 0.2
        } else { acc = 0 }
        if phase == .dying && t - phaseT0 >= 0.75 { showResult() }
        if phase == .fx && t - phaseT0 >= (g.over?.win == true ? 0.65 : 0.48) { showResult() }
        if phase != .demo {
            let zt = Self.zoomFor(g.section)
            if abs(zt - zoomMul) > 0.002 { zoomMul += (zt - zoomMul) * 0.04 }
            let tx = CGFloat(g.R.x - vw * 0.2)
            cam.x += (tx - cam.x) * (phase == .ready ? 1 : 0.25)
            // vertical dead zone: the camera only moves when the runner nears the top/bottom, so a finger held still draws a level line
            let ry = (g.R.y - Double(cam.y)) / vh
            var ty = Double(cam.y)
            if ry < 0.38 { ty = g.R.y - vh * 0.38 } else if ry > 0.62 { ty = g.R.y - vh * 0.62 }
            cam.y += CGFloat((ty - Double(cam.y)) * (phase == .ready ? 1 : 0.12))
            if shake > 0 { shake = max(0, shake - 1) }
            for i in pops.indices { pops[i].t += 1 }
            pops.removeAll { $0.t >= 50 }
        }
        // darkness fades in/out
        if phase != .demo { onFrame?(g) }
        let target: Double = (phase != .demo && g.section.dark != 0 && phase != .over) ? 1 : 0
        darkA += (target - darkA) * 0.08
        stepParticles()
    }

    private func handleEvents() {
        while evIdx < g.events.count {
            let ev = g.events[evIdx]; evIdx += 1
            switch ev {
            case .form: audio?.se(.transform, vol: 0.45)
            case .coin:
                audio?.se(.inkGet, vol: 0.35)
                pops.append(Pop(x: g.R.x, y: g.R.y - 60, t: 0, text: String(localized: "+インク"), big: false))
                fxBottle()
            case .inkout: break
            }
        }
    }

    // MARK: - end of a run

    /// A clear or a death: effects first (pieces / confetti, with their sound), then the result card.
    private func finish() {
        guard let o = g.over else { return }
        audio?.draw(false)
        pen = nil; penTouch = nil
        if o.why == .rival || calm {
            if o.win { audio?.se(.goal, vol: 0.55) } else { audio?.se(.gameover, vol: 0.4) }
            showResult(); return
        }
        if o.win { fxGoal(); audio?.se(.goal, vol: 0.55) } else { fxDeath(); audio?.se(.gameover, vol: 0.4) }
        phase = .fx; phaseT0 = now
    }

    private func showResult() {
        guard phase != .over else { return }
        phase = .over
        audio?.draw(false)
        if isBattle {
            guard !battleOver else { return }
            let win = g.over?.win == true
            if win { battleOver = true } else { battleFalls += 1; touchLocked = true }
            DispatchQueue.main.async { [weak self] in self?.onBattleEvent?(win ? .goal : .fell) }
            return
        }
        if multiplayer {
            let win = g.over?.win == true
            if !win { touchLocked = true }
            DispatchQueue.main.async { [weak self] in self?.onMultiplayerEnd?(win) }
            return
        }
        audio?.duck(true)
        // called from inside the frame's drawing: hand the result to the UI on the next run loop turn
        DispatchQueue.main.async { [weak self] in if let self { self.onFinish?(self) } }
    }

    // MARK: - effects (add.js FX)

    private func fxDeath() {
        if !silent { Haptics.play(.death) }
        let R = g.R, col = skinHex ?? 0x24242c
        runnerHidden = true
        for _ in 0..<16 {
            let a = Double.random(in: 0..<6.283), v = 3 + Double.random(in: 0..<6)
            particles.append(Particle(screen: false, x: R.x, y: R.y - 28, vx: cos(a) * v + 2, vy: sin(a) * v - 3, g: 0.38,
                                      life: 38 + Double.random(in: 0..<14), t: 0, col: col, kind: .bar, len: 7 + Double.random(in: 0..<9),
                                      rot: a, vr: Double.random(in: -0.3..<0.3)))
        }
        particles.append(Particle(screen: false, x: R.x, y: R.y - 28, vx: 0, vy: 0, g: 0, life: 14, t: 0, col: 0xe3342f, kind: .ring, len: 0, rot: 0, vr: 0))
    }
    private func fxGoal() {
        if !silent { Haptics.play(.goal) }
        let cols: [UInt32] = [0xffd400, 0xe3342f, 0x8fd62a, 0x2563eb, 0xdb2777]
        for i in 0..<80 {
            particles.append(Particle(screen: true, x: Double.random(in: 0..<W), y: -20 - Double.random(in: 0..<160),
                                      vx: Double.random(in: -1.5..<1.5), vy: 2 + Double.random(in: 0..<4), g: 0.07,
                                      life: 120 + Double.random(in: 0..<40), t: 0, col: cols[i % cols.count], kind: .flake,
                                      len: 6 + Double.random(in: 0..<6), rot: Double.random(in: 0..<6), vr: Double.random(in: -0.2..<0.2)))
        }
    }
    private func fxBottle() {
        if !silent { Haptics.play(.bottle) }
        if calm { return }
        barPop = Date()
        let R = g.R
        for i in 0..<10 {
            let a = Double(i) / 10 * 6.283
            particles.append(Particle(screen: false, x: R.x, y: R.y - 30, vx: cos(a) * 4, vy: sin(a) * 4, g: 0, life: 18, t: 0,
                                      col: 0x8fd62a, kind: .dot, len: 4, rot: 0, vr: 0))
        }
    }
    private func stepParticles() {
        if particles.isEmpty { return }
        for i in particles.indices {
            particles[i].t += 1; particles[i].x += particles[i].vx; particles[i].y += particles[i].vy
            particles[i].vy += particles[i].g; particles[i].rot += particles[i].vr
        }
        particles.removeAll { $0.t >= $0.life }
    }

    // MARK: - values for the HUD and result

    var meters: Int { let d = JS.round(g.R.x / 10); return d.isFinite ? max(0, Int(d)) : 0 }
    /// the demo's goal is infinite: never turn that into an Int (it traps)
    var metersLeft: Int {
        let d = JS.round((g.c.goal - g.R.x) / 10)
        return d.isFinite ? max(0, Int(d)) : 0
    }
    var dyingStart: TimeInterval? { phase == .dying ? phaseT0 : nil }
    var stageIndex: Int? { if case .course(let n) = mode { return n }; return nil }
    var shakeOffset: CGSize {
        shake > 0 ? CGSize(width: Double.random(in: -0.5..<0.5) * shake, height: Double.random(in: -0.5..<0.5) * shake) : .zero
    }
}
