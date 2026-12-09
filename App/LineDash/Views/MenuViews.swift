import SwiftUI
import LineDashCore

// Title, stage select, result, endless lobby and settings: the prototype's overlay cards.

@MainActor
struct TitleView: View {
    @Environment(AppModel.self) private var model
    let landscape: Bool
    let size: CGSize

    var body: some View {
        ZStack(alignment: .topTrailing) {
            if landscape {
                HStack(alignment: .bottom, spacing: 16) {
                    titleText.frame(maxHeight: .infinity, alignment: .top)
                    Spacer()
                    buttons.frame(maxWidth: 300)
                }
                .padding(.horizontal, 24).padding(.top, 14).padding(.bottom, 12)
            } else {
                VStack {
                    titleText.padding(.top, size.height * 0.09)
                    Spacer()
                    buttons.frame(maxWidth: 400).padding(.bottom, 28)
                }
                .padding(.horizontal, 20)
            }
            HStack(spacing: 12) {
                IconButton(label: "設定", action: { AudioEngine.shared.se(.button, vol: 0.45); model.showSettings() }) { GearIcon() }
                IconButton(label: model.soundOn ? "音を消す" : "音を出す", action: { model.toggleSound(); AudioEngine.shared.se(.button, vol: 0.45) }) { SpeakerIcon(on: model.soundOn) }
            }
            .padding(.top, 12).padding(.trailing, landscape ? 16 : 12)
        }
    }

    private var titleText: some View {
        let size: CGFloat = landscape ? 46 : min(64, max(32, size.width * 0.115))
        return ZStack {
            Text("なぞってラン").font(Theme.font(size)).foregroundStyle(Theme.coin).offset(x: 5, y: 5)
            ForEach(0..<4) { i in
                Text("なぞってラン").font(Theme.font(size)).foregroundStyle(.white)
                    .offset(x: i % 2 == 0 ? 3 : -3, y: i < 2 ? 3 : -3)
            }
            Text("なぞってラン").font(Theme.font(size)).foregroundStyle(Theme.pencil)
        }
        .lineLimit(1).fixedSize()
        .rotationEffect(.degrees(-2))
    }

    private var buttons: some View {
        VStack(spacing: 0) {
            Button("ステージ選択へ") { tap(); model.showSelect(ex: false) }
                .pencil(.yellow, height: landscape ? 48 : 64, font: landscape ? 19 : 22, shadow: 4)
            HStack(spacing: 8) {
                Button("エンドレス") { tap(); model.showEndless() }.pencil(.plain, height: landscape ? 40 : 48, shadow: 4)
                Button("みんなで") { tap(); model.openMultiplayer() }
                    .pencil(.plain, height: landscape ? 40 : 48, shadow: 4)
            }
            .padding(.top, 14)
            Button("EXステージ") { tap(); model.openEx() }
                .pencil(.dark, height: landscape ? 40 : 48, shadow: 4).padding(.top, landscape ? 8 : 14)
            Text("クリア \(model.clearedCount) / \(AppModel.NC)　/　エンドレス最高 \(model.endlessBest) m")
                .font(Theme.font(landscape ? 12 : 14, black: false)).foregroundStyle(Theme.sub)
                .frame(maxWidth: .infinity)
                .background(RoundedRectangle(cornerRadius: 8).fill(.white))
                .padding(.top, landscape ? 6 : 12)
            if !Store.shared.rainbowSkin {
                Button { tap(); model.openInvite() } label: {
                    HStack(spacing: 6) {
                        Circle().fill(Color(hex: 0xc9a227)).frame(width: 12, height: 12).overlay(Circle().stroke(Theme.pencil, lineWidth: 1.5))
                        Circle().fill(AngularGradient(colors: [.red, .orange, .yellow, .green, .blue, .purple, .red], center: .center))
                            .frame(width: 12, height: 12).overlay(Circle().stroke(Theme.pencil, lineWidth: 1.5))
                        Text("友達を招待して金・虹色のキャラをもらおう").lineLimit(1).minimumScaleFactor(0.6)
                    }
                }
                .pencil(.plain, height: landscape ? 34 : 40, font: landscape ? 12 : 14, shadow: 3)
                .padding(.top, landscape ? 6 : 10)
            }
        }
    }
    private func tap() { AudioEngine.shared.se(.button, vol: 0.45) }
}

/// Header row of a card: title + "もどる".
@MainActor
struct CardHeader: View {
    let title: String
    let back: () -> Void
    var body: some View {
        HStack {
            Text(title).font(Theme.font(28)).foregroundStyle(Theme.pencil).lineLimit(1).minimumScaleFactor(0.6)
            Spacer()
            Button("もどる") { AudioEngine.shared.se(.button, vol: 0.45); back() }.pencil(.plain).frame(width: 96)
        }
    }
}

@MainActor
struct SelectView: View {
    @Environment(AppModel.self) private var model
    let ex: Bool
    let landscape: Bool
    @State private var page = 0
    @State private var popped: Int? = nil

    var body: some View {
        let groups: [Range<Int>] = ex ? [AppModel.NC..<AppModel.NALL] : (model.cleared[29] != nil ? [0..<30, 30..<AppModel.NC] : [0..<30])
        let cols = landscape ? 10 : 5
        CenteredScroll {
            Card(maxWidth: landscape ? 780 : 520) {
                CardHeader(title: ex ? String(localized: "EXステージ") : String(localized: "ステージ選択")) { model.showTitle() }
                if !ex {
                    Text(groups.count > 1 ? "横にスクロールすると31〜60" : "クリアすると次のステージが開く。黄色はクリア済み")
                        .font(Theme.font(14, black: false)).foregroundStyle(Theme.sub).padding(.top, 6)
                }
                TabView(selection: $page) {
                    ForEach(groups.indices, id: \.self) { k in
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: landscape ? 6 : 8), count: cols), spacing: landscape ? 6 : 8) {
                            ForEach(Array(groups[k]), id: \.self) { i in tile(i) }
                        }
                        .padding(2)
                        .frame(maxHeight: .infinity, alignment: .top)
                        .tag(k)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .frame(height: gridHeight(count: groups.map(\.count).max() ?? 30, cols: cols))
                .padding(.top, landscape ? 8 : 12)
                if groups.count > 1 {
                    HStack(spacing: 10) {
                        ForEach(groups.indices, id: \.self) { k in
                            Circle().fill(k == page ? Theme.pencil : .white).frame(width: 12, height: 12)
                                .overlay(Circle().stroke(Theme.pencil, lineWidth: 2))
                                .onTapGesture { withAnimation { page = k } }
                                .accessibilityLabel(Text(k == 0 ? "1〜30" : "31〜60"))
                        }
                    }
                    .frame(maxWidth: .infinity).padding(.top, landscape ? 8 : 12)
                }
            }
            .padding(landscape ? 8 : 20)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .onAppear {
            page = !ex && groups.count > 1 && model.clearedCount >= 30 ? 1 : 0
            if let f = model.freshTile { model.freshTile = nil; if !UIAccessibility.isReduceMotionEnabled { popped = f } }
        }
    }

    private func gridHeight(count: Int, cols: Int) -> CGFloat {
        let rows = CGFloat((count + cols - 1) / cols), h: CGFloat = landscape ? 46 : 56, gap: CGFloat = landscape ? 6 : 8
        return rows * h + (rows - 1) * gap + 4
    }

    @ViewBuilder private func tile(_ i: Int) -> some View {
        let isEx = i >= AppModel.NC
        let done = model.cleared[i] != nil, half = done && model.assist.contains(i)
        let open = model.unlocked(i)
        let fill: AnyShapeStyle = half ? AnyShapeStyle(StripeFill()) : done ? AnyShapeStyle(Theme.coin) : isEx ? AnyShapeStyle(Theme.pencil) : AnyShapeStyle(Color.white)
        Button {
            AudioEngine.shared.se(.button, vol: 0.45)
            model.play(stage: i)
        } label: {
            VStack(spacing: 2) {
                Text(isEx ? "EX\(i - AppModel.NC + 1)" : "\(i + 1)")
                    .font(Theme.font(isEx ? (landscape ? 14 : 16) : (landscape ? 18 : 20)))
                    .foregroundStyle(isEx && !done ? .white : Theme.pencil)
                if isEx && Stages.sections[i].rival != nil {
                    Text("RACE").font(Theme.font(10)).kerning(0.8).foregroundStyle(done ? Color(hex: 0xd6001c) : Color(hex: 0xff2244))
                }
            }
            .frame(maxWidth: .infinity, minHeight: landscape ? 46 : 56)
            .background(RoundedRectangle(cornerRadius: 12).fill(fill))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.pencil, lineWidth: 3))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!open)
        .opacity(open ? 1 : 0.3)
        .accessibilityLabel(Text(model.stageName(i)))
        .modifier(TilePop(active: popped == i))
    }
}

/// Diagonal white / pale-yellow stripes: a stage cleared only with a revive.
struct StripeFill: ShapeStyle {
    func resolve(in environment: EnvironmentValues) -> some ShapeStyle {
        ImagePaint(image: Image(uiImage: Self.tileImage), scale: 1)
    }
    static let tileImage: UIImage = {
        let s: CGFloat = 17
        return UIGraphicsImageRenderer(size: CGSize(width: s, height: s)).image { ctx in
            UIColor.white.setFill(); ctx.fill(CGRect(x: 0, y: 0, width: s, height: s))
            UIColor(red: 1, green: 0.914, blue: 0.541, alpha: 1).setStroke()
            let p = UIBezierPath()
            for k in -1...1 { p.move(to: CGPoint(x: CGFloat(k) * s, y: s)); p.addLine(to: CGPoint(x: CGFloat(k) * s + s, y: 0)) }
            p.lineWidth = 6; p.stroke()
        }
    }()
}

struct TilePop: ViewModifier {
    let active: Bool
    @State private var scale: CGFloat = 1
    func body(content: Content) -> some View {
        content.scaleEffect(scale)
            .onAppear { if active { run() } }
            .onChange(of: active) { _, a in if a { run() } }
    }
    /// add.css tilepop: 0.7 s after a 0.15 s delay, scale .55 -> 1.18 (55%) -> 1
    private func run() {
        scale = 0.55
        withAnimation(.easeOut(duration: 0.385).delay(0.15)) { scale = 1.18 }
        withAnimation(.easeInOut(duration: 0.315).delay(0.535)) { scale = 1 }
    }
}

/// The prototype's `.ov`: the card sits in the middle, and scrolls when it is taller than the screen.
struct CenteredScroll<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        GeometryReader { g in
            ScrollView {
                content.frame(maxWidth: .infinity, minHeight: g.size.height)
            }
        }
    }
}

@MainActor
struct ResultView: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        if let r = model.result {
            CenteredScroll {
                Card {
                    Text(r.title).font(Theme.font(28)).foregroundStyle(Theme.pencil).padding(.bottom, 8)
                    Text(r.big).font(Theme.font(44)).monospacedDigit().foregroundStyle(Theme.pencil)
                    Text(r.sub).font(Theme.font(14, black: false)).foregroundStyle(Theme.sub)
                    if r.endless { RankingView(reloadKey: model.rankingReload) }
                    VStack(spacing: 8) {
                        if r.endless {
                            Button("もう一回") { tap(); model.leaveResult { model.playEndless() } }.pencil(.yellow)
                            Button("タイトルへ") { tap(); model.leaveResult { model.showTitle() } }.pencil(.plain)
                        } else if let st = r.stage {
                            if r.win {
                                if r.hasNext { Button("次のステージへ") { tap(); model.leaveResult { model.play(stage: st + 1) } }.pencil(.yellow) }
                                Button("もう一回") { tap(); model.leaveResult { model.play(stage: st) } }.pencil(.plain)
                                if r.replay != nil {
                                    Button {
                                        tap(); model.exportReplay()
                                    } label: {
                                        if let p = model.replayProgress { Text("動画を作成中… \(Int(p * 100))%") } else { Text("リプレイを動画で共有") }
                                    }
                                    .pencil(.plain).disabled(model.replayProgress != nil)
                                }
                            } else {
                                Button("もう一回") { tap(); model.leaveResult { model.play(stage: st) } }.pencil(.yellow)
                                if r.canRevive { Button(model.reviveNeedsAd ? "広告を見て復活（1回だけ）" : "復活する（1回だけ）") { tap(); model.revive() }.pencil(.plain) }
                                if r.canSkip && model.skipAvailable { Button(model.skipNeedsAd ? "広告を見て次のステージへ" : "次のステージへ") { tap(); model.skipStage() }.pencil(.plain) }
                            }
                            Button("ステージ選択") { tap(); model.leaveResult { model.showSelect(ex: st >= AppModel.NC) } }.pencil(.plain)
                        }
                        if model.showRemoveAdsOffer && !Purchases.shared.removeAds {
                            Button {
                                tap(); Task { _ = await Purchases.shared.buy(Purchases.removeAdsID) }
                            } label: {
                                Text(String(localized: "広告を消す") + (Purchases.shared.price(Purchases.removeAdsID).map { "（\($0)）" } ?? ""))
                            }
                            .pencil(.plain, height: 40, font: 14).disabled(Purchases.shared.busy)
                        }
                    }
                    .padding(.top, 8)
                    .disabled(model.resultBusy)
                }
                .padding(20)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxHeight: .infinity)
            .safeAreaPadding(.vertical, 20)
        }
    }
    private func tap() { AudioEngine.shared.se(.button, vol: 0.45) }
}

@MainActor
struct EndlessView: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        let day = Daily.key()
        CenteredScroll {
            Card {
                CardHeader(title: String(localized: "エンドレス")) { model.showTitle() }
                Text("今日のコース \(day % 10000 / 100)/\(day % 100)（朝5時に変わる）　今日のベスト \(model.dayBest) m　/　歴代 \(model.endlessBest) m")
                    .font(Theme.font(14, black: false)).foregroundStyle(Theme.sub).padding(.top, 6)
                Button("スタート") { AudioEngine.shared.se(.button, vol: 0.45); model.playEndless() }.pencil(.yellow).padding(.top, 8)
                RankingView()
            }
            .padding(20)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaPadding(.vertical, 20)
    }
}

@MainActor
struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var invite: Int? = nil
    var body: some View {
        @Bindable var m = model
        CenteredScroll {
            Card {
                CardHeader(title: String(localized: "設定")) { model.showTitle() }
                Text("キャラの色").font(Theme.font(14, black: false)).foregroundStyle(Theme.sub).padding(.top, 10)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                    ForEach(Skins.all.indices, id: \.self) { i in
                        let locked = !Skins.unlocked(i)
                        Button {
                            AudioEngine.shared.se(.button, vol: 0.45)
                            if locked { invite = invite == i ? nil : i } else { m.skin = i }
                        } label: {
                            HStack(spacing: 6) {
                                Group {
                                    if Skins.all[i].rainbow {
                                        Circle().fill(AngularGradient(colors: [.red, .orange, .yellow, .green, .blue, .purple, .red], center: .center))
                                    } else {
                                        Circle().fill(Skins.all[i].hex.map { Color(hex: $0) } ?? Theme.pencil)
                                    }
                                }
                                .frame(width: 14, height: 14)
                                .overlay(Circle().stroke(Theme.pencil, lineWidth: 2))
                                Text(LocalizedStringKey(Skins.all[i].name))
                                if locked { LockIcon().frame(width: 12, height: 14) }
                            }
                            .opacity(locked ? 0.5 : 1)
                        }
                        .pencil(i == model.skin ? .yellow : .plain, height: 44, font: 13)
                    }
                }
                .padding(.top, 6)
                if let i = invite, !Skins.unlocked(i) {
                    Group {
                        if Skins.all[i].rainbow {
                            Text("ちがう友達5人と「みんなで遊ぶ」の部屋でいっしょに走るともらえる（\(Store.shared.friendIDs.count)/5）")
                        } else {
                            Text("友達と「みんなで遊ぶ」の部屋でいっしょに走るともらえる")
                        }
                    }
                    .font(Theme.font(14, black: false)).foregroundStyle(Theme.sub).padding(.top, 8)
                    ShareLink(item: Skins.appURL, message: Text("なぞってランでいっしょに遊ぼう！")) { Text("友達を招待") }
                        .pencil(.yellow, height: 44, font: 15).padding(.top, 6)
                    Button("みんなで遊ぶへ") { AudioEngine.shared.se(.button, vol: 0.45); model.openMultiplayer() }
                        .pencil(.plain, height: 44, font: 15).padding(.top, 4)
                }
                Text("振動").font(Theme.font(14, black: false)).foregroundStyle(Theme.sub).padding(.top, 14)
                HStack(spacing: 8) {
                    Button("オン") { AudioEngine.shared.se(.button, vol: 0.45); m.vibration = true; Haptics.play(.test) }.pencil(model.vibration ? .yellow : .plain, height: 44, font: 13)
                    Button("オフ") { AudioEngine.shared.se(.button, vol: 0.45); m.vibration = false }.pencil(model.vibration ? .plain : .yellow, height: 44, font: 13)
                }
                .padding(.top, 6)
                Text("ショップ").font(Theme.font(14, black: false)).foregroundStyle(Theme.sub).padding(.top, 14)
                ShopButtons()
                Text("フォント：Zen Maru Gothic（SIL Open Font License 1.1）").font(Theme.font(10, black: false)).foregroundStyle(Theme.sub).padding(.top, 14)
            }
            .padding(20)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaPadding(.vertical, 20)
        .onAppear { if let k = model.settingsInvite { invite = k; model.settingsInvite = nil } }
    }
}

/// A small padlock drawn with lines (the locked gold skin).
struct LockIcon: View {
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            var shackle = Path()
            shackle.move(to: CGPoint(x: w * 0.22, y: h * 0.5))
            shackle.addLine(to: CGPoint(x: w * 0.22, y: h * 0.32))
            shackle.addArc(center: CGPoint(x: w / 2, y: h * 0.32), radius: w * 0.28, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            shackle.addLine(to: CGPoint(x: w * 0.78, y: h * 0.5))
            ctx.stroke(shackle, with: .color(Theme.pencil), lineWidth: 1.8)
            ctx.fill(Path(roundedRect: CGRect(x: 0, y: h * 0.48, width: w, height: h * 0.52), cornerRadius: 2), with: .color(Theme.pencil))
        }
    }
}
