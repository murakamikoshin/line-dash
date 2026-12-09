import CloudKit
import Foundation
import Observation
import LineDashCore

/// 100人バトル: 100 runners race the same course to the goal. A fall costs a short wait, then you go on from just before
/// the spot (with room to get past it). Fastest to the goal wins; whoever has not arrived after 3 minutes is ranked by distance.
/// There are not enough players yet to fill 100 seats at the same moment, so the others are recordings:
/// runs other players made on the same course (CloudKit public database), and CPU runs (the human-like bots) for the empty seats.
/// On screen everyone is shown the same way (a nickname, no "CPU" mark) — Koshin's call.
/// Everything runs on one clock: the engine frames of the run plus the time spent waiting after falls.
struct BattleGhost {
    var name: String
    var cpu: Bool
    var pts: [Int32]          // x, y, x, y, ... one pair every `step` clock frames; y == hidden while waiting after a fall
    var end: Int              // clock frame of the goal (or of the end of the recording)
    var finished: Bool
    var finalX: Double

    static let step = 6
    static let hidden = Int32.min

    /// position at a clock frame; nil while waiting after a fall, and once past the goal
    func at(_ frame: Int) -> (x: Double, y: Double)? {
        guard frame < end, pts.count >= 2 else { return nil }
        let n = pts.count / 2
        let f = Double(frame) / Double(Self.step)
        let i = min(n - 1, Int(f)), j = min(n - 1, i + 1), u = f - Double(i)
        guard pts[2 * i + 1] != Self.hidden else { return nil }
        if pts[2 * j + 1] == Self.hidden || j == i { return (Double(pts[2 * i]), Double(pts[2 * i + 1])) }
        let x = Double(pts[2 * i]) + (Double(pts[2 * j]) - Double(pts[2 * i])) * u
        let y = Double(pts[2 * i + 1]) + (Double(pts[2 * j + 1]) - Double(pts[2 * i + 1])) * u
        return (x, y)
    }
    /// how far it had got by a clock frame (for the live rank)
    func x(at frame: Int) -> Double {
        if frame >= end { return finished ? .infinity : finalX }
        let n = pts.count / 2
        var i = min(n - 1, frame / Self.step)
        while i > 0 && pts[2 * i + 1] == Self.hidden { i -= 1 }   // waiting: still where it fell
        return n > 0 ? Double(pts[2 * i]) : 0
    }

    var data: Data { pts.withUnsafeBufferPointer { Data(buffer: $0) } }
    static func pts(from d: Data) -> [Int32] {
        let n = d.count / 4
        var out = [Int32](repeating: 0, count: n)
        _ = out.withUnsafeMutableBytes { d.copyBytes(to: $0, count: n * 4) }
        return out
    }
}

/// the rules every runner (me, recordings, CPU) plays by
enum BattleRules {
    static let goalMeters = 1500.0
    static let limit = 60 * 180          // 3 minutes of clock
    static let wait = 150                // frames from a fall until the runner is back (the fall + "復活まで 2, 1")
    static func respawn(_ g: Game) { g.respawn(back: 260, clear: 320, pitRunUp: 450, bigPitRunUp: 900) }
}

@MainActor
@Observable
final class Battle {
    static let shared = Battle()
    nonisolated static let seats = 100
    /// a fixed pool of courses (all checked: 95+ of 99 CPU runners reach the goal), so the runs of other players pile up on them
    static let poolSize = 20
    static func seed(_ k: Int) -> Int { 7_000_001 + k }

    enum Phase { case off, gathering, ready, race, done }
    private(set) var phase: Phase = .off
    private(set) var seed = Battle.seed(0)
    private(set) var ghosts: [BattleGhost] = []
    private(set) var humans = 0
    private(set) var botsReady = 0
    /// seats filled so far (the lobby counter): people drop in one by one / a few at once, not all in a flash
    var count: Int { phase == .gathering ? min(Self.seats, shown) : ghosts.count + 1 }
    /// the lobby counter as shown; it never reaches 100 before the runs are really ready
    private(set) var shown = 1

    /// my run, for the others' future battles
    @ObservationIgnored private var track: [Int32] = []
    @ObservationIgnored private var gen = 0
    @ObservationIgnored var onReady: (() -> Void)?

    // MARK: gathering

    func prepare() {
        gen += 1
        let g = gen
        phase = .gathering
        ghosts = []; humans = 0; botsReady = 0; track = []; shown = 1
        seed = Self.seed(Int.random(in: 0..<Self.poolSize))
        let s = seed
        let arrivals = Self.arrivals()
        // the counter: follows the made-up arrival times, but holds at 99 until the runs are worked out
        let counter = Task { @MainActor in
            let t0 = Date()
            for (k, t) in arrivals.enumerated() {
                let wait = t - Date().timeIntervalSince(t0)
                if wait > 0 { try? await Task.sleep(nanoseconds: UInt64(wait * 1e9)) }
                guard g == self.gen, self.phase == .gathering else { return }
                let n = k + 2   // me + the k+1 who came
                while n >= Self.seats && self.ghosts.count < Self.seats - 1 {
                    try? await Task.sleep(nanoseconds: 100_000_000)
                    guard g == self.gen, self.phase == .gathering else { return }
                }
                self.shown = n
            }
        }
        Task { @MainActor in
            // the others' runs and the CPU runs are fetched / worked out at the same time; CPU fills what the others leave
            let peopleTask = Task { await BattleCloud.fetch(seed: s, limit: Self.seats - 1) }
            Task { @MainActor in
                let p = await peopleTask.value
                if g == self.gen && self.phase == .gathering { self.humans = p.count }
            }
            let bots = await BattleBots.make(seed: s, count: Self.seats - 1) { [weak self] _ in
                guard let self, g == self.gen, self.phase == .gathering else { return }
                self.botsReady += 1
            }
            let people = await peopleTask.value
            guard g == gen else { return }
            humans = people.count
            ghosts = people + bots.prefix(max(0, Self.seats - 1 - people.count))
            botsReady = Self.seats
            await counter.value
            try? await Task.sleep(nanoseconds: 900_000_000)   // let "100 / 100" show for a moment
            guard g == gen else { return }
            phase = .ready
            onReady?()
        }
    }

    /// when each of the 99 others turns up (seconds from opening the lobby): a few are already waiting,
    /// the rest come at uneven gaps (some together, some pauses), a little slower toward the end; 7–12 s in all
    static func arrivals() -> [Double] {
        let others = seats - 1
        let already = Int.random(in: 4...14)
        let total = Double.random(in: 7...12)
        var gaps: [Double] = []
        for k in 0..<(others - already) {
            var gap = -log(Double.random(in: 0.0001..<1))          // random, uneven gaps
            if Double.random(in: 0..<1) < 0.15 { gap *= 0.05 }        // a few at once
            if k >= others - already - 8 { gap *= 1.7 }               // the last ones take a bit longer
            gaps.append(gap)
        }
        let sum = gaps.reduce(0, +)
        var t = 0.35, out = [Double](repeating: 0.35, count: already)
        for gap in gaps { t += gap / sum * total; out.append(t) }
        return out
    }

    func cancel() { gen += 1; phase = .off; ghosts = []; track = [] }
    func began() { phase = .race; track = [] }

    // MARK: during the race

    /// called every display frame of the run: keeps my position every 6 clock frames (hidden while waiting after a fall)
    func follow(_ g: Game, clock: Int, waiting: Bool) {
        guard phase == .race else { return }
        let i = clock / BattleGhost.step
        while track.count / 2 <= i {
            track.append(Int32(clamping: Int(g.R.x.rounded())))
            track.append(waiting ? BattleGhost.hidden : Int32(clamping: Int(g.R.y.rounded())))
        }
    }

    /// my place right now: everyone already at the goal, plus everyone further along
    func rank(clock: Int, myX: Double) -> Int {
        ghosts.reduce(1) { $0 + ($1.x(at: clock) > myX ? 1 : 0) }
    }

    /// the others to draw this frame: at most 40 on screen (they bunch up at the start)
    func drawable(at frame: Int, x0: Double, x1: Double) -> [GameRenderer.Ghost] {
        var out: [GameRenderer.Ghost] = []
        for gh in ghosts {
            guard let p = gh.at(frame), p.x > x0 - 60, p.x < x1 + 60 else { continue }
            out.append(GameRenderer.Ghost(x: p.x, y: p.y, color: 0x6b7280, name: "", line: [], alpha: 0.25))
            if out.count >= 40 { break }
        }
        return out
    }

    // MARK: end

    struct Entry: Identifiable {
        let rank: Int, name: String, cpu: Bool, me: Bool
        let time: Double?           // seconds to the goal, nil = did not arrive
        let meters: Int
        var id: Int { rank }
    }
    struct Outcome {
        let rank: Int, meters: Int, time: Double?, falls: Int
        let entries: [Entry]          // all 100, best first
        let newBest: Bool, best: Int, wins: Int
        var passed: Int { Battle.seats - rank }
        /// the rows to show: the top 3, then the ones around me
        var shown: [Entry?] {
            let me = rank - 1
            var idx = Array(0..<min(3, entries.count))
            for i in max(0, me - 2)...min(entries.count - 1, me + 2) where !idx.contains(i) { idx.append(i) }
            var out: [Entry?] = []
            for (k, i) in idx.enumerated() {
                if k > 0 && i > idx[k - 1] + 1 { out.append(nil) }   // a gap: "…"
                out.append(entries[i])
            }
            return out
        }
    }

    /// my race is over (goal, or the 3 minutes ran out): rank everyone, keep records, share my run
    func finish(_ g: Game, clock: Int, finished: Bool, falls: Int, name: String) -> Outcome {
        follow(g, clock: clock, waiting: !finished && g.over != nil)
        phase = .done
        let myX = finished ? g.c.goal : g.R.x
        struct Row { let name: String, cpu: Bool, me: Bool, end: Int?, x: Double }
        func before(_ a: Row, _ b: Row) -> Bool {
            switch (a.end, b.end) {
            case let (x?, y?): return x != y ? x < y : a.me      // a tie goes my way
            case (.some, .none): return true
            case (.none, .some): return false
            default: return a.x != b.x ? a.x > b.x : a.me
            }
        }
        var rows = ghosts.map { Row(name: $0.name, cpu: $0.cpu, me: false, end: $0.finished ? $0.end : nil, x: $0.finalX) }
        rows.append(Row(name: name, cpu: false, me: true, end: finished ? clock : nil, x: myX))
        rows.sort(by: before)
        let rank = (rows.firstIndex { $0.me } ?? 0) + 1
        let entries = rows.enumerated().map { i, r in
            Entry(rank: i + 1, name: r.name, cpu: r.cpu, me: r.me, time: r.end.map { Double($0) / 60 },
                  meters: max(0, Int((min(r.x, g.c.goal) / 10).rounded())))
        }
        let meters = max(0, Int((min(myX, g.c.goal) / 10).rounded()))
        // personal records
        let d = UserDefaults.standard
        let prev = d.integer(forKey: "ld3-battle-best")
        var newBest = false
        if prev == 0 || rank < prev { d.set(rank, forKey: "ld3-battle-best"); newBest = prev != 0 }
        if rank == 1 { d.set(d.integer(forKey: "ld3-battle-wins") + 1, forKey: "ld3-battle-wins") }
        // my run joins the others' future battles
        if meters >= 30 {
            let mine = BattleGhost(name: name, cpu: false, pts: track, end: clock, finished: finished, finalX: myX)
            let s = seed
            Task { await BattleCloud.save(mine, seed: s) }
        }
        return Outcome(rank: rank, meters: meters, time: finished ? Double(clock) / 60 : nil, falls: falls, entries: entries,
                       newBest: newBest, best: d.integer(forKey: "ld3-battle-best"), wins: d.integer(forKey: "ld3-battle-wins"))
    }
}

// MARK: - CPU runs

enum BattleBots {
    /// nicknames for the CPU runners (the same course and seat always gets the same one)
    /// a mixed crowd: plain names, game handles, jokes, food, people from abroad. Keep the count >= 100 and not a multiple of 41.
    static let names: [String] = [
        "たける", "ゆうき", "Sora", "kei_23", "みかん", "はると", "Yuna", "そうた", "りく", "あおい", "ねこまる", "さくら", "こはる", "ゆず", "しゅん", "もち", "ひなた",
        "つばさ", "ぽんず", "りん", "ちひろ", "そら豆", "いちご", "だいち", "ほのか", "しおん", "きなこ", "あんず", "くるみ", "おもち", "かいと", "みゆ", "線引き職人",
        "インク切れ常習犯", "ゴール前で死ぬ人", "棒人間の母", "なぞり屋さん", "指が太い", "画伯", "消える線きらい", "黄緑のインク", "坂道マスター", "トゲ恐怖症", "落下のプロ", "今日も谷へ",
        "自転車通勤", "ホッピング民", "重力に負けた", "低重力おじさん", "暗闇でも見える", "氷の上で滑る人", "一筆書き勢", "初見です", "練習中", "あと1mだった", "3位以内目標", "本気出す",
        "寝る前に1回", "通勤中プレイ", "授業中ではない", "昼休み勢", "深夜テンション", "おにぎり大臣", "からあげ定食", "ねぎま", "塩むすび", "プリン食べたい", "たこさん", "茶碗蒸し", "冷やし中華",
        "味噌汁係", "メロンパン部", "ぴえん", "ちくわぶ", "もちもち", "ぬるぽ", "ふわふわ", "ねむい", "うどん県民", "ぽてと", "しゃけ", "ネコの手", "犬派", "カピバラ", "ペンギン走者",
        "ハムスター号", "ひよこ隊長", "くまさん", "カメより速い", "うさぎ跳び", "たぬき寝入り", "あ", "ん", "...", "？？？", "ななし", "名無しさん", "ゲスト123", "user4821",
        "プレイヤー2", "未設定", "xX_Draw_Xx", "Pencil_King", "LineRunner", "ink_addict", "NoBrakes", "stickman99", "SpeedyLine",
        "Draw4Life", "GoalOrBust", "wobbly_legs", "DrDoodle", "Mr_Scribble", "lil_runner", "ZigZag", "CaptainInk", "BouncyBob",
        "neverstop", "RunLineRun", "Squiggle", "ghost_pen", "noob123", "tryhard_07", "afk_soon", "lagkid", "RespawnPls",
        "oops_fell", "just1more", "NotABot", "Lukas", "María", "Ahmet", "Olga", "Pedro_BR", "Chloé", "Marco", "Anika", "Ivan",
        "Sofía", "Mateo", "Elif", "Noah", "Freya", "Luca", "Zoe", "Omar", "Nina", "Tomás", "Hana", "김민준", "지우", "서연", "小明", "阿杰",
        "小雨", "Nguyen_V", "Somchai", "Budi", "Arjun", "Priya", "Ayşe", "Jakub", "Lena", "Viktor", "Ines", "Diego", "Mia_DE",
        "Yuki_JP", "Nils", "ふでばこ", "鉛筆HB", "消しゴム派", "定規いらない", "方眼ノート", "らくがき帳", "シャーペン芯", "ボールペン族", "マーカー", "走るだけの人", "止まれない",
        "前しか見ない", "右へ右へ", "道は自分で作る", "線は友達", "ゴールはどこ", "まっすぐ行く", "曲がりくねり", "寄り道しない", "晴れ男", "雨女", "夏が好き", "冬眠中", "春眠", "秋の夜長",
        "雪だるま", "台風一過", "にわか雨", "夕焼け", "ラーメン食べたい", "餃子の王", "カレーは飲み物", "焼きそば", "ピザ一切れ", "たい焼き", "牛丼並", "チャーハン", "回転寿司", "アイス2個",
        "課長", "新人です", "主任", "部長の息子", "バイト帰り", "受験生(仮)", "浪人生", "定時退社", "有給中", "リモート勤務", "群馬県民", "丸つけ係", "gg_wp",
    ]
    static func name(seed: Int, index i: Int) -> String { names[(i * 41 + seed * 7) % names.count] }

    /// a mix that reads like a crowd: mostly ordinary players, a few strong ones
    static let mix: [(String, Int)] = [("beginner", 30), ("sloppy", 20), ("careful", 16), ("thrifty", 14), ("speedy", 12), ("expert", 8)]

    static func arch(_ i: Int) -> String {
        var k = (i * 37) % 100
        for (a, w) in mix { if k < w { return a }; k -= w }
        return "beginner"
    }

    /// one CPU run under the battle rules: falls cost the same wait as for a person, and like a person
    /// it gets the hang of a spot after failing there a few times
    static func run(seed: Int, index i: Int) -> BattleGhost {
        let g = Game(GameConfig.endless(seed: Double(seed)))
        g.c.goal = BattleRules.goalMeters * 10
        let r = RNG(Double(seed % 100_000) * 131 + Double(i) * 7919 + 17)
        let me = Bots.person(arch(i), r)   // a type, then this person's own skill and habits
        var bot = Bot(me, r)
        var pts: [Int32] = []
        pts.reserveCapacity(BattleRules.limit / BattleGhost.step * 2 + 4)
        var clock = 0, here = 0, lastX = -1e9
        func keep(_ hidden: Bool) {
            if clock % BattleGhost.step == 0 {
                pts.append(Int32(clamping: Int(g.R.x.rounded()))); pts.append(hidden ? BattleGhost.hidden : Int32(clamping: Int(g.R.y.rounded())))
            }
        }
        while clock < BattleRules.limit {
            keep(false)
            g.step(bot.frame(g)); clock += 1
            guard let o = g.over else { continue }
            if o.win { break }
            for _ in 0..<BattleRules.wait where clock < BattleRules.limit { keep(true); clock += 1 }
            here = Swift.abs(o.x - lastX) < 300 ? here + 1 : 1
            lastX = o.x
            BattleRules.respawn(g)
            let better = here >= 4 ? "expert" : here >= 2 ? "careful" : nil
            // getting better at the spot, but still drawing at their own favourite height
            bot = Bot(better.map { var b = Bots.person($0, r); b.alt = me.alt; b.altW = here >= 3 ? 0 : me.altW; b.altAmp = me.altAmp; b.altLen = me.altLen; b.altPh = me.altPh; b.altAmp2 = me.altAmp2; return b } ?? me, r)
        }
        let won = g.over?.win == true
        pts.append(Int32(clamping: Int(g.R.x.rounded()))); pts.append(Int32(clamping: Int(g.R.y.rounded())))
        return BattleGhost(name: name(seed: seed, index: i), cpu: true, pts: pts, end: clock, finished: won, finalX: won ? g.c.goal : g.R.x)
    }

    /// `count` CPU runs on all cores; each finished one is reported to `progress` on the main actor. Cached on disk per course.
    static func make(seed: Int, count: Int, progress: @escaping @MainActor (BattleGhost) -> Void) async -> [BattleGhost] {
        let cached = Cache.load(seed: seed)
        var out = Array(cached.prefix(count))
        for gh in out { await progress(gh) }
        if out.count >= count { return out }
        let from = out.count
        let fresh: [BattleGhost] = await withCheckedContinuation { cont in
            DispatchQueue.global(qos: .userInitiated).async {
                let n = count - from
                let box = Box(n)
                DispatchQueue.concurrentPerform(iterations: n) { k in
                    let gh = run(seed: seed, index: from + k)
                    box.put(k, gh)
                    DispatchQueue.main.async { MainActor.assumeIsolated { progress(gh) } }
                }
                cont.resume(returning: box.all)
            }
        }
        out += fresh
        Cache.save(seed: seed, out.count >= cached.count ? out : cached)
        return out
    }

    private final class Box: @unchecked Sendable {
        private let lock = NSLock()
        private var res: [BattleGhost?]
        init(_ n: Int) { res = Array(repeating: nil, count: n) }
        func put(_ k: Int, _ g: BattleGhost) { lock.lock(); res[k] = g; lock.unlock() }
        var all: [BattleGhost] { lock.lock(); defer { lock.unlock() }; return res.compactMap { $0 } }
    }

    /// CPU runs depend on the engine, so the cache is per app build
    enum Cache {
        static func url(_ seed: Int) -> URL? {
            let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "0"
            guard let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?.appendingPathComponent("battle", isDirectory: true) else { return nil }
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            return dir.appendingPathComponent("\(seed)-\(b)-v5.bin")
        }
        struct Entry: Codable { var pts: Data; var end: Int; var finished: Bool; var finalX: Double }
        static func load(seed: Int) -> [BattleGhost] {
            guard let u = url(seed), let d = try? Data(contentsOf: u), let es = try? PropertyListDecoder().decode([Entry].self, from: d) else { return [] }
            return es.enumerated().map { i, e in BattleGhost(name: name(seed: seed, index: i), cpu: true, pts: BattleGhost.pts(from: e.pts), end: e.end, finished: e.finished, finalX: e.finalX) }
        }
        static func save(seed: Int, _ gs: [BattleGhost]) {
            guard let u = url(seed) else { return }
            let es = gs.map { Entry(pts: $0.data, end: $0.end, finished: $0.finished, finalX: $0.finalX) }
            if let d = try? PropertyListEncoder().encode(es) { try? d.write(to: u, options: .atomic) }
        }
    }
}

// MARK: - other players' runs (CloudKit public database)

/// Record type "BattleRun": seed (Int64, queryable), name (String), pts (Bytes), end (Int64), fin (Int64, 1 = reached the goal), dist (Int64).
/// Anything that fails (no iCloud, no network, schema not deployed yet) just means more CPU runs.
enum BattleCloud {
    /// off until the iCloud container is set up (docs/OWNER_TASKS.md) and the iCloud entitlement is back in project.yml:
    /// without the entitlement, touching CloudKit would crash. Off = every seat but mine is CPU.
    static let enabled = false
    static let containerID = "iCloud.com.koshin.nazotterun"
    static let recordType = "BattleRun"
    private static var db: CKDatabase { CKContainer(identifier: containerID).publicCloudDatabase }

    /// whichever comes first: the answer, or 5 s
    static func fetch(seed: Int, limit: Int) async -> [BattleGhost] {
        guard enabled else { return [] }
        return await withCheckedContinuation { (cont: CheckedContinuation<[BattleGhost], Never>) in
            let once = Once()
            Task { let r = (try? await query(seed: seed, limit: limit)) ?? []; if once.take() { cont.resume(returning: r) } }
            Task { try? await Task.sleep(nanoseconds: 5_000_000_000); if once.take() { cont.resume(returning: []) } }
        }
    }
    private final class Once: @unchecked Sendable {
        private let lock = NSLock()
        private var done = false
        func take() -> Bool { lock.lock(); defer { lock.unlock() }; if done { return false }; done = true; return true }
    }

    private static func query(seed: Int, limit: Int) async throws -> [BattleGhost] {
        let q = CKQuery(recordType: recordType, predicate: NSPredicate(format: "seed == %@", NSNumber(value: seed)))
        let (results, _) = try await db.records(matching: q, desiredKeys: ["name", "pts", "end", "fin"], resultsLimit: 200)
        var seen = Set<String>()
        var out: [BattleGhost] = []
        for (_, r) in results {
            guard case .success(let rec) = r else { continue }
            // one run per player, so one keen player cannot fill the room
            let who = rec.creatorUserRecordID?.recordName ?? rec.recordID.recordName
            guard !seen.contains(who), let gh = ghost(rec) else { continue }
            seen.insert(who)
            out.append(gh)
            if out.count >= limit { break }
        }
        return out
    }

    /// a record turned into a run, or nil if it does not look like a real one
    private static func ghost(_ r: CKRecord) -> BattleGhost? {
        guard let d = r["pts"] as? Data, d.count >= 16, d.count <= (BattleRules.limit / BattleGhost.step + 4) * 8,
              let end = (r["end"] as? NSNumber)?.intValue, end > 0, end <= BattleRules.limit + 60 else { return nil }
        let fin = ((r["fin"] as? NSNumber)?.intValue ?? 0) == 1
        let pts = BattleGhost.pts(from: d)
        // no teleporting: a runner never moves forward more than ~25 units a frame (going back happens after a fall)
        var i = 2
        while i + 1 < pts.count {
            if Int(pts[i]) - Int(pts[i - 2]) > 25 * BattleGhost.step { return nil }
            i += 2
        }
        let lastX = Double(pts[pts.count - 2])
        if fin && lastX < BattleRules.goalMeters * 10 - 400 { return nil }   // "reached the goal" far from it
        let raw = (r["name"] as? String) ?? ""
        let name = raw.isEmpty || NameFilter.isBad(raw) ? "Player" : String(raw.prefix(12))
        return BattleGhost(name: name, cpu: false, pts: pts, end: end, finished: fin, finalX: fin ? BattleRules.goalMeters * 10 : lastX)
    }

    static func save(_ gh: BattleGhost, seed: Int) async {
        guard enabled else { return }
        let r = CKRecord(recordType: recordType)
        r["seed"] = NSNumber(value: seed)
        r["name"] = gh.name as NSString
        r["pts"] = gh.data as NSData
        r["end"] = NSNumber(value: gh.end)
        r["fin"] = NSNumber(value: gh.finished ? 1 : 0)
        r["dist"] = NSNumber(value: Int((gh.finalX / 10).rounded()))
        _ = try? await db.save(r)
    }
}
