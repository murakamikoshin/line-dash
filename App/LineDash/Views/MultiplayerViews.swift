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
