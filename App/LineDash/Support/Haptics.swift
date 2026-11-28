import UIKit

/// One place for vibration (the prototype's `haptic()`), honouring the setting.
@MainActor
enum Haptics {
    enum Kind { case death, goal, bottle, test }
    static func play(_ k: Kind) {
        guard Store.shared.vibration else { return }
        switch k {
        case .death: UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        case .goal: UINotificationFeedbackGenerator().notificationOccurred(.success)
        case .bottle: UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.7)
        case .test: UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        }
    }
}
