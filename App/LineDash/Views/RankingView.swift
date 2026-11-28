import SwiftUI

/// "世界ランキング" with 今日 / 歴代 tabs (Game Center), used in the endless lobby and on the endless result card.
@MainActor
struct RankingView: View {
    @State private var tab: GameCenter.Tab = .today
    var reloadKey: Int = 0
    private var gc: GameCenter { GameCenter.shared }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("世界ランキング").font(Theme.font(14, black: false)).foregroundStyle(Theme.sub).padding(.top, 12)
            HStack(spacing: 8) {
                tabButton(.today, "今日")
                tabButton(.allTime, "歴代")
            }
            .padding(.top, 6)
            Text(message).font(Theme.font(14, black: false)).foregroundStyle(Theme.sub).padding(.top, 6)
            VStack(spacing: 2) {
                ForEach(gc.rows) { r in
                    HStack {
                        Text("\(r.rank). \(r.name)").lineLimit(1)
                        Spacer()
                        Text("\(r.meters) m").font(Theme.font(15)).monospacedDigit()
                    }
                    .font(Theme.font(15, black: false))
                    .foregroundStyle(r.me ? Theme.red : Theme.pencil)
                }
            }
            .padding(.top, 6)
        }
        .task(id: "\(tab)-\(reloadKey)") { await gc.load(tab) }
    }

    private var message: String {
        switch gc.state {
        case .loading, .idle: return String(localized: "読み込み中…")
        case .signedOut: return String(localized: "ランキングは Game Center にサインインすると見られる")
        case .failed: return String(localized: "ランキングを読み込めなかった")
        case .loaded:
            if gc.rows.isEmpty { return tab == .today ? String(localized: "今日はまだ誰も登録してない") : String(localized: "まだ誰も登録してない") }
            if let r = gc.myRank { return String(localized: "あなたは \(r)位 / \(gc.total)人") }
            return ""
        }
    }

    private func tabButton(_ t: GameCenter.Tab, _ label: LocalizedStringKey) -> some View {
        Button(label) { AudioEngine.shared.se(.button, vol: 0.45); tab = t }
            .pencil(t == tab ? .yellow : .plain, height: 40)
    }
}
