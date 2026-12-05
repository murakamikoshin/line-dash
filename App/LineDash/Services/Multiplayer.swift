import GameKit
import Observation
import LineDashCore

/// "みんなで遊ぶ" over Game Center real-time matches. A port of the prototype's NET + MP (prototype/add/add.js):
/// everyone publishes one small state object; the host's object also carries the chosen stage and the round number.
/// Rooms: a 4-digit code used as the Game Center player group, so only people with the same code meet. Up to 4 people.
@MainActor
@Observable
final class Multiplayer: NSObject, GKMatchDelegate {
    static let shared = Multiplayer()
    static let maxPlayers = 4

    /// What each player publishes (the prototype's presence object).
    struct State: Codable, Equatable {
        var n = ""            // name
        var h = 0             // 1 = host
        var rd = 0            // round
        var ph = "lobby"      // host: lobby / go
        var st = 0            // host: stage
        var x: Double? = nil  // runner position
        var y: Double? = nil
        var f: Double? = nil  // finish time (s)
        var d = 0             // deaths this round
        var l: [Int]? = nil   // newest pieces of my line: ax,ay,bx,by,...
    }
    enum Phase { case off, searching, lobby, race, done }

    private(set) var phase: Phase = .off
    private(set) var code = ""
    private(set) var isHost = false
    private(set) var round = 0
    var stage = 0 { didSet { if isHost && phase == .lobby && oldValue != stage { me.st = stage; publish(reliable: true) } } }
    private(set) var me = State()
    private(set) var peers: [String: State] = [:]       // gamePlayerID -> state
    private(set) var message: String? = nil
    /// smoothed positions of the others for drawing
    @ObservationIgnored var ghost: [String: (x: Double, y: Double)] = [:]
    private var match: GKMatch? = nil
    private var lastSent = Date.distantPast
    private var generation = 0                 // tells a stale matchmaking answer from the current one
    private var heartbeat: Timer? = nil
    /// 0000-9999 -> a non-zero Game Center player group
    private func group(_ c: String) -> Int { 10_000 + (Int(c) ?? 0) }

    var onBegin: (() -> Void)?            // host started a round (or a guest saw it)
    var onBackToLobby: (() -> Void)?

    var authenticated: Bool { GKLocalPlayer.local.isAuthenticated }

    // MARK: room

    func create() { join(code: String(1000 + Int.random(in: 0..<9000)), host: true) }

    func join(code c: String, host: Bool) {
        guard authenticated else { message = String(localized: "みんなで遊ぶには Game Center にサインインしてください"); return }
        guard !GKLocalPlayer.local.isMultiplayerGamingRestricted else { message = String(localized: "この端末では、みんなで遊ぶが制限されています"); return }
        leave()
        generation += 1
        let gen = generation
        code = c; isHost = host; round = 0; phase = .searching; message = nil
        me = State(n: GKLocalPlayer.local.displayName, h: host ? 1 : 0, rd: 0, ph: "lobby", st: stage)
        let req = GKMatchRequest()
        req.minPlayers = 2
        req.maxPlayers = Self.maxPlayers
        req.playerGroup = group(c)
        GKMatchmaker.shared().findMatch(for: req) { [weak self] m, err in
            Task { @MainActor in
                guard let self, self.generation == gen, self.phase == .searching else { m?.disconnect(); return }
                if let m { self.attach(m) } else {
                    self.phase = .off
                    self.message = err == nil ? nil : String(localized: "つながらなかった。もう一度ためしてください")
                }
            }
        }
    }

    private func attach(_ m: GKMatch) {
        match = m
        m.delegate = self
        phase = .lobby
        publish(reliable: true)
        keepFilling()
        // the host repeats its state in the lobby so late joiners and returning guests see it
        heartbeat?.invalidate()
        heartbeat = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { if let self, self.phase == .lobby || self.phase == .done { self.publish(reliable: true) } }
        }
    }

    /// While in the lobby, let more people with the same code join (up to 4).
    /// Only the host lets more people in, one request at a time, until the room is full or the round starts.
    private func keepFilling() {
        guard isHost, !filling, let m = match, phase == .lobby, m.players.count + 1 < Self.maxPlayers else { return }
        filling = true
        let req = GKMatchRequest()
        req.minPlayers = 2
        req.maxPlayers = Self.maxPlayers
        req.playerGroup = group(code)
        GKMatchmaker.shared().addPlayers(to: m, matchRequest: req) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.filling = false
                self.publish(reliable: true)
                self.keepFilling()
            }
        }
    }
    private var filling = false

    func leave() {
        generation += 1
        heartbeat?.invalidate(); heartbeat = nil
        filling = false
        if phase == .searching || phase == .lobby { GKMatchmaker.shared().cancel() }
        if let m = match { GKMatchmaker.shared().finishMatchmaking(for: m) }
        match?.disconnect()
        match = nil
        peers = [:]; ghost = [:]
        phase = .off
    }

    var hostPresent: Bool { isHost || peers.values.contains { $0.h == 1 } }
    var playerCount: Int { peers.count + 1 }

    // MARK: rounds

    func hostStart() {
        guard isHost else { return }
        GKMatchmaker.shared().cancel()   // no one joins in the middle of a round
        filling = false
        round += 1
        me.rd = round; me.ph = "go"; me.st = stage
        begin()
        publish(reliable: true)
    }

    func hostBackToLobby() {
        guard isHost else { return }
        me.ph = "lobby"
        phase = .lobby
        publish(reliable: true)
        keepFilling()
        // the host repeats its state in the lobby so late joiners and returning guests see it
        heartbeat?.invalidate()
        heartbeat = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { if let self, self.phase == .lobby || self.phase == .done { self.publish(reliable: true) } }
        }
    }

    private func begin() {
        phase = .race
        me.f = nil; me.d = 0; me.x = nil; me.y = nil; me.l = nil
        ghost = [:]
        onBegin?()
    }

    /// Called by the race every frame; sends at most every 150 ms.
    func sendRace(_ g: Game) {
        guard phase == .race || phase == .done, Date().timeIntervalSince(lastSent) >= 0.15 else { return }
        var l: [Int] = []
        for s in g.segs.reversed() {
            if s.bx < g.R.x - 500 || l.count >= 60 { break }
            l += [Int(s.ax.rounded()), Int(s.ay.rounded()), Int(s.bx.rounded()), Int(s.by.rounded())]
        }
        me.x = g.R.x; me.y = g.R.y; me.l = l; me.rd = round
        publish(reliable: false)
    }

    func finished(time: Double) { me.f = (time * 100).rounded() / 100; phase = .done; publish(reliable: true) }
    func died() { me.d += 1; publish(reliable: true) }

    private func publish(reliable: Bool) {
        lastSent = Date()
        guard let m = match, let data = try? JSONEncoder().encode(me) else { return }
        try? m.sendData(toAllPlayers: data, with: reliable ? .reliable : .unreliable)
    }

    // MARK: GKMatchDelegate

    nonisolated func match(_ match: GKMatch, didReceive data: Data, fromRemotePlayer player: GKPlayer) {
        guard let st = try? JSONDecoder().decode(State.self, from: data) else { return }
        let id = player.gamePlayerID
        Task { @MainActor in self.received(st, from: id) }
    }

    nonisolated func match(_ match: GKMatch, player: GKPlayer, didChange state: GKPlayerConnectionState) {
        let id = player.gamePlayerID
        Task { @MainActor in
            if state == .disconnected {
                let wasHost = self.peers[id]?.h == 1
                self.peers[id] = nil; self.ghost[id] = nil
                if wasHost && !self.isHost {
                    self.leave()
                    self.message = String(localized: "ホストが部屋を抜けました")
                    self.onBackToLobby?()
                } else if self.isHost { self.keepFilling() }
            }
            else { self.publish(reliable: true) }   // someone new: tell them who we are
        }
    }

    private func received(_ st: State, from id: String) {
        peers[id] = st
        guard !isHost, st.h == 1 else { return }
        if st.st >= 0 && st.st < Stages.allCount { stage = st.st }
        if st.ph == "go" && st.rd > round { round = st.rd; begin(); return }
        if st.ph == "lobby" && (phase == .done || phase == .race) { phase = .lobby; onBackToLobby?() }
    }

    // MARK: drawing / results

    /// Colours of the others: red, blue, green, orange, purple in this order, skipping my own runner's colour family.
    func colors(mySkinFamily: String) -> [String: UInt32] {
        let pal: [(String, UInt32)] = [("red", 0xe11d48), ("blue", 0x2563eb), ("green", 0x16a34a), ("orange", 0xf59e0b), ("purple", 0x7c3aed)]
        let use = pal.filter { $0.0 != mySkinFamily }.map(\.1)
        var out: [String: UInt32] = [:]
        for (i, id) in peers.keys.sorted().enumerated() { out[id] = use[i % use.count] }
        return out
    }

    /// The others of this round, eased toward their last reported position (called once per drawn frame).
    func ghostsForDrawing(mySkinFamily: String) -> [GameRenderer.Ghost] {
        guard phase == .race || phase == .done else { return [] }
        let cols = colors(mySkinFamily: mySkinFamily)
        var out: [GameRenderer.Ghost] = []
        for (id, s) in peers where s.rd == round {
            guard let x = s.x, let y = s.y else { continue }
            var g = ghost[id] ?? (x, y)
            g.x += (x - g.x) * 0.2; g.y += (y - g.y) * 0.2
            ghost[id] = g
            let line = (s.l ?? []).count <= 240 ? (s.l ?? []) : []
            out.append(GameRenderer.Ghost(x: g.x, y: g.y, color: cols[id] ?? 0xe11d48, name: String(s.n.prefix(8)), line: line))
        }
        return out
    }

    struct Row: Identifiable { let id: String; let name: String; let me: Bool; let host: Bool; let finish: Double?; let x: Double; let deaths: Int }
    func rows(inRound: Bool) -> [Row] {
        var r = [Row(id: "me", name: me.n, me: true, host: isHost, finish: me.f, x: me.x ?? 0, deaths: me.d)]
        for (id, s) in peers where !inRound || s.rd == round {
            r.append(Row(id: id, name: String(s.n.prefix(12)), me: false, host: s.h == 1, finish: s.f, x: s.x ?? 0, deaths: s.d))
        }
        return r.sorted { a, b in
            switch (a.finish, b.finish) {
            case let (x?, y?): return x < y
            case (.some, .none): return true
            case (.none, .some): return false
            default: return a.x > b.x
            }
        }
    }
}
