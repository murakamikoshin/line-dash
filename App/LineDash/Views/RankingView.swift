import SwiftUI

/// "世界ランキング" with 今日 / 歴代 tabs (Game Center), used in the endless lobby and on the endless result card.
@MainActor
struct RankingView: View {
    @State private var tab: GameCenter.Tab = .allTime   // 今日 is thin while there are few players: 歴代 first
    var reloadKey: Int = 0
    @State private var naming = false
    @State private var picked: GameCenter.Row? = nil
    @State private var localReload = 0
    @Environment(\.openURL) private var openURL
    private var gc: GameCenter { GameCenter.shared }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("世界ランキング").font(Theme.font(14, black: false)).foregroundStyle(Theme.sub).padding(.top, 12)
            HStack(spacing: 8) {
                tabButton(.allTime, "歴代")
                tabButton(.today, "今日")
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
                    .contentShape(Rectangle())
                    .onTapGesture { if r.me { naming = true } else { picked = r } }
                    .accessibilityAddTraits(.isButton)
                }
            }
            .padding(.top, 6)
            if gc.state != .signedOut {
                Button("ランキングの名前") { AudioEngine.shared.se(.button, vol: 0.45); naming = true }
                    .pencil(.plain, height: 40, font: 14).padding(.top, 8)
            }
        }
        .task(id: "\(tab)-\(reloadKey)-\(localReload)") { await gc.load(tab) }
        .sheet(isPresented: $naming, onDismiss: { localReload += 1 }) { RankingNameView() }
        .confirmationDialog(picked?.name ?? "", isPresented: Binding(get: { picked != nil }, set: { if !$0 { picked = nil } }), titleVisibility: .visible, presenting: picked) { r in
            Button("通報して表示しない", role: .destructive) {
                RankingBlocks.shared.hide(r.id); localReload += 1
                if let u = RankingName.reportURL(r) { openURL(u) { ok in if !ok { openURL(RankingName.contactURL) } } }
            }
            Button("この人を表示しない") { RankingBlocks.shared.hide(r.id); localReload += 1 }
        }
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
