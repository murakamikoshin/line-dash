import SwiftUI
import CoreText
enum Theme {
    static let pencil = Color(red: 0x24/255, green: 0x24/255, blue: 0x2c/255), coin = Color(red: 1, green: 0xd4/255, blue: 0)
    static let sub = Color(red: 0x5c/255, green: 0x5f/255, blue: 0x6a/255), grid = Color(red: 0xd6/255, green: 0xe4/255, blue: 0xf3/255)
    static func font(_ s: CGFloat, black: Bool = true) -> Font { .custom(black ? "ZenMaruGothic-Black" : "ZenMaruGothic-Medium", fixedSize: s) }
}
struct Paper: View {
    var body: some View {
        Canvas { c, s in
            c.fill(Path(CGRect(origin: .zero, size: s)), with: .color(.white))
            var p = Path(); var x = 0.0
            while x < s.width { p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x, y: s.height)); x += 32 }
            var y = 0.0
            while y < s.height { p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: s.width, y: y)); y += 32 }
            c.stroke(p, with: .color(Theme.grid), lineWidth: 1)
        }
    }
}
// Same layout as App/LineDash/Views/ShopViews.swift (ExShopView and ShopButtons), with the prices filled in.
struct ExShop: View {
    var body: some View {
        Card {
            HStack { Text("EXステージ").font(Theme.font(28)).foregroundStyle(Theme.pencil); Spacer(); Button("もどる") {}.pencil(.plain).frame(width: 96) }
            Text("赤い棒人間とのレースを含む、20のEXステージ。本編をクリアしていなくても遊べます。")
                .font(Theme.font(15, black: false)).foregroundStyle(Theme.sub).padding(.top, 8)
            Button("EXパックを買う（¥300）") {}.pencil(.yellow).padding(.top, 10)
            Button("購入を復元") {}.pencil(.plain).padding(.top, 6)
        }.padding(20)
    }
}
struct Settings: View {
    var bundle = false
    var body: some View {
        Card {
            HStack { Text("設定").font(Theme.font(28)).foregroundStyle(Theme.pencil); Spacer(); Button("もどる") {}.pencil(.plain).frame(width: 96) }
            Text("ショップ").font(Theme.font(14, black: false)).foregroundStyle(Theme.sub).padding(.top, 14)
            HStack(spacing: 8) {
                Button {} label: { VStack(spacing: 0) { Text("広告を消す"); Text("¥300").font(Theme.font(11, black: false)) } }.pencil(.plain, height: 52)
                Button {} label: { VStack(spacing: 0) { Text("EXパック"); Text("¥300").font(Theme.font(11, black: false)) } }.pencil(.plain, height: 52)
            }.padding(.top, 6)
            if bundle { Button {} label: { VStack(spacing: 0) { Text("広告を消す＋EXパック"); Text("¥500").font(Theme.font(11, black: false)) } }.pencil(.plain, height: 52).padding(.top, 8) }
            Button("購入を復元") {}.pencil(.plain, height: 40, font: 14).padding(.top, 8)
        }.padding(20)
    }
}
@MainActor func shot<V: View>(_ v: V, _ name: String) {
    let view = ZStack { Paper(); v }.frame(width: 430, height: 932)
    let r = ImageRenderer(content: view); r.scale = 3
    guard let img = r.cgImage else { print("fail"); return }
    let rep = NSBitmapImageRep(cgImage: img)
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: name)); print("wrote", name, img.width, img.height)
}
@main struct M { @MainActor static func main() {
    for f in ["ZenMaruGothic-Black", "ZenMaruGothic-Medium"] {
        CTFontManagerRegisterFontsForURL(URL(fileURLWithPath: "/Users/murakami/Desktop/line-dash/App/LineDash/Resources/Fonts/\(f).ttf") as CFURL, .process, nil)
    }
    shot(ExShop(), "iap_expack.png"); shot(Settings(), "iap_removeads.png"); shot(Settings(bundle: true), "bundle.png")
} }
