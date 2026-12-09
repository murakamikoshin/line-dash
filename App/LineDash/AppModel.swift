import SwiftUI
import Observation
import StoreKit
import LineDashCore

/// Which card is on top of the game canvas, plus progress bookkeeping (cleared / assist / bests) after a run.
@MainActor
@Observable
final class AppModel {
    enum Screen: Equatable { case title, select(ex: Bool), endless, settings, playing, result, exShop, mpHome, mpLobby, mpResults, battleLobby, battleResult }

    var screen: Screen = .title
    let session = GameSession()
    var cleared: [Int: Double] = Store.shared.cleared
    var assist: Set<Int> = Store.shared.assist
    var skipped: Set<Int> = Store.shared.skipped
    private var fails: [Int: Int] = Store.shared.fails
    /// deaths on an uncleared stage before the result card offers to skip it
    static let failsBeforeSkip = 5
    /// one run of EX1 without the EX Pack (after a rewarded ad)
    private var exTrialGranted = false
    /// "Remove Ads" is offered on this result card (right after an interstitial)
    var showRemoveAdsOffer = false
    var endlessBest = Store.shared.endlessBest
    var dayBest = 0
    var rankingReload = 0               // bumps after an endless score was sent
    var freshTile: Int? = nil          // a tile that just turned yellow pops once
    var result: RunResult? = nil
    /// big text over the game in multiplayer: the countdown, or 復活まで n
    var mpBanner: String? = nil
    /// replay video export: progress 0...1 while making it, then the file to share
    var replayProgress: Double? = nil
    var replayURL: URL? = nil
    private var replayTask: Task<Void, Never>? = nil
    private var replayGen = 0
    func exportReplay() {
        guard let r = result, let st = r.stage, let pens = r.replay, replayProgress == nil else { return }
        replayProgress = 0
        replayGen += 1
        let gen = replayGen
        replayTask = Task { @MainActor in
            let url = try? await ReplayExporter.export(stage: st, label: stageName(st), pens: pens, skinHex: Skins.all[skin].hex, rainbow: Skins.all[skin].rainbow) { [weak self] p in
                if self?.replayGen == gen { self?.replayProgress = p }
            }
            guard gen == replayGen else { return }   // a newer export owns the progress now
            replayProgress = nil
            if !Task.isCancelled, screen == .result { replayURL = url }
        }
    }
    private var mpT0 = Date()
    /// the gold skin was just earned in a room race: the results card says so once
    var goldNew = false
    var rainbowNew = false
    /// the title's invite button opens settings with the next locked invite skin's explanation showing
    var settingsInvite: Int? = nil
    func openInvite() {
        settingsInvite = Skins.all.indices.first { Skins.all[$0].invite && !Skins.unlocked($0) }
        showSettings()
    }
    var skin = Store.shared.skin { didSet { Store.shared.skin = skin; session.skinHex = Skins.all[skin].hex; session.rainbow = Skins.all[skin].rainbow } }
    var vibration = Store.shared.vibration { didSet { Store.shared.vibration = vibration } }
    var soundOn: Bool = true

    static let NC = Stages.normalCount
    static var NALL: Int { Stages.allCount }

    struct RunResult {
        var title: String
        var big: String
        var sub: String
        var win: Bool
        var canRevive: Bool
        var canSkip = false
        var hasNext: Bool
        var endless: Bool
        var stage: Int?
        var replay: [Pt?]? = nil   // the finger of a clean clear, for the replay video
    }
    /// the result of the last 100人バトル run, and the text that says how it ended
    var battleResult: Battle.Outcome? = nil
    var battleDeath = ""

    init() {
        let db = Store.shared.dayBest
        dayBest = db.day == Daily.key() ? db.m : 0
        session.skinHex = Skins.all[skin].hex
        session.rainbow = Skins.all[skin].rainbow
        session.onFinish = { [weak self] s in self?.runEnded(s) }
        session.onMultiplayerEnd = { [weak self] win in self?.mpRunEnded(win) }
        session.onFrame = { [weak self] g in
            Multiplayer.shared.sendRace(g)
            if let s = self?.session, s.isBattle { Battle.shared.follow(g, clock: s.battleClock, waiting: s.battleWaiting) }
        }
        session.onBattleEvent = { [weak self] e in self?.battleEvent(e) }
        Battle.shared.onReady = { [weak self] in self?.battleBegin() }
        AdsService.shared.isPlaying = { [weak self] in self?.screen == .playing }
        Multiplayer.shared.onBegin = { [weak self] in self?.mpBeginRace() }
        Multiplayer.shared.onBackToLobby = { [weak self] in self?.mpShowLobby() }
        soundOn = AudioEngine.shared.soundOn
    }

    // MARK: navigation

    func showTitle() {
        if Multiplayer.shared.phase != .off { Multiplayer.shared.leave() }
        Battle.shared.cancel()
        session.multiplayer = false; mpBanner = nil; goldNew = false; rainbowNew = false
        if !session.isDemo { session.startDemo() }
        AudioEngine.shared.bgm(.title); AudioEngine.shared.duck(false); AudioEngine.shared.draw(false)
        screen = .title
    }
    func showSelect(ex: Bool) {
        if ex && !Purchases.shared.exPack { openEx(); return }   // after the EX1 trial: back to the shop
        if !session.isDemo { session.startDemo() }
        AudioEngine.shared.bgm(.title); AudioEngine.shared.duck(false); AudioEngine.shared.draw(false)
        screen = .select(ex: ex)
    }
    func showEndless() {
        if !session.isDemo { session.startDemo() }
        AudioEngine.shared.bgm(.title); AudioEngine.shared.duck(false)
        let db = Store.shared.dayBest
        dayBest = db.day == Daily.key() ? db.m : 0
        screen = .endless
    }
    func showSettings() {
        if !session.isDemo { session.startDemo() }
        screen = .settings
    }
    func play(stage n: Int) {
        if n >= Self.NC && !Purchases.shared.exPack {   // only the one trial run
            guard exTrialGranted, n == Self.NC else { openEx(); return }
            exTrialGranted = false
        }
        result = nil; session.start(.course(n)); screen = .playing
    }
    /// Skip: opens the next stage (this one stays uncleared). Free for "Remove Ads" buyers, otherwise after a rewarded ad.
    var skipNeedsAd: Bool { !Purchases.shared.removeAds }
    var skipAvailable: Bool { Purchases.shared.removeAds || AdsService.shared.rewardedReady }
    func skipStage() {
        guard !resultBusy, let st = result?.stage, st + 1 < Self.NC else { return }
        resultBusy = true
        Task { @MainActor in
            defer { resultBusy = false }
            AdsService.shared.dropExpired()
            if skipNeedsAd { guard await AdsService.shared.showRewarded() else { return } }
            skipped.insert(st); Store.shared.skipped = skipped
            fails[st] = nil; Store.shared.fails = fails
            play(stage: st + 1)
        }
    }
    /// EX1 once without the EX Pack.
    var exTrialAvailable: Bool { !Purchases.shared.exPack && (Purchases.shared.removeAds || AdsService.shared.rewardedReady) }
    func playExTrial() {
        guard !resultBusy else { return }
        resultBusy = true
        Task { @MainActor in
            defer { resultBusy = false }
            AdsService.shared.dropExpired()
            if !Purchases.shared.removeAds { guard await AdsService.shared.showRewarded() else { return } }
            exTrialGranted = true
            play(stage: Self.NC)
        }
    }
    func playEndless() { result = nil; session.start(.endless(seed: Daily.key())); screen = .playing }
    func quit() {
        session.quitRun()
        if session.isBattle { Battle.shared.cancel(); mpBanner = nil; openMultiplayer(); return }
        if session.multiplayer { showTitle(); return }
        if let n = session.stageIndex { showSelect(ex: n >= Self.NC) } else { showTitle() }
    }
    /// Revive: free for "Remove Ads" buyers (and when no ad could be loaded), otherwise after a rewarded ad.
    /// result-card button pressed and its ad (if any) still running: further taps are ignored
    var resultBusy = false
    /// an ad was offered on this result card: a closed / failed ad no longer gives a free revive
    private var adOfferedThisResult = false
    func revive() {
        guard !resultBusy else { return }
        resultBusy = true
        Task { @MainActor in
            defer { resultBusy = false }
            let ads = AdsService.shared
            ads.dropExpired()
            if !Purchases.shared.removeAds && (ads.rewardedReady || adOfferedThisResult) {
                adOfferedThisResult = true
                guard await ads.showRewarded() else { return }
            }
            result = nil; session.revive(); screen = .playing
        }
    }
    /// what the revive button says: no ad when none can be shown
    var reviveNeedsAd: Bool { !Purchases.shared.removeAds && (AdsService.shared.rewardedReady || adOfferedThisResult) }
    /// Leaving a result card: an interstitial may play first (every few deaths), then `go` runs.
    func leaveResult(_ go: @escaping () -> Void) {
        guard !resultBusy else { return }
        resultBusy = true
        replayTask?.cancel(); replayTask = nil; replayProgress = nil; replayGen += 1
        Task { @MainActor in
            await AdsService.shared.showInterstitialIfDue()
            resultBusy = false
            go()
        }
    }
    // MARK: multiplayer (みんなで遊ぶ)

    func openMultiplayer() {
        if !session.isDemo { session.startDemo() }
        screen = .mpHome
    }
    func mpCreate() {
        Multiplayer.shared.stage = min(Multiplayer.shared.stage, firstOpenStage())
        Multiplayer.shared.create()
        if Multiplayer.shared.phase != .off { screen = .mpLobby }
    }
    func mpJoin(_ code: String) {
        Multiplayer.shared.join(code: code, host: false)
        if Multiplayer.shared.phase != .off { screen = .mpLobby }
    }
    private func firstOpenStage() -> Int { (0..<Self.NALL).last(where: { hostCanPick($0) }) ?? 0 }
    /// the host chooses among stages it has opened (EX only with the EX Pack); guests play whatever the host picks
    func hostCanPick(_ n: Int) -> Bool { n < Self.NC ? unlocked(n) : Purchases.shared.exPack }
    func mpShowLobby() {
        session.multiplayer = false
        mpBanner = nil
        if !session.isDemo { session.startDemo() }
        AudioEngine.shared.bgm(.title); AudioEngine.shared.duck(false)
        screen = .mpLobby
    }
    private func mpBeginRace() {
        result = nil
        if !Store.shared.goldSkin && Multiplayer.shared.playerCount >= 2 { Store.shared.goldSkin = true; goldNew = true }
        let hadRainbow = Store.shared.rainbowSkin
        var ids = Store.shared.friendIDs
        for id in Multiplayer.shared.peers.keys where !ids.contains(id) { ids.append(id) }
        if ids.count != Store.shared.friendIDs.count { Store.shared.friendIDs = Array(ids.prefix(50)) }
        if !hadRainbow && Store.shared.rainbowSkin { rainbowNew = true }
        session.multiplayer = true
        session.start(.course(Multiplayer.shared.stage))
        session.lockForCountdown()
        screen = .playing
        let round = Multiplayer.shared.round
        Task { @MainActor in
            for n in [3, 2, 1] { mpBanner = "\(n)"; try? await Task.sleep(nanoseconds: 1_000_000_000); if Multiplayer.shared.round != round { return } }
            mpBanner = nil
            guard Multiplayer.shared.phase == .race, Multiplayer.shared.round == round, session.multiplayer else { return }
            mpT0 = Date()
            session.startRunning()
            AudioEngine.shared.se(.start, vol: 0.45)
        }
    }
    private func mpRunEnded(_ win: Bool) {
        let mp = Multiplayer.shared
        if win {
            mp.finished(time: Date().timeIntervalSince(mpT0))
            screen = .mpResults
            return
        }
        mp.died()
        let round = mp.round
        Task { @MainActor in   // back on the road 2 s later, a little before the spot
            for n in [2, 1] { if mp.round != round { return }; mpBanner = String(localized: "復活まで \(n)"); try? await Task.sleep(nanoseconds: 1_000_000_000) }
            guard mp.round == round else { return }
            mpBanner = nil
            guard mp.phase == .race, session.multiplayer else { return }
            session.multiplayerRespawn()
            AudioEngine.shared.duck(false)
        }
    }

    // MARK: 100人バトル

    func openBattle() {
        result = nil
        if !session.isDemo { session.startDemo() }
        AudioEngine.shared.bgm(.title); AudioEngine.shared.duck(false); AudioEngine.shared.draw(false)
        screen = .battleLobby
        Battle.shared.prepare()
    }
    func leaveBattleLobby() { Battle.shared.cancel(); openMultiplayer() }
    private func battleBegin() {
        guard screen == .battleLobby else { return }
        let b = Battle.shared
        session.start(.battle(seed: b.seed))
        session.lockForCountdown()
        screen = .playing
        let seed = b.seed
        Task { @MainActor in
            for n in [3, 2, 1] {
                mpBanner = "\(n)"
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard screen == .playing, session.isBattle, b.phase == .ready, b.seed == seed else { mpBanner = nil; return }
            }
            mpBanner = nil
            b.began()
            session.startRunning()
            AudioEngine.shared.se(.start, vol: 0.45)
        }
    }
    private func battleEvent(_ e: GameSession.BattleEvent) {
        guard session.isBattle, Battle.shared.phase == .race else { return }
        switch e {
        case .fell:
            // back on the road 2 s later, a little before the spot (the others keep running meanwhile)
            let seed = Battle.shared.seed, falls = session.battleFalls
            Task { @MainActor in
                for n in [2, 1] {
                    guard self.stillFalling(seed, falls) else { return }
                    mpBanner = String(localized: "復活まで \(n)")
                    try? await Task.sleep(nanoseconds: 1_000_000_000)
                }
                guard self.stillFalling(seed, falls) else { return }
                mpBanner = nil
                session.battleRespawn()
                AudioEngine.shared.duck(false)
            }
        case .goal, .timeUp:
            mpBanner = nil
            let nick = Store.shared.nick
            let me = nick.isEmpty || NameFilter.isBad(nick) ? String(localized: "自分") : nick
            let done = e == .goal
            battleResult = Battle.shared.finish(session.g, clock: session.battleClock, finished: done, falls: session.battleFalls, name: me)
            battleDeath = done ? String(localized: "ゴール！") : String(localized: "時間切れ")
            AdsService.shared.countRun()
            adOfferedThisResult = false
            AudioEngine.shared.duck(true)
            // the end of a battle: everyone sees an ad, then the results
            Task { @MainActor in
                await AdsService.shared.showInterstitialIfDue(always: true)
                showRemoveAdsOffer = !Purchases.shared.removeAds && Purchases.shared.price(Purchases.removeAdsID) != nil
                AdsService.shared.offerRemoveAds = false
                guard session.isBattle, battleResult != nil, screen == .playing else { return }
                screen = .battleResult
            }
        }
    }
    private func stillFalling(_ seed: Int, _ falls: Int) -> Bool {
        screen == .playing && session.isBattle && !session.battleOver && session.battleFalls == falls
            && Battle.shared.phase == .race && Battle.shared.seed == seed
    }

    func openEx() {
        if Purchases.shared.exPack { showSelect(ex: true) } else {
            if !session.isDemo { session.startDemo() }
            screen = .exShop
        }
    }
    func toggleSound() { AudioEngine.shared.soundOn.toggle(); soundOn = AudioEngine.shared.soundOn }

    // MARK: progress

    func unlocked(_ n: Int) -> Bool { n == 0 || n >= Self.NC || cleared[n - 1] != nil || skipped.contains(n - 1) }   // EX stages are a separate pack: always open
    func stageName(_ n: Int) -> String {
        n < Self.NC ? String(localized: "ステージ\(n + 1)") : String(localized: "EX\(n - Self.NC + 1)")
    }
    var clearedCount: Int { cleared.keys.filter { $0 < Self.NC }.count }

    /// Asks for an App Store rating the first time 5 / 15 / 30 main stages are cleared (no reward attached, per the guidelines).
    private func askReviewIfMilestone() {
        let n = clearedCount
        guard [5, 15, 30].contains(n), !Store.shared.reviewAsked.contains(n) else { return }
        Store.shared.reviewAsked.append(n)
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            guard let scene = UIApplication.shared.connectedScenes.first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene else { return }
            AppStore.requestReview(in: scene)
        }
    }

    private func runEnded(_ s: GameSession) {
        guard let o = s.g.over else { return }
        if let st = s.stageIndex {
            var sub = stageName(st)
            var title: String, big: String
            var hasNext = false
            if o.win {
                let prev = cleared[st]
                title = String(localized: "クリア！")
                big = String(localized: "\(String(format: "%.1f", o.t)) 秒")
                if s.revived {
                    // a stage already cleared without a revive stays clean; a time set with a revive never counts as a best
                    if prev == nil { cleared[st] = o.t; assist.insert(st) }
                    sub += String(localized: "（復活あり：タイムは記録されない）")
                } else if assist.contains(st) {
                    if let prev, o.t < prev { sub = String(localized: "自己ベスト更新！") + " " + sub }
                    cleared[st] = o.t; assist.remove(st); freshTile = st
                } else if prev == nil {
                    cleared[st] = o.t; freshTile = st
                } else if o.t < prev! {
                    cleared[st] = o.t
                    sub = String(localized: "自己ベスト更新！") + " " + sub
                }
                Store.shared.cleared = cleared; Store.shared.assist = assist
                if fails[st] != nil { fails[st] = nil; Store.shared.fails = fails }
                if skipped.remove(st) != nil { Store.shared.skipped = skipped }
                if !s.revived { askReviewIfMilestone() }
                if st + 1 < Self.NALL && unlocked(st + 1) {
                    if st + 1 != Self.NC { hasNext = true } else { sub += "\n" + String(localized: "全ステージクリア！") }
                } else if st + 1 >= Self.NALL { sub += "\n" + String(localized: "EX全部クリア！") }
            } else {
                if cleared[st] == nil { fails[st, default: 0] += 1; Store.shared.fails = fails }
                title = Self.deathText(o.why)
                big = String(localized: "あと \(s.metersLeft) m")
            }
            let canRevive = !o.win && !s.revived && o.why != .rival
            // stuck: offer to open the next stage (not for the last main stage; EX stages are always open)
            let canSkip = !o.win && st + 1 < Self.NC && !unlocked(st + 1) && fails[st, default: 0] >= Self.failsBeforeSkip
            result = RunResult(title: title, big: big, sub: sub, win: o.win, canRevive: canRevive, canSkip: canSkip, hasNext: hasNext, endless: false, stage: st,
                               replay: s.replayable ? s.recording : nil)
        } else {
            let m = s.meters
            let nb = m > endlessBest
            if nb { endlessBest = m; Store.shared.endlessBest = m }
            let day = Daily.key()
            if m > dayBest { dayBest = m; Store.shared.dayBest = (day, m) }
            let label = Self.sectionLabel(s.g.c.secs[o.zone])
            let sub = (nb ? String(localized: "自己ベスト更新！") + " " : "") + String(localized: "ベスト \(endlessBest) m　/　\(label)で終了")
            Task { await GameCenter.shared.submit(meters: m); rankingReload += 1 }
            DailyNotice.afterEndlessRun()
            result = RunResult(title: Self.deathText(o.why), big: "\(m) m", sub: sub, win: false, canRevive: false, hasNext: false, endless: true, stage: nil)
        }
        AdsService.shared.countRun()
        showRemoveAdsOffer = AdsService.shared.offerRemoveAds && !Purchases.shared.removeAds && Purchases.shared.price(Purchases.removeAdsID) != nil
        AdsService.shared.offerRemoveAds = false
        adOfferedThisResult = false
        screen = .result
    }

    static func deathText(_ d: Death?) -> String {
        switch d {
        case .wall: return String(localized: "壁に激突…")
        case .ceiling: return String(localized: "天井のトゲに刺さった…")
        case .pit: return String(localized: "トゲの谷に落ちた…")
        case .abyss: return String(localized: "奈落に落ちた…")
        case .spike: return String(localized: "トゲに刺さった…")
        case .fall: return String(localized: "落ちた…")
        case .rival: return String(localized: "赤い棒人間に先を越された…")
        case .timeout, .none: return String(localized: "時間切れ")
        }
    }
    static func formName(_ id: String) -> String {
        switch id {
        case "walk": return String(localized: "歩き")
        case "run": return String(localized: "走り")
        case "pogo": return String(localized: "ホッピング")
        case "bike": return String(localized: "自転車")
        default: return String(localized: "車")
        }
    }
    static func gimmickName(_ g: Gimmick) -> String {
        switch g {
        case .fade: return String(localized: "消える線")
        case .dark: return String(localized: "暗闇")
        case .ice: return String(localized: "氷の線")
        case .lowg: return String(localized: "低重力")
        case .heavy: return String(localized: "重力強め")
        case .move: return String(localized: "動くトゲ")
        case .ink: return String(localized: "インク少なめ")
        case .jump: return String(localized: "大ジャンプ")
        case .tight: return String(localized: "狭い通路")
        case .accel: return String(localized: "加速")
        }
    }
    static func sectionLabel(_ s: LineDashCore.Section) -> String {
        let g = s.gimmicks
        return formName(s.id) + (g.isEmpty ? "" : " × " + g.map(gimmickName).joined(separator: "＋"))
    }
}
