import Foundation

/// Cosmetic effects only: dust, glints, fading and sinking marbles, squash on impact.
/// None of this touches the rules or the physics.
struct Effects {
    struct Particle {
        var pos: Vec2
        var vel: Vec2
        var age = 0.0
        var life: Double
        var size: Double
        var glint: Bool
    }

    struct Ghost {
        var kind: BodyKind
        var pos: Vec2
        var vel: Vec2
        var rolled: Double
        var radius: Double
        var age = 0.0
        var life: Double
        var sinkTarget: Vec2?
        var start: Vec2
    }

    struct Squash {
        var angle: Double
        var amount: Double
        var age = 0.0
        static let life = 0.12
    }

    var particles: [Particle] = []
    var ghosts: [Ghost] = []
    var squashes: [Int: Squash] = [:]
    private var rng = SeededRandom(seed: 0xC0FFEE)

    var isEmpty: Bool { particles.isEmpty && ghosts.isEmpty && squashes.isEmpty }

    mutating func update(dt: Double) {
        for i in particles.indices {
            particles[i].age += dt
            particles[i].pos += particles[i].vel * dt
            particles[i].vel *= particles[i].glint ? 0.94 : 0.9
        }
        particles.removeAll { $0.age >= $0.life }

        for i in ghosts.indices {
            var g = ghosts[i]
            g.age += dt
            if let target = g.sinkTarget {
                let p = min(g.age / g.life, 1)
                let ease = 1 - (1 - p) * (1 - p)
                g.pos = g.start + (target - g.start) * ease
                g.rolled += 0.4
            } else {
                let speed = g.vel.length
                let newSpeed = max(0, speed - 520 * dt)
                g.vel = speed > 0 ? g.vel * (newSpeed / speed) : .zero
                g.pos += g.vel * dt
                g.rolled += newSpeed * dt
            }
            ghosts[i] = g
        }
        ghosts.removeAll { $0.age >= $0.life }

        for key in Array(squashes.keys) {
            squashes[key]?.age += dt
            if let s = squashes[key], s.age >= Squash.life { squashes[key] = nil }
        }
    }

    mutating func dust(at point: Vec2, count: Int, strength: Double) {
        for _ in 0..<count {
            let angle = rng.next() * 2 * .pi
            let speed = (30 + 90 * rng.next()) * (0.5 + min(strength / 800, 1))
            particles.append(Particle(pos: point + Vec2.fromAngle(angle, length: 4 * rng.next()),
                                      vel: Vec2.fromAngle(angle, length: speed),
                                      life: 0.35 + 0.35 * rng.next(), size: 1.2 + 1.8 * rng.next(), glint: false))
        }
    }

    mutating func glints(around center: Vec2, spread: Double, count: Int) {
        for _ in 0..<count {
            let angle = rng.next() * 2 * .pi
            let r = spread * rng.next().squareRoot()
            particles.append(Particle(pos: center + Vec2.fromAngle(angle, length: r),
                                      vel: Vec2.fromAngle(angle, length: 20 + 60 * rng.next()),
                                      life: 0.6 + 0.6 * rng.next(), size: 3 + 4 * rng.next(), glint: true))
        }
    }

    mutating func squash(_ id: Int, angle: Double, amount: Double) {
        squashes[id] = Squash(angle: angle, amount: amount)
    }
}
