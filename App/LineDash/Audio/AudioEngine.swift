// Native replacement for the prototype's Web Audio code (`const AU=(()=>{...})()` in prototype/src.html).
// Graph:  BGM voices ─┐                       ┌─ master (on/off) ─ mainMixer ─ output
//                     └─ bgmBus (0.4 / 0.15) ─┤
//  SE pool (player → varispeed) ─┬─ seBus (0.8)┘
//  draw loop player ─────────────┘
// Volumes are never raised above the prototype's values (the owner dislikes loud sound).

import AVFoundation
import Foundation

enum BGM: String { case title, stage1, stage2, ex, endless }
enum SE: String { case button, start, drawLoop = "draw_loop", gameover, goal, hopping, inkGet = "ink_get", land, transform }

/// Moves a value toward a target like Web Audio's `setTargetAtTime` (exponential, time constant `tau`).
private struct Smooth {
    var value: Float
    var target: Float
    var tau: Double = 0.05
    init(_ v: Float) { value = v; target = v }
    var settled: Bool { value == target }
    mutating func set(_ t: Float, tau: Double) { target = t; self.tau = tau }
    mutating func jump(_ v: Float) { value = v; target = v }
    mutating func step(_ dt: Double) {
        guard value != target else { return }
        let k = Float(1 - exp(-dt / max(tau, 1e-4)))
        value += (target - value) * k
        if abs(target - value) < 1e-4 { value = target }
    }
}

/// A decoded BGM: only the loop region (file 0.5 s … 0.5 s + loop length), in `AudioEngine.format`.
private final class Track: @unchecked Sendable {
    let name: String
    let loop: AVAudioPCMBuffer
    var frames: Int64 { Int64(loop.frameLength) }
    var sampleRate: Double { loop.format.sampleRate }
    init(name: String, loop: AVAudioPCMBuffer) { self.name = name; self.loop = loop }
}

/// One playing BGM player node.
private final class Voice {
    let player = AVAudioPlayerNode()
    let track: Track
    /// Position inside the loop region (frames) at player sampleTime 0.
    let startPos: Int64
    var gain = Smooth(0)
    var removeAt: Double?        // host seconds; set when fading out
    init(track: Track, startPos: Int64) { self.track = track; self.startPos = startPos }

    /// Frames this player has rendered (in track frames), or nil if it has not started yet.
    func playedFrames() -> (frames: Int64, renderHost: UInt64)? {
        guard player.isPlaying, let rt = player.lastRenderTime, rt.isSampleTimeValid, rt.isHostTimeValid,
              let pt = player.playerTime(forNodeTime: rt), pt.sampleTime >= 0 else { return nil }
        let f = Int64(Double(pt.sampleTime) * track.sampleRate / pt.sampleRate)
        return (f, rt.hostTime)
    }
}

private final class SEVoice {
    let player = AVAudioPlayerNode()
    let varispeed = AVAudioUnitVarispeed()
    var busy = false
    var gen = 0
    var startedAt = 0.0
}

private struct Endless {
    var idx: Int                 // index into ENDL of the tune now playing
    var decoding = false
    var xf: (old: Voice, new: Voice, nextIdx: Int)?
}

/// Lets a value cross from the decode queue to the main queue (the buffers are not touched concurrently).
private struct Box<T>: @unchecked Sendable { let value: T }

@MainActor
final class AudioEngine {
    static let shared = AudioEngine()

    // MARK: constants (same as the prototype)
    private static let PAD = 0.5
    private static let LEN: [String: Double] = ["title": 38.4, "stage1": 46.82927, "stage2": 48, "ex": 40.42104,
                                                "endless1": 60, "endless2": 60, "endless3": 60, "endless4": 60]
    private static let ENDL = ["endless1", "endless2", "endless3", "endless4"]
    private static let XF = 3.75                 // cross-fade length = last two bars
    private static let LOOKAHEAD = 12.0          // start decoding the next endless tune this long before
    private static let BGM_VOL: Float = 0.4, BGM_DUCK: Float = 0.15, SE_VOL: Float = 0.8, DRAW_VOL: Float = 0.09
    private static let SE_POOL = 8
    private static let CACHE_MAX = 3             // decoded BGM kept in memory (~21 MB each for 60 s)
    private static let soundKey = "ld3-sound"
    nonisolated private static let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2)!

    // MARK: graph
    private var engine = AVAudioEngine()
    private var master = AVAudioMixerNode()
    private var bgmBus = AVAudioMixerNode()
    private var seBus = AVAudioMixerNode()
    private var drawPlayer = AVAudioPlayerNode()
    private var sePool: [SEVoice] = []

    // MARK: state
    private var started = false
    private var inBackground = false
    private var needsRebuild = false
    private var rebuildScheduled = false
    private var on: Bool
    private var masterGain: Smooth
    private var bgmGain = Smooth(AudioEngine.BGM_VOL)
    private var drawGain = Smooth(0)
    private var voices: [Voice] = []
    private var cur: Voice?
    private var curKey: BGM?
    private var wanted: BGM?
    private var token = 0
    private var endless: Endless?
    private var seBuf: [SE: AVAudioPCMBuffer] = [:]
    private var lastSE: [SE: Double] = [:]
    private var cache: [String: Track] = [:]
    private var cacheOrder: [String] = []
    private var waiters: [String: [(Track?) -> Void]] = [:]
    private let decodeQueue = DispatchQueue(label: "nazotterun.audio.decode", qos: .utility)
    private var timer: DispatchSourceTimer?
    private var timerInterval = 0.0
    private var lastTick = 0.0
    private var observers: [NSObjectProtocol] = []
    private var configObserver: NSObjectProtocol?

    private init() {
        let v = UserDefaults.standard.object(forKey: AudioEngine.soundKey) as? Bool ?? true
        on = v
        masterGain = Smooth(v ? 1 : 0)
    }

    // MARK: - public API

    /// Call once at launch. Music may start right away (no tap needed in the app).
    func start() {
        guard !started else { return }
        started = true
        configureSession()
        buildGraph()
        let nc = NotificationCenter.default
        observers.append(nc.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] n in
            let type = (n.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt).flatMap(AVAudioSession.InterruptionType.init)
            MainActor.assumeIsolated {
                // an interruption can stop players without an .ended ever arriving (ambient audio): rebuild on .began too
                if type == .began { self?.needsRebuild = true } else if type == .ended { self?.scheduleRebuild() }
            }
        })
        observers.append(nc.addObserver(forName: AVAudioSession.mediaServicesWereResetNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.configureSession()
                self?.scheduleRebuild()
            }
        })
        // Decode all SE up front (they are short), then start the draw loop.
        decodeQueue.async {
            var out: [SE: AVAudioPCMBuffer] = [:]
            for s in [SE.button, .start, .drawLoop, .gameover, .goal, .hopping, .inkGet, .land, .transform] {
                if let b = AudioEngine.decodeWhole(name: "se_" + s.rawValue, ext: "wav") { out[s] = b }
            }
            let box = Box(value: out)
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard let self = AudioEngine.sharedIfReady else { return }
                    self.seBuf = box.value
                    self.startDrawLoop()
                }
            }
        }
        if let w = wanted { bgm(w) }
    }

    var soundOn: Bool {
        get { on }
        set {
            on = newValue
            UserDefaults.standard.set(newValue, forKey: AudioEngine.soundKey)
            masterGain.set(newValue ? 1 : 0, tau: 0.03)
            updateTimer()
        }
    }

    /// Switch BGM. No-op if `key` is already playing (or loading).
    func bgm(_ key: BGM) {
        wanted = key
        guard started else { return }
        if needsRebuild && !inBackground { rebuild(); return }
        guard key != curKey else { return }
        switchTo(key, endlessIdx: 0)
    }

    func se(_ s: SE, vol: Double = 1, rate: Double = 1, gap: Double = 0) {
        if started, needsRebuild, !inBackground { rebuild() }
        guard started, on, engine.isRunning, let buf = seBuf[s], !sePool.isEmpty else { return }
        let t = AudioEngine.now()
        if gap > 0, t - (lastSE[s] ?? -9) < gap { return }
        lastSE[s] = t
        // Prefer an idle node; otherwise cut the oldest one.
        let v = sePool.first(where: { !$0.busy }) ?? sePool.min(by: { $0.startedAt < $1.startedAt })!
        v.gen += 1
        let g = v.gen
        if v.busy { v.player.stop() }   // only when cutting a sound that is still playing
        v.player.volume = Float(min(max(vol, 0), 1))
        v.varispeed.rate = Float(min(max(rate, 0.25), 4))
        v.busy = true
        v.startedAt = t
        v.player.scheduleBuffer(buf, at: nil, options: [], completionCallbackType: .dataPlayedBack) { [weak v] _ in
            DispatchQueue.main.async {
                MainActor.assumeIsolated { if let v, v.gen == g { v.busy = false } }
            }
        }
        v.player.play()
    }

    func draw(_ on: Bool) {
        drawGain.set(on ? AudioEngine.DRAW_VOL : 0, tau: on ? 0.02 : 0.05)
        updateTimer()
    }

    func duck(_ on: Bool) {
        bgmGain.set(on ? AudioEngine.BGM_DUCK : AudioEngine.BGM_VOL, tau: 0.15)
        updateTimer()
    }

    func appDidEnterBackground() {
        guard started, !inBackground else { return }
        inBackground = true
        // A cross-fade that has been scheduled but not started would lose its beat alignment
        // (host time keeps running while the engine is paused), so drop it; it is rescheduled later.
        if var e = endless, let xf = e.xf, xf.new.playedFrames() == nil {
            dropVoice(xf.new)
            e.xf = nil
            endless = e
        }
        engine.pause()
        stopTimer()
    }

    func appWillEnterForeground() {
        guard started, inBackground else { return }
        inBackground = false
        try? AVAudioSession.sharedInstance().setActive(true)
        if needsRebuild || !startEngine() { rebuild() }
        if engine.isRunning, !drawPlayer.isPlaying { startDrawLoop() }   // SE may have finished decoding while paused
        if let w = wanted, w != curKey { bgm(w) }
        lastTick = AudioEngine.now()
        updateTimer()
    }

    // MARK: - session / graph

    /// `shared` without touching it before `start()` from a background hop.
    private static var sharedIfReady: AudioEngine? { shared.started ? shared : nil }

    nonisolated private static func now() -> Double { AVAudioTime.seconds(forHostTime: mach_absolute_time()) }

    private func configureSession() {
        let s = AVAudioSession.sharedInstance()
        try? s.setCategory(.ambient, mode: .default, options: [])   // respects the silent switch, mixes with others
        try? s.setActive(true)
    }

    private func buildGraph() {
        let e = AVAudioEngine()
        let fmt = AudioEngine.format
        master = AVAudioMixerNode(); bgmBus = AVAudioMixerNode(); seBus = AVAudioMixerNode()
        drawPlayer = AVAudioPlayerNode()
        for n in [master, bgmBus, seBus, drawPlayer] as [AVAudioNode] { e.attach(n) }
        e.connect(master, to: e.mainMixerNode, format: fmt)
        e.connect(bgmBus, to: master, format: fmt)
        e.connect(seBus, to: master, format: fmt)
        e.connect(drawPlayer, to: seBus, format: fmt)
        sePool = (0..<AudioEngine.SE_POOL).map { _ in
            let v = SEVoice()
            e.attach(v.player); e.attach(v.varispeed)
            e.connect(v.player, to: v.varispeed, format: fmt)
            e.connect(v.varispeed, to: seBus, format: fmt)
            return v
        }
        master.outputVolume = masterGain.value
        bgmBus.outputVolume = bgmGain.value
        seBus.outputVolume = AudioEngine.SE_VOL
        drawPlayer.volume = drawGain.value
        engine = e

        if let o = configObserver { NotificationCenter.default.removeObserver(o) }
        configObserver = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: e, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.scheduleRebuild() }
        }
        e.prepare()
        if !inBackground { _ = startEngine() }
    }

    @discardableResult
    private func startEngine() -> Bool {
        if engine.isRunning { return true }
        do { try engine.start(); return true } catch { return false }
    }

    private func startDrawLoop() {
        guard engine.isRunning, let b = seBuf[.drawLoop] else { return }
        drawPlayer.stop()
        drawPlayer.volume = drawGain.value
        drawPlayer.scheduleBuffer(b, at: nil, options: .loops, completionHandler: nil)
        drawPlayer.play()
    }

    /// Coalesce bursts of interruption / route / configuration notifications into one rebuild.
    private func scheduleRebuild() {
        guard started else { return }
        if inBackground { needsRebuild = true; return }
        guard !rebuildScheduled else { return }
        rebuildScheduled = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.rebuildScheduled = false
                if self.inBackground { self.needsRebuild = true } else { self.rebuild() }
            }
        }
    }

    /// Throw the engine away and build a fresh one, then restart the draw loop and the current BGM
    /// (endless restarts on the tune that was playing).
    private func rebuild() {
        needsRebuild = false
        let key = curKey ?? wanted
        let idx = endless?.idx ?? 0
        token += 1
        for v in voices { v.player.stop() }
        voices.removeAll(); cur = nil; endless = nil; curKey = nil
        engine.stop()
        try? AVAudioSession.sharedInstance().setActive(true)
        buildGraph()
        guard engine.isRunning else { needsRebuild = true; return }
        startDrawLoop()
        if let key { switchTo(key, endlessIdx: idx) }
        updateTimer()
    }

    // MARK: - BGM

    private func switchTo(_ key: BGM, endlessIdx: Int) {
        curKey = key
        token += 1
        let my = token
        endless = nil
        for v in voices where v.removeAt == nil { fadeOut(v) }
        cur = nil
        let name = key == .endless ? AudioEngine.ENDL[endlessIdx] : key.rawValue
        loadTrack(name) { [weak self] track in
            guard let self, my == self.token else { return }
            guard let track else { self.curKey = nil; return }      // failed: allow a retry later
            if !self.inBackground { self.startEngine() }
            guard self.engine.isRunning else { self.curKey = nil; return }   // paused: retried on foreground
            let v = self.makeVoice(track, startPos: 0)
            v.player.scheduleBuffer(track.loop, at: nil, options: .loops, completionHandler: nil)
            v.gain.set(1, tau: 0.05)
            v.player.play()
            self.cur = v
            if key == .endless { self.endless = Endless(idx: endlessIdx) }
            self.updateTimer()
        }
        updateTimer()
    }

    private func makeVoice(_ track: Track, startPos: Int64) -> Voice {
        let v = Voice(track: track, startPos: startPos)
        engine.attach(v.player)
        engine.connect(v.player, to: bgmBus, format: track.loop.format)
        v.player.volume = 0
        voices.append(v)
        return v
    }

    private func fadeOut(_ v: Voice) {
        if v.playedFrames() == nil { dropVoice(v); return }      // not started yet: just remove
        v.gain.set(0, tau: 0.08)
        v.removeAt = AudioEngine.now() + 0.5
    }

    private func dropVoice(_ v: Voice) {
        v.player.stop()
        if v.player.engine != nil { engine.detach(v.player) }
        voices.removeAll { $0 === v }
        if cur === v { cur = nil }
    }

    /// Endless: every 60 s loop, overlap the last two bars of the current tune with the last two bars of the
    /// next one, beat-aligned, with linear cross-fade. Runs from the timer.
    private func endlessTick() {
        guard var e = endless, engine.isRunning else { return }
        let my = token
        if let xf = e.xf {
            // Cross-fade progress is measured in the new player's own rendered samples, so it stays
            // locked to the audio even if the timer is late or the engine was paused mid-fade.
            let p: Float
            if let pf = xf.new.playedFrames() {
                p = Float(min(1, Double(pf.frames) / (AudioEngine.XF * xf.new.track.sampleRate)))
            } else { p = 0 }
            xf.new.gain.jump(p)
            xf.old.gain.jump(1 - p)
            if p >= 1 {
                dropVoice(xf.old)
                e.xf = nil
                e.idx = xf.nextIdx
                cur = xf.new
            }
            endless = e
            return
        }
        guard let c = cur, let played = c.playedFrames() else { return }
        let sr = c.track.sampleRate
        let loopFrames = c.track.frames
        let xfFrames = Int64((AudioEngine.XF * sr).rounded())
        let pos = (c.startPos + played.frames) % loopFrames
        // Frames until the current tune reaches "loop end - 3.75 s" (always the upcoming one).
        var rem = loopFrames - xfFrames - pos
        if rem < 0 { rem += loopFrames }
        let renderSec = AVAudioTime.seconds(forHostTime: played.renderHost)
        let untilAt = Double(rem) / sr - (AudioEngine.now() - renderSec)   // seconds from now
        guard untilAt <= AudioEngine.LOOKAHEAD else { return }
        // Too close to the boundary to schedule safely: let this round pass and stay on the
        // current tune (same as the prototype's "not ready in time").
        guard untilAt >= 0.1 else { return }

        let nextIdx = (e.idx + 1) % AudioEngine.ENDL.count
        let nextName = AudioEngine.ENDL[nextIdx]
        guard let next = cache[nextName] else {
            if !e.decoding {
                e.decoding = true
                endless = e
                loadTrack(nextName) { [weak self] _ in
                    guard let self, self.token == my, var e2 = self.endless else { return }
                    e2.decoding = false
                    self.endless = e2
                }
            }
            return
        }
        touchCache(nextName)
        // New tune starts at file offset 0.5 + 60 - 3.75 s (= its own last two bars), exactly when the
        // current tune reaches the same point. Schedule its tail, then its loop region looping forever.
        let nxf = Int64((AudioEngine.XF * next.sampleRate).rounded())
        guard let tail = AudioEngine.slice(next.loop, from: next.frames - nxf, count: nxf) else { return }
        let v = makeVoice(next, startPos: next.frames - nxf)
        v.player.scheduleBuffer(tail, at: nil, options: [], completionHandler: nil)
        v.player.scheduleBuffer(next.loop, at: nil, options: .loops, completionHandler: nil)
        v.gain.jump(0)
        let atHost = played.renderHost + AVAudioTime.hostTime(forSeconds: Double(rem) / sr)
        v.player.play(at: AVAudioTime(hostTime: atHost))
        e.xf = (old: c, new: v, nextIdx: nextIdx)
        endless = e
    }

    // MARK: - decoding / cache

    private func loadTrack(_ name: String, _ done: @escaping (Track?) -> Void) {
        if let t = cache[name] { touchCache(name); done(t); return }
        if waiters[name] != nil { waiters[name]!.append(done); return }
        waiters[name] = [done]
        let len = AudioEngine.LEN[name] ?? 0
        decodeQueue.async {
            let t = AudioEngine.decodeLoop(name: name, len: len)
            let box = Box(value: t)
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    let me = AudioEngine.shared
                    if let t = box.value { me.store(t) }
                    let ws = me.waiters.removeValue(forKey: name) ?? []
                    for w in ws { w(box.value) }
                }
            }
        }
    }

    private func touchCache(_ name: String) {
        cacheOrder.removeAll { $0 == name }
        cacheOrder.append(name)
    }

    private func store(_ t: Track) {
        cache[t.name] = t
        touchCache(t.name)
        // Evict least-recently-used tracks (players still holding a buffer keep it alive by themselves).
        while cacheOrder.count > AudioEngine.CACHE_MAX {
            cache.removeValue(forKey: cacheOrder.removeFirst())
        }
    }

    nonisolated private static func decodeWhole(name: String, ext: String) -> AVAudioPCMBuffer? {
        guard let url = Bundle.main.url(forResource: name, withExtension: ext, subdirectory: "audio"),
              let file = try? AVAudioFile(forReading: url) else { return nil }
        let cap = AVAudioFrameCount(max(file.length, 1)) + 4096
        guard let raw = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: cap) else { return nil }
        // Read until EOF (mp3 lengths are estimates).
        while raw.frameLength < cap {
            guard let chunk = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: min(65536, cap - raw.frameLength)) else { return nil }
            do { try file.read(into: chunk) } catch { break }
            if chunk.frameLength == 0 { break }
            append(chunk, to: raw)
        }
        guard raw.frameLength > 0 else { return nil }
        return conform(raw)
    }

    /// Decode a BGM file and keep only its loop region (0.5 s … 0.5 s + len).
    nonisolated private static func decodeLoop(name: String, len: Double) -> Track? {
        guard len > 0, let whole = decodeWhole(name: name, ext: "mp3") else { return nil }
        let sr = whole.format.sampleRate
        let start = Int64((PAD * sr).rounded())
        let count = min(Int64((len * sr).rounded()), Int64(whole.frameLength) - start)
        guard count > 0, let loop = slice(whole, from: start, count: count) else { return nil }
        return Track(name: name, loop: loop)
    }

    nonisolated private static func append(_ src: AVAudioPCMBuffer, to dst: AVAudioPCMBuffer) {
        guard let s = src.floatChannelData, let d = dst.floatChannelData else { return }
        let n = Int(min(src.frameLength, dst.frameCapacity - dst.frameLength))
        let off = Int(dst.frameLength)
        for ch in 0..<Int(src.format.channelCount) {
            if src.format.isInterleaved { break }
            (d[ch] + off).update(from: s[ch], count: n)
        }
        dst.frameLength += AVAudioFrameCount(n)
    }

    nonisolated private static func slice(_ src: AVAudioPCMBuffer, from: Int64, count: Int64) -> AVAudioPCMBuffer? {
        guard from >= 0, count > 0, from + count <= Int64(src.frameLength),
              let out = AVAudioPCMBuffer(pcmFormat: src.format, frameCapacity: AVAudioFrameCount(count)),
              let s = src.floatChannelData, let d = out.floatChannelData else { return nil }
        for ch in 0..<Int(src.format.channelCount) {
            d[ch].update(from: s[ch] + Int(from), count: Int(count))
        }
        out.frameLength = AVAudioFrameCount(count)
        return out
    }

    /// Convert to the engine's common format (44.1 kHz stereo float, non-interleaved) if needed.
    nonisolated private static func conform(_ buf: AVAudioPCMBuffer) -> AVAudioPCMBuffer? {
        let fmt = format
        if buf.format == fmt { return buf }
        guard let conv = AVAudioConverter(from: buf.format, to: fmt) else { return nil }
        let ratio = fmt.sampleRate / buf.format.sampleRate
        let cap = AVAudioFrameCount(Double(buf.frameLength) * ratio) + 4096
        guard let out = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: cap) else { return nil }
        final class Fed: @unchecked Sendable { var done = false }
        let fed = Fed()
        var err: NSError?
        let status = conv.convert(to: out, error: &err) { _, outStatus in
            if fed.done { outStatus.pointee = .endOfStream; return nil }
            fed.done = true
            outStatus.pointee = .haveData
            return buf
        }
        return status == .error || out.frameLength == 0 ? nil : out
    }

    // MARK: - timer (gain smoothing + endless sequencing)

    private func tick() {
        let t = AudioEngine.now()
        let dt = min(max(t - lastTick, 0), 0.1)
        lastTick = t
        masterGain.step(dt); master.outputVolume = masterGain.value
        bgmGain.step(dt); bgmBus.outputVolume = bgmGain.value
        drawGain.step(dt); drawPlayer.volume = drawGain.value
        endlessTick()
        let inXF = endless?.xf
        for v in voices {
            if let xf = inXF, v === xf.old || v === xf.new { v.player.volume = v.gain.value; continue }
            v.gain.step(dt)
            v.player.volume = v.gain.value
        }
        for v in voices where (v.removeAt ?? .infinity) <= t { dropVoice(v) }
        updateTimer()
    }

    /// 60 Hz while anything is moving, 4 Hz while endless just waits for its next cross-fade, off otherwise.
    private func updateTimer() {
        guard started, !inBackground else { return }
        let busy = !masterGain.settled || !bgmGain.settled || !drawGain.settled || endless?.xf != nil
            || voices.contains { !$0.gain.settled || $0.removeAt != nil }
        let want = busy ? 1.0 / 60 : (endless != nil ? 0.25 : 0)
        if want == timerInterval, timer != nil || want == 0 { return }
        stopTimer()
        guard want > 0 else { return }
        if lastTick == 0 || AudioEngine.now() - lastTick > 0.5 { lastTick = AudioEngine.now() }
        let tm = DispatchSource.makeTimerSource(queue: .main)
        tm.schedule(deadline: .now() + want, repeating: want, leeway: .milliseconds(busy ? 2 : 20))
        tm.setEventHandler { [weak self] in MainActor.assumeIsolated { self?.tick() } }
        tm.resume()
        timer = tm
        timerInterval = want
    }

    private func stopTimer() {
        timer?.cancel()
        timer = nil
        timerInterval = 0
    }
}

// MARK: - sound for replay videos

/// What the game asks of the sound: the live engine, or the log a replay export keeps.
@MainActor
protocol SoundSink: AnyObject {
    func bgm(_ key: BGM)
    func se(_ s: SE, vol: Double, rate: Double, gap: Double)
    func draw(_ on: Bool)
    func duck(_ on: Bool)
}
extension SoundSink {
    func se(_ s: SE, vol: Double) { se(s, vol: vol, rate: 1, gap: 0) }
}
extension AudioEngine: SoundSink {}

/// Every sound of a replay with its time in the video (seconds), mixed into the video's audio track afterwards.
struct ReplaySoundScore: Sendable {
    var bgm: BGM? = nil
    var se: [(t: Double, s: SE, vol: Double, rate: Double)] = []
    var draw: [(t: Double, on: Bool)] = []
    var duck: [(t: Double, on: Bool)] = []
}

@MainActor
final class ReplaySoundLog: SoundSink {
    /// the video time of the frame being simulated; set by the exporter before each tick
    var time = 0.0
    private(set) var score = ReplaySoundScore()
    private var lastSE: [SE: Double] = [:]
    private var drawOn = false
    func bgm(_ key: BGM) { score.bgm = key }
    func se(_ s: SE, vol: Double, rate: Double, gap: Double) {
        if gap > 0, time - (lastSE[s] ?? -9) < gap { return }
        lastSE[s] = time
        score.se.append((time, s, vol, rate))
    }
    func draw(_ on: Bool) { if on != drawOn { drawOn = on; score.draw.append((time, on)) } }
    func duck(_ on: Bool) { score.duck.append((time, on)) }
}

extension AudioEngine {
    /// Mixes `score` the way the live graph does (same volumes) and writes an AAC file of `duration` seconds.
    nonisolated static func renderReplayAudio(_ score: ReplaySoundScore, duration: Double, to url: URL) -> Bool {
        let sr = format.sampleRate
        let n = Int((duration * sr).rounded(.up))
        guard n > 0 else { return false }
        var L = [Float](repeating: 0, count: n), R = [Float](repeating: 0, count: n)

        // a gain that follows on/off switches like Smooth (setTargetAtTime)
        func gains(_ sw: [(t: Double, on: Bool)], off: Float, on: Float, start: Float, tauOn: Double, tauOff: Double) -> [Float] {
            var g = [Float](repeating: 0, count: n)
            var v = start, target = start, tau = tauOff, i = 0
            for k in 0..<n {
                while i < sw.count && Int(sw[i].t * sr) <= k { target = sw[i].on ? on : off; tau = sw[i].on ? tauOn : tauOff; i += 1 }
                v += (target - v) * Float(1 - exp(-1 / (sr * tau)))
                g[k] = v
            }
            return g
        }

        // BGM (bgmBus 0.4, ducked to 0.15 on the result)
        if let key = score.bgm, let tr = decodeLoop(name: key.rawValue, len: LEN[key.rawValue] ?? 0), let ch = tr.loop.floatChannelData {
            let g = gains(score.duck, off: BGM_VOL, on: BGM_DUCK, start: BGM_VOL, tauOn: 0.15, tauOff: 0.15)
            let len = Int(tr.loop.frameLength), two = tr.loop.format.channelCount > 1
            for k in 0..<n { let j = k % len; L[k] += ch[0][j] * g[k]; R[k] += (two ? ch[1][j] : ch[0][j]) * g[k] }
        }
        var bufs: [SE: AVAudioPCMBuffer] = [:]
        func buf(_ s: SE) -> AVAudioPCMBuffer? {
            if let b = bufs[s] { return b }
            let b = decodeWhole(name: "se_" + s.rawValue, ext: "wav"); bufs[s] = b; return b
        }
        // draw loop (0.09, through the SE bus 0.8)
        if !score.draw.isEmpty, let b = buf(.drawLoop), let ch = b.floatChannelData, b.frameLength > 0 {
            let g = gains(score.draw, off: 0, on: DRAW_VOL, start: 0, tauOn: 0.02, tauOff: 0.05)
            let len = Int(b.frameLength), two = b.format.channelCount > 1
            for k in 0..<n where g[k] > 1e-5 {
                let j = k % len, a = g[k] * SE_VOL
                L[k] += ch[0][j] * a; R[k] += (two ? ch[1][j] : ch[0][j]) * a
            }
        }
        // one-shots (player volume x SE bus 0.8; varispeed = resampling)
        for e in score.se {
            guard let b = buf(e.s), let ch = b.floatChannelData, b.frameLength > 1 else { continue }
            let len = Int(b.frameLength), two = b.format.channelCount > 1
            let a = Float(min(max(e.vol, 0), 1)) * SE_VOL, rate = min(max(e.rate, 0.25), 4)
            let k0 = Int(e.t * sr)
            var pos = 0.0, k = k0
            while k < n {
                let j = Int(pos)
                if j + 1 >= len { break }
                let f = Float(pos - Double(j))
                if k >= 0 {
                    L[k] += (ch[0][j] + (ch[0][j + 1] - ch[0][j]) * f) * a
                    let r = two ? ch[1] : ch[0]
                    R[k] += (r[j] + (r[j + 1] - r[j]) * f) * a
                }
                pos += rate; k += 1
            }
        }

        try? FileManager.default.removeItem(at: url)
        let settings: [String: Any] = [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: sr, AVNumberOfChannelsKey: 2, AVEncoderBitRateKey: 128_000]
        guard let file = try? AVAudioFile(forWriting: url, settings: settings, commonFormat: .pcmFormatFloat32, interleaved: false) else { return false }
        let chunk = 16384
        var k = 0
        while k < n {
            let m = min(chunk, n - k)
            guard let out = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(m)), let d = out.floatChannelData else { return false }
            for i in 0..<m { d[0][i] = min(max(L[k + i], -1), 1); d[1][i] = min(max(R[k + i], -1), 1) }
            out.frameLength = AVAudioFrameCount(m)
            do { try file.write(from: out) } catch { return false }
            k += m
        }
        return true
    }
}
