import SwiftUI

// Look of the prototype: graph-paper notebook, pencil black, red pen, yellow highlighter. Zen Maru Gothic.
enum Theme {
    static let paper = Color.white
    static let grid = Color(hex: 0xd6e4f3)
    static let pencil = Color(hex: 0x24242c)
    static let red = Color(hex: 0xe3342f)
    static let coin = Color(hex: 0xffd400)
    static let sub = Color(hex: 0x5c5f6a)
    static let ink = Color(hex: 0x8fd62a)
    static let abyss = Color(hex: 0x22222c)
    static let rival = Color(hex: 0xe0245e)

    static func font(_ size: CGFloat, black: Bool = true) -> Font {
        .custom(black ? "ZenMaruGothic-Black" : "ZenMaruGothic-Medium", fixedSize: size)
    }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xff) / 255, green: Double((hex >> 8) & 0xff) / 255,
                  blue: Double(hex & 0xff) / 255, opacity: alpha)
    }
}

/// The white card with a thick pencil border and a hard offset shadow.
struct Card<Content: View>: View {
    var maxWidth: CGFloat = 380
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .padding(20)
            .frame(maxWidth: maxWidth)
            // fill first, hard shadow behind it (a later .background is drawn further back)
            .background(RoundedRectangle(cornerRadius: 18).fill(Color.white))
            .background(RoundedRectangle(cornerRadius: 18).fill(Theme.pencil).offset(x: 6, y: 6))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(Theme.pencil, lineWidth: 3))
    }
}

enum ButtonKind { case yellow, plain, dark }

struct PencilButtonStyle: ButtonStyle {
    var kind: ButtonKind = .yellow
    var height: CGFloat = 48
    var fontSize: CGFloat = 17
    var shadow: CGFloat = 0
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        let bg: Color = kind == .yellow ? Theme.coin : kind == .dark ? Theme.pencil : .white
        let fg: Color = kind == .dark ? .white : Theme.pencil
        return configuration.label
            .font(Theme.font(fontSize))
            .lineLimit(1).minimumScaleFactor(0.55)   // long translations shrink instead of wrapping
            .padding(.horizontal, 6)
            .foregroundStyle(fg)
            .frame(maxWidth: .infinity, minHeight: height)
            .background(RoundedRectangle(cornerRadius: 12).fill(bg))
            .background(Group { if shadow > 0 { RoundedRectangle(cornerRadius: 12).fill(Theme.pencil).offset(x: shadow, y: shadow) } })
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.pencil, lineWidth: 3))
            .opacity(configuration.isPressed && enabled ? 0.75 : 1)   // disabled buttons keep full ink, like the prototype
            .contentShape(Rectangle())
    }
}

extension View {
    func pencil(_ kind: ButtonKind = .yellow, height: CGFloat = 48, font: CGFloat = 17, shadow: CGFloat = 0) -> some View {
        buttonStyle(PencilButtonStyle(kind: kind, height: height, fontSize: font, shadow: shadow))
    }
}

/// Small round-cornered icon button used on the title (sound, settings) and the HUD (quit).
struct IconButton<Icon: View>: View {
    var size: CGFloat = 44
    var shadow: CGFloat = 3
    var label: LocalizedStringKey
    var action: () -> Void
    @ViewBuilder var icon: Icon
    var body: some View {
        Button(action: action) {
            icon.frame(width: size, height: size)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.white))
                .background(Group { if shadow > 0 { RoundedRectangle(cornerRadius: 12).fill(Theme.pencil).offset(x: shadow, y: shadow) } })
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.pencil, lineWidth: 3))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label))
    }
}
