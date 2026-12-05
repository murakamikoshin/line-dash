import SwiftUI
import LineDashCore

/// Choose the name shown in the endless ranking. Saving means agreeing to the rules written on the card.
@MainActor
struct RankingNameView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var text = Store.shared.nick
    @State private var bad = false
    private var ok: Bool { NameCode.encode(text) != nil }

    var body: some View {
        CenteredScroll {
            Card {
                CardHeader(title: String(localized: "ランキングの名前")) { dismiss() }
                note("ランキングに出る名前を決められます。名前は世界中の人に表示されます。")
                TextField("名前", text: $text)
                    .font(Theme.font(18)).foregroundStyle(Theme.pencil)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                    .padding(.horizontal, 12).frame(height: 48)
                    .background(RoundedRectangle(cornerRadius: 12).fill(.white))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.pencil, lineWidth: 3))
                    .padding(.top, 10)
                    .onChange(of: text) { _, _ in bad = false }
                note("英数字は10文字、かなは8文字、漢字などは4文字まで")
                if bad { Text("この名前は使えません").font(Theme.font(14, black: false)).foregroundStyle(Theme.red).padding(.top, 6) }
                note("ほかの人を傷つける名前、個人情報、なりすましは禁止です。違反した名前は表示されなくなります。")
                Button("利用のきまり") { openURL(RankingName.rulesURL) }.pencil(.plain, height: 40, font: 14).padding(.top, 8)
                Button("きまりに同意して保存") {
                    AudioEngine.shared.se(.button, vol: 0.45)
                    guard RankingName.isUsable(text) else { bad = true; return }
                    Store.shared.nick = NameCode.clean(text); dismiss()
                }
                .pencil(.yellow).padding(.top, 8).disabled(!ok).opacity(ok ? 1 : 0.4)
                note("次に記録を更新したときから、みんなに表示されます")
                if !Store.shared.nick.isEmpty {
                    Button("名前を消す") { AudioEngine.shared.se(.button, vol: 0.45); Store.shared.nick = ""; dismiss() }.pencil(.plain, height: 40, font: 14).padding(.top, 8)
                }
                note("名前を決めていない人は、Game Center のニックネームが出ます。")
                if !RankingBlocks.shared.hidden.isEmpty {
                    Button("表示しない人をもどす") { AudioEngine.shared.se(.button, vol: 0.45); RankingBlocks.shared.unhideAll() }.pencil(.plain, height: 40, font: 14).padding(.top, 8)
                }
            }
            .padding(20).frame(maxWidth: .infinity)
        }
        .presentationBackground(Color.white)
    }
    private func note(_ t: LocalizedStringKey) -> some View {
        Text(t).font(Theme.font(13, black: false)).foregroundStyle(Theme.sub).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 8)
    }
}
