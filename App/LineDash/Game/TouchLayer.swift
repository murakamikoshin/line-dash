import SwiftUI
import UIKit

/// Raw UIKit touches for drawing (lower latency than a SwiftUI gesture). Only the first finger draws.
struct TouchLayer: UIViewRepresentable {
    let session: GameSession
    func makeUIView(context: Context) -> TouchView { let v = TouchView(); v.session = session; return v }
    func updateUIView(_ v: TouchView, context: Context) { v.session = session }

    final class TouchView: UIView {
        weak var session: GameSession?
        override init(frame: CGRect) {
            super.init(frame: frame)
            isMultipleTouchEnabled = false
            backgroundColor = .clear
        }
        required init?(coder: NSCoder) { fatalError() }
        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            for t in touches { session?.touchBegan(ObjectIdentifier(t), t.location(in: self)) }
        }
        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
            for t in touches { session?.touchMoved(ObjectIdentifier(t), t.location(in: self)) }
        }
        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
            for t in touches { session?.touchEnded(ObjectIdentifier(t)) }
        }
        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
            for t in touches { session?.touchEnded(ObjectIdentifier(t)) }
        }
    }
}
