import SwiftUI
import LineDashCore

/// みんなで遊ぶ: make a room (4-digit code) or join one.
@MainActor
struct MPHomeView: View {
    @Environment(AppModel.self) private var model
    @State private var code = ""
    private var mp: Multiplayer { Multiplayer.shared }
    var body: some View {
        CenteredScroll {
            Card {
                CardHeader(title: String(localized: "みんなで遊ぶ")) { model.showTitle() }
                Button("100人バトル") { AudioEngine.shared.se(.button, vol: 0.45); model.openBattle() }.pencil(.yellow).padding(.top, 10)
                Text("100人で同じコースをゴールまで競走。落ちても少し待てば続きから走れる。")
                    .font(Theme.font(14, black: false)).foregroundStyle(Theme.sub).padding(.top, 6)
                Rectangle().fill(Theme.pencil.opacity(0.15)).frame(height: 2).padding(.vertical, 12)
                Text("4けたのコードで、最大4人で同じステージを走れます。")
                    .font(Theme.font(14, black: false)).foregroundStyle(Theme.sub).padding(.top, 6)
                Button("部屋を作る") { AudioEngine.shared.se(.button, vol: 0.45); model.mpCreate() }.pencil(.yellow).padding(.top, 10)
                Text("または").font(Theme.font(14, black: false)).foregroundStyle(Theme.sub).padding(.top, 12)
                HStack(spacing: 8) {
                    TextField(String(localized: "部屋コード"), text: $code)
                        .keyboardType(.numberPad).font(Theme.font(20)).multilineTextAlignment(.center)
                        .frame(height: 48).overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.pencil, lineWidth: 3))
                        .onChange(of: code) { _, v in code = String(v.filter(\.isNumber).prefix(4)) }
                    Button("参加する") { AudioEngine.shared.se(.button, vol: 0.45); model.mpJoin(code) }
                        .pencil(.plain).frame(width: 120).disabled(code.count != 4)
                }
                .padding(.top, 6)
                if let m = mp.message { Text(m).font(Theme.font(14, black: false)).foregroundStyle(Theme.red).padding(.top, 8) }
            }
            .padding(20)
        }
    }
}

/// The room: code, players, and for the host the stage choice and the start button.
@MainActor
struct MPLobbyView: View {
    @Environment(AppModel.self) private var model
    private var mp: Multiplayer { Multiplayer.shared }
    var body: some View {
        @Bindable var m = Multiplayer.shared
        CenteredScroll {
            Card {
                CardHeader(title: String(localized: "部屋")) { model.showTitle() }
                Text("部屋コード").font(Theme.font(14, black: false)).foregroundStyle(Theme.sub).padding(.top, 6)
                Text(mp.code).font(Theme.font(44)).kerning(8).monospacedDigit().foregroundStyle(Theme.pencil)
                if mp.phase != .off {
                    ShareLink(item: Skins.appURL, message: Text("なぞってランでいっしょに遊ぼう！ 部屋コード \(mp.code)")) { Text("友達を招待") }
                        .pencil(.plain, height: 44, font: 15).padding(.top, 4)
                }
                if mp.phase == .off {
                    Text(mp.message ?? String(localized: "つながらなかった。もう一度ためしてください"))
                        .font(Theme.font(15, black: false)).foregroundStyle(Theme.red).padding(.top, 6)
                    Button("もどる") { AudioEngine.shared.se(.button, vol: 0.45); model.openMultiplayer() }.pencil(.plain).padding(.top, 8)
                } else if mp.phase == .searching {
                    Text("同じコードの人を待っています…").font(Theme.font(15, black: false)).foregroundStyle(Theme.sub).padding(.top, 6)
                } else if mp.isHost {
                    Picker(String(localized: "ステージ"), selection: $m.stage) {
                        ForEach((0..<AppModel.NALL).filter { model.hostCanPick($0) }, id: \.self) { Text(model.stageName($0)).tag($0) }
                    }
                    .pickerStyle(.menu).tint(Theme.pencil)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.pencil, lineWidth: 3)).padding(.top, 8)
                    Button("スタート") { AudioEngine.shared.se(.button, vol: 0.45); mp.hostStart() }
                        .pencil(.yellow).padding(.top, 8).disabled(mp.playerCount < 2)
                } else {
                    Text(mp.hostPresent ? String(localized: "\(model.stageName(mp.stage))　ホストのスタートを待ってる") : String(localized: "ホストがいない"))
                        .font(Theme.font(15, black: false)).foregroundStyle(Theme.sub).padding(.top, 8)
                }
                Text("いる人（\(Multiplayer.maxPlayers)人まで）").font(Theme.font(14, black: false)).foregroundStyle(Theme.sub).padding(.top, 12)
                ForEach(mp.rows(inRound: false)) { r in
                    HStack {
                        Text(r.me ? String(localized: "\(r.name)（自分）") : r.name).lineLimit(1)
                        Spacer()
                        if r.host { Text("ホスト") }
                    }
                    .font(Theme.font(16, black: false)).foregroundStyle(r.me ? Theme.red : Theme.pencil).padding(.top, 4)
                }
            }
            .padding(20)
        }
    }
}

/// Results of a round: finishers by time, then the others by distance.
@MainActor
struct MPResultsView: View {
    @Environment(AppModel.self) private var model
    private var mp: Multiplayer { Multiplayer.shared }
    var body: some View {
        CenteredScroll {
            Card {
                Text("結果").font(Theme.font(28)).foregroundStyle(Theme.pencil)
                ForEach(Array(mp.rows(inRound: true).enumerated()), id: \.element.id) { i, r in
                    HStack {
                        Text("\(i + 1). " + (r.me ? String(localized: "\(r.name)（自分）") : r.name)).lineLimit(1)
                        Spacer()
                        Text(r.finish.map { String(localized: "\(String(format: "%.2f", $0)) 秒") }
                             ?? String(localized: "走行中 \(max(0, Int((r.x / 10).rounded()))) m"))
                            .font(Theme.font(16)).monospacedDigit()
                    }
                    .font(Theme.font(16, black: false)).foregroundStyle(r.me ? Theme.red : Theme.pencil).padding(.top, 6)
                }
                if model.rainbowNew {
                    Text("虹色のキャラをゲット！ 設定で選べる").font(Theme.font(15)).foregroundStyle(AngularGradient(colors: [.red, .orange, .yellow, .green, .blue, .purple, .red], center: .center)).padding(.top, 10)
                }
                if model.goldNew {
                    Text("金色のキャラをゲット！ 設定で選べる").font(Theme.font(15)).foregroundStyle(Color(hex: 0xa8841a)).padding(.top, 10)
                }
                if mp.isHost {
                    Button("もう一回") { AudioEngine.shared.se(.button, vol: 0.45); mp.hostStart() }.pencil(.yellow).padding(.top, 12)
                    Button("ステージを変える") { AudioEngine.shared.se(.button, vol: 0.45); mp.hostBackToLobby(); model.mpShowLobby() }
                        .pencil(.plain).padding(.top, 6)
                } else {
                    Text("ホストの操作を待ってる").font(Theme.font(14, black: false)).foregroundStyle(Theme.sub).padding(.top, 10)
                }
                Button("タイトルへ") { AudioEngine.shared.se(.button, vol: 0.45); model.showTitle() }.pencil(.plain).padding(.top, 6)
            }
            .padding(20)
        }
    }
}

/// The big countdown / 復活まで text over the race.
struct MPBanner: View {
    let text: String
    var body: some View {
        Text(text).font(Theme.font(56)).foregroundStyle(Theme.pencil)
            .shadow(color: .white, radius: 0, x: 3, y: 3).shadow(color: .white, radius: 0, x: -3, y: -3)
            .shadow(color: .white, radius: 0, x: 3, y: -3).shadow(color: .white, radius: 0, x: -3, y: 3)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center).offset(y: -80)
            .allowsHitTesting(false)
    }
}

/// 100人バトル: the room filling up to 100, then the race starts by itself.
@MainActor
struct BattleLobbyView: View {
    @Environment(AppModel.self) private var model
    private var b: Battle { Battle.shared }
    var body: some View {
        CenteredScroll {
            Card {
                CardHeader(title: String(localized: "100人バトル")) { model.leaveBattleLobby() }
                Text(verbatim: "\(b.count) / \(Battle.seats)").font(Theme.font(52)).monospacedDigit().foregroundStyle(Theme.pencil).padding(.top, 10)
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Rectangle().fill(.white)
                        Rectangle().fill(Theme.ink).frame(width: geo.size.width * CGFloat(b.count) / CGFloat(Battle.seats))
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.pencil, lineWidth: 2))
                }
                .frame(height: 14).padding(.top, 4)
                .animation(.easeOut(duration: 0.2), value: b.count)
                Text(b.count >= Battle.seats ? String(localized: "そろった！") : String(localized: "集まっています…"))
                    .font(Theme.font(16)).foregroundStyle(Theme.pencil).padding(.top, 10)
            }
            .padding(20)
        }
    }
}

/// 100人バトルの結果発表 (after the end-of-battle ad): the rank counts down from 100, then the table
/// (top 3 and the ones around me), my numbers, records and buttons.
@MainActor
struct BattleResultView: View {
    @Environment(AppModel.self) private var model
    @State private var shownRank = Battle.seats
    @State private var landed = false
    var body: some View {
        if let r = model.battleResult {
            CenteredScroll {
                Card {
                    HStack {
                        Text("100人バトル").font(Theme.font(14)).foregroundStyle(.white)
                            .padding(.horizontal, 8).padding(.vertical, 2)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Theme.pencil))
                        Spacer()
                        Text(model.battleDeath).font(Theme.font(14, black: false)).foregroundStyle(Theme.sub).lineLimit(1)
                    }
                    rankBlock(r).frame(maxWidth: .infinity).padding(.top, 12)
                    badges(r).frame(maxWidth: .infinity).padding(.top, 4).opacity(landed ? 1 : 0)
                    stats(r).padding(.top, 14)
                    table(r).padding(.top, 14)
                    Text(records(r)).font(Theme.font(13, black: false)).foregroundStyle(Theme.sub)
                        .frame(maxWidth: .infinity).padding(.top, 8)
                    buttons(r).padding(.top, 12).disabled(model.resultBusy)
                }
                .padding(20)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
            .safeAreaPadding(.vertical, 20)
            .task(id: r.rank * 100_000 + r.meters * 10 + r.falls) { await countDown(to: r.rank) }
        }
    }

    // MARK: pieces

    private func rankBlock(_ r: Battle.Outcome) -> some View {
        HStack(alignment: .lastTextBaseline, spacing: 2) {
            Text(String(localized: "\(shownRank)位")).font(Theme.font(r.rank == 1 ? 88 : 76)).monospacedDigit()
                .foregroundStyle(r.rank <= 3 && landed ? Theme.red : Theme.pencil)
                .contentTransition(.numericText(countsDown: true)).lineLimit(1).minimumScaleFactor(0.5)
            Text(verbatim: " / \(Battle.seats)").font(Theme.font(20, black: false)).foregroundStyle(Theme.sub)
        }
        .padding(.horizontal, 18)
        .background(alignment: .bottom) {   // the yellow highlighter swipe under the number
            RoundedRectangle(cornerRadius: 6).fill(Theme.coin)
                .frame(height: 30).rotationEffect(.degrees(-2)).offset(y: -10)
                .scaleEffect(x: landed ? 1 : 0, anchor: .leading)
        }
        .scaleEffect(landed ? 1 : 0.92)
        .animation(.spring(response: 0.35, dampingFraction: 0.55), value: landed)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func badges(_ r: Battle.Outcome) -> some View {
        HStack(spacing: 6) {
            if r.rank == 1 { chip(String(localized: "優勝！"), Theme.red) }
            else if r.rank <= 3 { chip(String(localized: "トップ3！"), Theme.red) }
            else if r.rank <= 10 { chip(String(localized: "トップ10！"), Theme.red) }
            if r.newBest { chip(String(localized: "自己ベスト更新！"), Theme.pencil) }
        }
        .frame(minHeight: 24)
    }
    private func chip(_ t: String, _ c: Color) -> some View {
        Text(t).font(Theme.font(14)).foregroundStyle(.white)
            .padding(.horizontal, 10).padding(.vertical, 3)
            .background(Capsule().fill(c))
    }

    private func stats(_ r: Battle.Outcome) -> some View {
        HStack(spacing: 8) {
            stat(String(localized: "タイム"), r.time.map(Self.clock) ?? "\(r.meters) m")
            stat(String(localized: "抜いた人"), String(localized: "\(r.passed)人"))
            stat(String(localized: "落ちた回数"), String(localized: "\(r.falls)回"))
        }
    }
    private func stat(_ label: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(label).font(Theme.font(12, black: false)).foregroundStyle(Theme.sub)
            Text(verbatim: value).font(Theme.font(20)).monospacedDigit().foregroundStyle(Theme.pencil).lineLimit(1).minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 8)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.pencil, lineWidth: 2))
    }

    private func table(_ r: Battle.Outcome) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(r.shown.enumerated()), id: \.offset) { i, e in
                if let e {
                    row(e)
                        .opacity(landed ? 1 : 0).offset(y: landed ? 0 : 8)
                        .animation(.easeOut(duration: 0.25).delay(Double(i) * 0.05), value: landed)
                } else {
                    Text(verbatim: "…").font(Theme.font(16)).foregroundStyle(Theme.sub).frame(height: 22)
                }
            }
        }
        .padding(.vertical, 6)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.pencil.opacity(0.25), lineWidth: 2))
    }
    private func row(_ e: Battle.Entry) -> some View {
        HStack(spacing: 8) {
            Text(verbatim: "\(e.rank)").font(Theme.font(15)).monospacedDigit()
                .foregroundStyle(e.rank <= 3 ? .white : Theme.pencil)
                .frame(width: 34, height: 26)
                .background(Capsule().fill(e.rank == 1 ? Theme.red : e.rank <= 3 ? Theme.pencil : .clear))
            Text(e.me ? String(localized: "\(e.name)（自分）") : e.name)
                .font(Theme.font(15, black: e.me)).foregroundStyle(e.me ? Theme.red : Theme.pencil).lineLimit(1)
            Spacer(minLength: 4)
            Text(verbatim: e.time.map(Self.clock) ?? "\(e.meters) m").font(Theme.font(15)).monospacedDigit()
                .foregroundStyle(e.me ? Theme.red : e.time == nil ? Theme.sub : Theme.pencil)
        }
        .padding(.horizontal, 10).frame(height: 32)
        .background { if e.me { RoundedRectangle(cornerRadius: 8).fill(Theme.coin.opacity(0.55)).padding(.horizontal, 4) } }
    }

    private func records(_ r: Battle.Outcome) -> String {
        r.best > 0 ? String(localized: "最高 \(r.best)位　/　優勝 \(r.wins)回") : ""
    }
    /// 1:05.32 / 54.30
    static func clock(_ s: Double) -> String {
        let m = Int(s) / 60, rest = s - Double(m * 60)
        return m > 0 ? String(format: "%d:%05.2f", m, rest) : String(format: "%.2f", rest)
    }

    @ViewBuilder private func buttons(_ r: Battle.Outcome) -> some View {
        VStack(spacing: 8) {
            Button("もう一回") { tap(); model.leaveResult { model.openBattle() } }.pencil(.yellow)
            Button("タイトルへ") { tap(); model.leaveResult { model.showTitle() } }.pencil(.plain)
            if model.showRemoveAdsOffer && !Purchases.shared.removeAds {
                Button {
                    tap(); Task { _ = await Purchases.shared.buy(Purchases.removeAdsID) }
                } label: {
                    Text(String(localized: "広告を消す") + (Purchases.shared.price(Purchases.removeAdsID).map { "（\($0)）" } ?? ""))
                }
                .pencil(.plain, height: 40, font: 14).disabled(Purchases.shared.busy)
            }
        }
    }

    /// 100 → my rank, fast at first and slowing down at the end, then the highlighter and the table come in
    private func countDown(to rank: Int) async {
        landed = false
        shownRank = Battle.seats
        let steps = 28
        for k in 1...steps {
            try? await Task.sleep(nanoseconds: 38_000_000)
            if Task.isCancelled { return }
            let u = Double(k) / Double(steps), e = 1 - pow(1 - u, 3)
            withAnimation(.easeOut(duration: 0.08)) { shownRank = Int((Double(Battle.seats) - Double(Battle.seats - rank) * e).rounded()) }
        }
        shownRank = rank
        landed = true
        Haptics.play(rank <= 10 ? .goal : .bottle)
    }
    private func tap() { AudioEngine.shared.se(.button, vol: 0.45) }
}
