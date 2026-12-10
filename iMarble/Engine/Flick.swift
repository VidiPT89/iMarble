import Foundation

/// The flick: pull the shooter back and let go.
enum Flick {
    static let minPull = 12.0
    static let maxPull = 160.0
    static let minSpeed = 220.0
    static let maxSpeed = 1080.0
    static let maxGrabOffset = 40.0
    static let maxSideSpeed = 180.0
    static let grabDeadZone = 5.0
    static let maxRecoil = 10.0

    struct Shot: Equatable, Sendable {
        var velocity: Vec2
        var side: Vec2
        var power: Double { velocity.length }
    }

    /// Normalised power in [0, 1] for a pull of this length, or nil below the threshold.
    static func power(forPull length: Double) -> Double? {
        guard length >= minPull else { return nil }
        let pull = min(length, maxPull)
        return (pull - minPull) / (maxPull - minPull)
    }

    static func speed(forPull length: Double, sensitivity: Double = 1) -> Double? {
        guard let t = power(forPull: length) else { return nil }
        return lerp(minSpeed, maxSpeed, t) * sensitivity
    }

    /// - Parameters:
    ///   - pull: vector from the shooter centre to the finger, in board units.
    ///   - grab: where the finger first touched, relative to the shooter centre.
    ///   - sensitivity: the Settings value, 0.75 to 1.25.
    static func shot(pull: Vec2, grab: Vec2 = .zero, sensitivity: Double = 1) -> Shot? {
        guard let speed = speed(forPull: pull.length, sensitivity: sensitivity) else { return nil }
        let direction = (-pull).normalized
        var offset = grab.dot(direction.perp)
        if abs(offset) < grabDeadZone { offset = 0 }
        offset = clamp(offset, -maxGrabOffset, maxGrabOffset)
        let side = direction.perp * (-offset / maxGrabOffset * maxSideSpeed)
        return Shot(velocity: direction * speed, side: side)
    }

    /// How far the shooter visibly recoils towards the finger while pulling.
    static func recoil(forPull length: Double) -> Double {
        min(length, maxPull) / maxPull * maxRecoil
    }
}
