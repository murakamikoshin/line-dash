import SwiftUI
import LineDashCore

/// The game canvas always runs underneath (title demo or a play); menus are cards on top, like the prototype.
@MainActor
struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase

    /// menu cards only: never while playing, never on the shop / settings (where "Remove Ads" is sold)
    private var showsBannerAd: Bool {
        switch model.screen {
        case .title, .select, .endless, .result, .mpHome, .mpResults, .battleLobby, .battleResult: return true
        case .playing, .settings, .exShop, .mpLobby: return false
        }
    }

    var body: some View {
        GeometryReader { geo in
            let landscape = geo.size.width > geo.size.height && geo.size.height < 520
            ZStack {
                GameCanvas(session: model.session).ignoresSafeArea()
                    .environment(\.layoutDirection, .leftToRight)   // the runner always goes right, even in Arabic / Hebrew
                // the HUD stays under the result card (only its quit button hides), and keeps clear of the notch
                if model.screen == .playing || model.screen == .result || model.screen == .battleResult {
                    TimelineView(.animation(minimumInterval: 1.0 / 60)) { tl in
                        HUDView(session: model.session, date: tl.date, onQuit: { model.quit() })
                    }
                }
                Group {
                    switch model.screen {
                    case .title: TitleView(landscape: landscape, size: geo.size)
                    case .select(let ex): SelectView(ex: ex, landscape: landscape)
                    case .endless: EndlessView()
                    case .settings: SettingsView()
                    case .result: ResultView()
                    case .exShop: ExShopView()
                    case .mpHome: MPHomeView()
                    case .mpLobby: MPLobbyView()
                    case .mpResults: MPResultsView()
                    case .battleLobby: BattleLobbyView()
                    case .battleResult: BattleResultView()
                    case .playing: EmptyView()
                    }
                }
                .transition(.opacity)
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if showsBannerAd { BannerAdBar(width: geo.size.width) }
                }
                if let b = model.mpBanner { MPBanner(text: b) }
                if AdsService.shared.showTrackingPrimer { TrackingPrimerView() }
            }
        }
        .onChange(of: scenePhase) { _, p in
            switch p {
            case .background: model.session.pauseForBackground(); AudioEngine.shared.appDidEnterBackground()
            case .active: if !AdsService.shared.presenting { AudioEngine.shared.appWillEnterForeground() }
            default: model.session.pauseForBackground()   // notification / control centre: wait for the next touch
            }
        }
        .sheet(isPresented: Binding(get: { model.replayURL != nil }, set: { if !$0 { model.replayURL = nil } })) {
            if let u = model.replayURL { ShareSheet(items: [u]) }
        }
        .defersSystemGestures(on: model.screen == .playing ? .all : [])
        .statusBarHidden(model.screen == .playing)
        .persistentSystemOverlays(.hidden)
    }
}

/// Canvas + touches, redrawn every display frame (60 Hz, the engine's step rate).
@MainActor
struct GameCanvas: View {
    let session: GameSession

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60)) { tl in
            ZStack(alignment: .top) {
                Canvas { ctx, size in
                    MainActor.assumeIsolated {
                        session.resize(size)
                        session.tick(tl.date.timeIntervalSinceReferenceDate)
                        var r = GameRenderer(s: session, now: tl.date.timeIntervalSinceReferenceDate, dyingStart: session.dyingStart)
                        if session.multiplayer { r.ghosts = Multiplayer.shared.ghostsForDrawing(mySkinFamily: Skins.all[Store.shared.skin].family) }
                        else if session.isBattle {
                            r.ghosts = Battle.shared.drawable(at: session.battleClock, x0: Double(session.cam.x), x1: Double(session.cam.x) + session.vw)
                        }
                        r.draw(&ctx, size: size)
                    }
                }
                TouchLayer(session: session)
            }
        }
    }
}

/// Thin bar on top: stage name chip, ink meter, distance (endless), quit. Plus the "touch to start" hint.
@MainActor
struct HUDView: View {
    let session: GameSession
    let date: Date
    let onQuit: () -> Void

    var body: some View {
        let g = session.g
        let frac = max(0, min(1, (g.ink / g.cfg.inkMax * 200).rounded() / 200))
        let low = g.ink < g.cfg.inkMax * 0.2 || g.inkLock > 0, lock = g.inkLock > 0
        let blink = lock && Int(date.timeIntervalSinceReferenceDate / 0.125) % 2 == 0
        let pop: CGFloat = {
            guard let t = session.barPop else { return 1 }
            let u = date.timeIntervalSince(t) / 0.35
            return u >= 1 ? 1 : 1 + 0.9 * CGFloat(sin(min(1, u) * .pi))
        }()
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Text(chip).font(Theme.font(13)).foregroundStyle(.white).lineLimit(1)
                    .padding(.horizontal, 8).padding(.vertical, 2)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.pencil))
                    .allowsHitTesting(false)
                HStack(spacing: 6) {
                    Text("インク").font(Theme.font(13)).foregroundStyle(Theme.pencil)
                    GeometryReader { b in
                        ZStack(alignment: .leading) {
                            Rectangle().fill(.white)
                            Rectangle().fill(low ? Theme.red : Theme.ink).frame(width: b.size.width * frac)
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(lock ? Theme.red : Theme.pencil, lineWidth: 2))
                        .opacity(blink ? 0.35 : 1)
                    }
                    .frame(height: 12)
                    .scaleEffect(x: 1 + (pop - 1) * 0.05 / 0.9, y: pop, anchor: .center)
                }
                .allowsHitTesting(false)
                if session.isBattle {
                    Text("あと \(session.metersLeft) m").font(Theme.font(16)).monospacedDigit().foregroundStyle(Theme.pencil)
                        .frame(minWidth: 70, alignment: .trailing)
                } else if session.showsMeters {
                    Text("\(session.meters) m").font(Theme.font(16)).monospacedDigit().foregroundStyle(Theme.pencil)
                        .frame(minWidth: 70, alignment: .trailing)
                }
                IconButton(size: 36, shadow: 0, label: "やめる", action: onQuit) { CrossIcon() }
                    .opacity(session.phase == .over ? 0 : 1)
            }
            .padding(.horizontal, 12).padding(.top, 8).padding(.bottom, 6)
            .background(Color.white.ignoresSafeArea(edges: .top))
            .overlay(alignment: .bottom) { Rectangle().fill(Theme.pencil).frame(height: 2) }
            Spacer()
            if session.showHint {
                Text("なぞるとスタート。指は離してもOK").font(Theme.font(16)).foregroundStyle(Theme.pencil)
                    .padding(.horizontal, 14).padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Theme.coin))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.pencil, lineWidth: 2))
                    .padding(.bottom, 28)
                    .allowsHitTesting(false)
            }
        }
    }

    private var chip: String {
        if session.isBattle { return String(localized: "\(Battle.shared.rank(clock: session.battleClock, myX: session.g.R.x))位 / \(Battle.seats)人") }
        if let n = session.stageIndex {
            return n < Stages.normalCount ? String(localized: "ステージ\(n + 1)") : String(localized: "EX\(n - Stages.normalCount + 1)")
        }
        return String(localized: "エンドレス")
    }
}

// MARK: - hand-drawn icons (no emoji / arrow characters)

@MainActor
struct CrossIcon: View {
    var body: some View {
        Canvas { c, s in
            var p = Path()
            let k = s.width / 16
            p.move(to: CGPoint(x: 3 * k + (s.width - 16 * k) / 2, y: 3 * k)); p.addLine(to: CGPoint(x: 13 * k, y: 13 * k))
            p.move(to: CGPoint(x: 13 * k, y: 3 * k)); p.addLine(to: CGPoint(x: 3 * k, y: 13 * k))
            c.stroke(p, with: .color(Theme.pencil), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
        }
        .frame(width: 16, height: 16)
    }
}

@MainActor
struct SpeakerIcon: View {
    var on: Bool
    var body: some View {
        Canvas { c, _ in
            var body = Path()
            body.move(to: CGPoint(x: 4, y: 9.5)); body.addLine(to: CGPoint(x: 7.5, y: 9.5)); body.addLine(to: CGPoint(x: 12, y: 5.5))
            body.addLine(to: CGPoint(x: 12, y: 18.5)); body.addLine(to: CGPoint(x: 7.5, y: 14.5)); body.addLine(to: CGPoint(x: 4, y: 14.5)); body.closeSubpath()
            let st = StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round)
            c.fill(body, with: .color(Theme.pencil)); c.stroke(body, with: .color(Theme.pencil), style: st)
            var w = Path()
            if on {
                w.addArc(center: CGPoint(x: 13.4, y: 12), radius: 4.2, startAngle: .degrees(-45), endAngle: .degrees(45), clockwise: false)
                w.move(to: CGPoint(x: 18, y: 6.5))
                w.addArc(center: CGPoint(x: 12.6, y: 12), radius: 7.6, startAngle: .degrees(-46), endAngle: .degrees(46), clockwise: false)
            } else {
                w.move(to: CGPoint(x: 15.5, y: 9.5)); w.addLine(to: CGPoint(x: 20.5, y: 14.5))
                w.move(to: CGPoint(x: 20.5, y: 9.5)); w.addLine(to: CGPoint(x: 15.5, y: 14.5))
            }
            c.stroke(w, with: .color(Theme.pencil), style: st)
        }
        .frame(width: 24, height: 24)
    }
}

@MainActor
struct GearIcon: View {
    var body: some View {
        Canvas { c, _ in
            let st = StrokeStyle(lineWidth: 2.4, lineCap: .round)
            c.stroke(Path(ellipseIn: CGRect(x: 6, y: 6, width: 12, height: 12)), with: .color(Theme.pencil), style: st)
            c.fill(Path(ellipseIn: CGRect(x: 10.4, y: 10.4, width: 3.2, height: 3.2)), with: .color(Theme.pencil))
            var r = Path()
            for (a, b) in [((12.0, 2.5), (12.0, 6.0)), ((12, 18), (12, 21.5)), ((2.5, 12), (6, 12)), ((18, 12), (21.5, 12)),
                           ((5.3, 5.3), (7.8, 7.8)), ((16.2, 16.2), (18.7, 18.7)), ((5.3, 18.7), (7.8, 16.2)), ((16.2, 7.8), (18.7, 5.3))] {
                r.move(to: CGPoint(x: a.0, y: a.1)); r.addLine(to: CGPoint(x: b.0, y: b.1))
            }
            c.stroke(r, with: .color(Theme.pencil), style: st)
        }
        .frame(width: 24, height: 24)
    }
}
