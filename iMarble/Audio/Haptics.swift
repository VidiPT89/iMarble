import UIKit

/// Haptic feedback. Two impacts less than 50 ms apart count as one.
@MainActor
final class Haptics {
    static let shared = Haptics()

    enum Kind { case light, medium, rigid }

    var enabled = true
    private let light = UIImpactFeedbackGenerator(style: .light)
    private let medium = UIImpactFeedbackGenerator(style: .medium)
    private let rigid = UIImpactFeedbackGenerator(style: .rigid)
    private let notice = UINotificationFeedbackGenerator()
    private var last: CFTimeInterval = 0

    private init() {}

    func prepare() {
        guard enabled else { return }
        light.prepare()
        medium.prepare()
    }

    func play(_ kind: Kind) {
        guard enabled else { return }
        let now = CACurrentMediaTime()
        guard now - last >= 0.05 else { return }
        last = now
        switch kind {
        case .light: light.impactOccurred(intensity: 0.7)
        case .medium: medium.impactOccurred()
        case .rigid:
            rigid.impactOccurred(intensity: 1)
            notice.notificationOccurred(.warning)
        }
    }
}
