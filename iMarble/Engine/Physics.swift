import Foundation

enum Player: Int, Codable, CaseIterable, Sendable {
    case me, rival
    var other: Player { self == .me ? .rival : .me }
}

enum BodyKind: Equatable, Sendable {
    case shooter(Player)
    /// A marble in play. The tint index only changes how it is drawn.
    case game(tint: Int)

    var isShooter: Bool {
        if case .shooter = self { return true }
        return false
    }
}

struct Body: Identifiable, Equatable, Sendable {
    let id: Int
    var kind: BodyKind
    var pos: Vec2
    var vel: Vec2 = .zero
    /// Short sideways velocity from an off-centre flick. Decays on its own.
    var side: Vec2 = .zero
    var radius: Double
    /// Distance rolled so far. Drives the turning core in the drawing.
    var rolled: Double = 0
    /// Position before the last step, for interpolated drawing.
    var prevPos: Vec2
    /// True while the marble is crossing the lip of the hole too fast.
    var onLip = false
    /// The hole this marble is resting in, or starting from. That hole leaves it
    /// alone until it has rolled clear of the rim.
    var inHole: Int?

    init(id: Int, kind: BodyKind, pos: Vec2, radius: Double) {
        self.id = id
        self.kind = kind
        self.pos = pos
        self.prevPos = pos
        self.radius = radius
    }

    var motion: Vec2 { vel + side }
    var isMoving: Bool { vel != .zero || side != .zero }
}

struct Hole: Equatable, Sendable {
    var center: Vec2
    var visualRadius: Double = 22
    var captureRadius: Double = 16
    var captureSpeed: Double = 280
}

enum PhysicsEvent: Equatable, Sendable {
    case collision(a: Int, b: Int, point: Vec2, normal: Vec2, strength: Double)
    case wall(id: Int, point: Vec2, strength: Double)
    case captured(id: Int, hole: Int, at: Vec2, velocity: Vec2)
    case lipKiss(id: Int, at: Vec2)
}

/// Fixed-step marble physics. No drawing, no settings: it is given the
/// ground friction and runs in steps of 1/120 s.
struct World: Equatable, Sendable {
    static let dt = 1.0 / 120.0
    static let halfWidth = 180.0
    static let halfHeight = 250.0
    static let restitution = 0.58
    static let tangentialLoss = 0.15
    static let stopSpeed = 8.0
    static let sideTimeConstant = 0.28
    /// After this many seconds a shot is damped until it stops.
    static let dampAfter = 2.0
    static let extraDamping = 900.0
    static let correctionPasses = 8

    var bodies: [Body] = []
    var deceleration: Double
    var holes: [Hole]
    /// False: a captured marble leaves the ground (The Hole). True: it stays
    /// at the bottom of the hole and plays out from there (Three Holes).
    var keepsCaptured: Bool
    /// Seconds since the last flick.
    var shotClock: Double = 0

    init(deceleration: Double, hole: Hole? = nil) {
        self.init(deceleration: deceleration, holes: hole.map { [$0] } ?? [], keepsCaptured: false)
    }

    init(deceleration: Double, holes: [Hole], keepsCaptured: Bool) {
        self.deceleration = deceleration
        self.holes = holes
        self.keepsCaptured = keepsCaptured
    }

    var isSettled: Bool { !bodies.contains { $0.isMoving } }

    func index(of id: Int) -> Int? { bodies.firstIndex { $0.id == id } }

    func body(_ id: Int) -> Body? { bodies.first { $0.id == id } }

    mutating func flick(id: Int, velocity: Vec2, side: Vec2 = .zero) {
        guard let i = index(of: id) else { return }
        bodies[i].vel = velocity
        bodies[i].side = side
        shotClock = 0
    }

    mutating func remove(id: Int) {
        bodies.removeAll { $0.id == id }
    }

    @discardableResult
    mutating func step() -> [PhysicsEvent] {
        let dt = World.dt
        var events: [PhysicsEvent] = []
        shotClock += dt
        let sideDecay = exp(-dt / World.sideTimeConstant)
        let damping = shotClock > World.dampAfter

        // 1. Friction and motion.
        for i in bodies.indices {
            bodies[i].prevPos = bodies[i].pos
            guard bodies[i].isMoving else { continue }
            var b = bodies[i]
            let speed = b.vel.length
            if speed > 0 {
                var newSpeed = speed - deceleration * dt
                if damping { newSpeed -= World.extraDamping * dt }
                b.vel = newSpeed > 0 ? b.vel * (newSpeed / speed) : .zero
            }
            b.side = b.side * sideDecay
            if damping { b.side = b.side * 0.9 }
            if b.motion.length < World.stopSpeed && b.vel.length < World.stopSpeed {
                b.vel = .zero
                b.side = .zero
            }
            let move = b.motion * dt
            b.pos += move
            b.rolled += move.length
            bodies[i] = b
        }

        // 2. The holes: a gentle slope, a capture, or a kiss on the lip.
        if !holes.isEmpty {
            var captured: [Int] = []
            for i in bodies.indices {
                var b = bodies[i]
                for (k, hole) in holes.enumerated() {
                    let toCenter = hole.center - b.pos
                    let d = toCenter.length
                    if b.inHole == k {
                        // Resting in this hole, or climbing out of it. Nudged but not out:
                        // it settles back to the bottom instead of hanging over the pit.
                        if d > hole.visualRadius + 2 {
                            b.inHole = nil
                        } else if d > 0.5 && d < hole.visualRadius && b.motion.length < World.stopSpeed * 2 {
                            b.pos = hole.center
                            b.vel = .zero
                            b.side = .zero
                        }
                        continue
                    }
                    let speed = b.motion.length
                    // Three Holes: a marble whose centre comes to a stop over the pit drops in;
                    // it cannot rest on thin air at the edge.
                    let restsOverPit = keepsCaptured && d < hole.visualRadius && speed < World.stopSpeed * 2
                    if (d < hole.captureRadius && speed < hole.captureSpeed) || restsOverPit {
                        events.append(.captured(id: b.id, hole: k, at: b.pos, velocity: b.motion))
                        if keepsCaptured {
                            b.pos = hole.center
                            b.vel = .zero
                            b.side = .zero
                            b.onLip = false
                            b.inHole = k
                        } else {
                            captured.append(b.id)
                        }
                        break
                    }
                    if d < hole.visualRadius {
                        if speed >= hole.captureSpeed {
                            if !b.onLip {
                                b.onLip = true
                                // Deterministic deflection: away from the side it touched.
                                let v = b.motion
                                let cross = v.x * toCenter.y - v.y * toCenter.x
                                let angle = (cross >= 0 ? -1.0 : 1.0) * 0.32 * (1 - d / hole.visualRadius + 0.3)
                                b.vel = v.rotated(by: angle) * 0.88
                                b.side = .zero
                                events.append(.lipKiss(id: b.id, at: b.pos))
                            }
                        } else if speed > 0 || d > 1 {
                            // A slow marble on the rim leans towards the centre.
                            b.vel += toCenter.normalized * (520 * World.dt)
                        }
                    } else if d > hole.visualRadius + 2 && b.onLip && holes.allSatisfy({ $0.center.distance(to: b.pos) > $0.visualRadius + 2 }) {
                        b.onLip = false
                    }
                }
                bodies[i] = b
            }
            if !captured.isEmpty {
                bodies.removeAll { captured.contains($0.id) }
            }
        }

        // 3. Collisions between marbles, along the normal.
        let e = World.restitution
        let n = bodies.count
        if n > 1 {
            for i in 0..<(n - 1) {
                for j in (i + 1)..<n {
                    let delta = bodies[j].pos - bodies[i].pos
                    let minD = bodies[i].radius + bodies[j].radius
                    let distSq = delta.lengthSquared
                    guard distSq < minD * minD else { continue }
                    let dist = distSq.squareRoot()
                    let normal = dist > 1e-9 ? delta / dist : Vec2(0, 1)
                    // Fold the curve into the main velocity on contact.
                    bodies[i].vel += bodies[i].side
                    bodies[i].side = .zero
                    bodies[j].vel += bodies[j].side
                    bodies[j].side = .zero
                    let rv = bodies[j].vel - bodies[i].vel
                    let vn = rv.dot(normal)
                    if vn < 0 {
                        let impulse = (1 + e) / 2 * vn
                        bodies[i].vel += normal * impulse
                        bodies[j].vel -= normal * impulse
                        let tangent = normal.perp
                        let vt = rv.dot(tangent)
                        let tLoss = World.tangentialLoss / 2 * vt
                        bodies[i].vel += tangent * tLoss
                        bodies[j].vel -= tangent * tLoss
                        let point = bodies[i].pos + normal * bodies[i].radius
                        events.append(.collision(a: bodies[i].id, b: bodies[j].id, point: point, normal: normal, strength: -vn))
                    }
                }
            }
            // Positional correction, so marbles never pass through each other.
            for _ in 0..<World.correctionPasses {
                var moved = false
                for i in 0..<(n - 1) {
                    for j in (i + 1)..<n {
                        let delta = bodies[j].pos - bodies[i].pos
                        let minD = bodies[i].radius + bodies[j].radius
                        let distSq = delta.lengthSquared
                        guard distSq < (minD - 0.01) * (minD - 0.01) else { continue }
                        let dist = distSq.squareRoot()
                        let normal = dist > 1e-9 ? delta / dist : Vec2(0, 1)
                        let push = (minD - dist) / 2 + 0.001
                        bodies[i].pos -= normal * push
                        bodies[j].pos += normal * push
                        moved = true
                    }
                }
                if !moved { break }
            }
        }

        // 4. The low lip around the board: marbles bounce and stay.
        for i in bodies.indices {
            var b = bodies[i]
            let maxX = World.halfWidth - b.radius
            let maxY = World.halfHeight - b.radius
            var hit = 0.0
            if b.pos.x > maxX {
                b.pos.x = maxX
                hit = max(hit, abs(b.vel.x))
                b.vel.x = -abs(b.vel.x) * e
                b.side.x = -abs(b.side.x) * e
            } else if b.pos.x < -maxX {
                b.pos.x = -maxX
                hit = max(hit, abs(b.vel.x))
                b.vel.x = abs(b.vel.x) * e
                b.side.x = abs(b.side.x) * e
            }
            if b.pos.y > maxY {
                b.pos.y = maxY
                hit = max(hit, abs(b.vel.y))
                b.vel.y = -abs(b.vel.y) * e
                b.side.y = -abs(b.side.y) * e
            } else if b.pos.y < -maxY {
                b.pos.y = -maxY
                hit = max(hit, abs(b.vel.y))
                b.vel.y = abs(b.vel.y) * e
                b.side.y = abs(b.side.y) * e
            }
            if hit > 20 {
                events.append(.wall(id: b.id, point: b.pos, strength: hit))
            }
            bodies[i] = b
        }

        return events
    }
}
