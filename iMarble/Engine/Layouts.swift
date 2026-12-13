import Foundation

enum Mode: String, Codable, CaseIterable, Sendable {
    case ring, hole, line, triangle
    /// The three holes (búlica): 1, 2, 3 and back to 2 and 1, then hunt the rival.
    case covas

    /// The Hole and Three Holes are played as one game, not to two hands.
    var isSingleGame: Bool { self == .hole || self == .covas }

    /// Salt for the daily layout seed.
    var salt: String {
        switch self {
        case .ring: return "roda"
        case .hole: return "buraco"
        case .line: return "linha"
        case .triangle: return "triangulo"
        case .covas: return "covas"
        }
    }
}

enum Level: String, Codable, CaseIterable, Sendable {
    case kid, rival, champion
}

enum Decade: Int, Codable, CaseIterable, Sendable {
    case sixties = 60, seventies = 70, eighties = 80, nineties = 90

    /// Ground friction, as a deceleration in points per second squared.
    var deceleration: Double { self == .nineties ? 320 : 420 }
}

enum Geometry {
    static let risco = Vec2(0, -200)
    static let ringRadius = 108.0
    static let ringSpawnRadius = 48.0
    static let minSeparation = 32.0
    static let triangleRadius = 100.0
    static let triangleSpacing = 32.0
    static let holeCenter = Vec2(0, 40)
    static let stuckRadius = 70.0
    static let lineY = 40.0
    static let lineSpacing = 36.0
    static let goalY = 150.0
    static let gameRadius = 14.0
    static let shooterRadius = 16.0
    static let maxPlacementTries = 80
    /// Three holes in a straight line, the first one nearest the risco.
    static let covas = [Vec2(0, -55), Vec2(0, 45), Vec2(0, 145)]
    /// The run of holes, by index into `covas`: 1, 2, 3, 2, 1.
    static let covasRoute = [0, 1, 2, 1, 0]

    /// The chalk ring for a mode, if it has one.
    static func ringRadius(for mode: Mode) -> Double? {
        switch mode {
        case .ring: return ringRadius
        case .triangle: return triangleRadius
        default: return nil
        }
    }
}

enum Layouts {
    static func daySeed(date: String, mode: Mode) -> UInt32 {
        fnv1a32(date + ":" + mode.salt)
    }

    /// Starting positions of the marbles in play for a mode.
    static func positions(for mode: Mode, seed: UInt32) -> [Vec2] {
        var rng = SeededRandom(seed: seed)
        switch mode {
        case .ring:
            return place(count: 6, rng: &rng, avoidHole: false) { rng in
                let r = Geometry.ringSpawnRadius * rng.next().squareRoot()
                let a = rng.next() * 2 * .pi
                return Vec2.fromAngle(a, length: r)
            }
        case .hole:
            let base = rng.next() * .pi / 2
            var k = 0
            return place(count: 4, rng: &rng, avoidHole: true) { rng in
                let a = base + Double(k % 4) * .pi / 2 + rng.signed() * 0.22
                let r = rng.range(42, 58)
                k += 1
                return Geometry.holeCenter + Vec2.fromAngle(a, length: r)
            }
        case .line:
            return (0..<7).map { i in
                Vec2(Double(i - 3) * Geometry.lineSpacing, Geometry.lineY)
            }
        case .triangle:
            let rotation = rng.signed() * 6 * .pi / 180
            let rowGap = Geometry.triangleSpacing * 3.0.squareRoot() / 2
            var points: [Vec2] = []
            // Back row (north) has four, the tip (south) points at the shooter.
            let rows = [4, 3, 2, 1]
            for (r, count) in rows.enumerated() {
                let y = (1.5 - Double(r)) * rowGap
                for c in 0..<count {
                    let x = (Double(c) - Double(count - 1) / 2) * Geometry.triangleSpacing
                    points.append(Vec2(x, y).rotated(by: rotation))
                }
            }
            return points
        case .covas:
            // No marbles in play: only the two shooters, on their way round the holes.
            return []
        }
    }

    private static func place(count: Int, rng: inout SeededRandom, avoidHole: Bool,
                              candidate: (inout SeededRandom) -> Vec2) -> [Vec2] {
        var points: [Vec2] = []
        let minSep = Geometry.minSeparation
        let holeClear = 16 + Geometry.gameRadius
        for _ in 0..<count {
            var chosen: Vec2?
            var last = Vec2.zero
            for _ in 0..<Geometry.maxPlacementTries {
                let p = candidate(&rng)
                last = p
                if avoidHole && p.distance(to: Geometry.holeCenter) < holeClear { continue }
                if points.allSatisfy({ $0.distance(to: p) >= minSep }) {
                    chosen = p
                    break
                }
            }
            if chosen == nil {
                // Out of tries: push the last candidate away from its neighbours
                // along the vector between centres, to the minimum separation.
                var p = last
                for _ in 0..<24 {
                    var pushed = false
                    for q in points where q.distance(to: p) < minSep {
                        let away = (p - q).normalized
                        p = q + (away == .zero ? Vec2(1, 0) : away) * (minSep + 0.01)
                        pushed = true
                    }
                    if !pushed { break }
                }
                chosen = p
            }
            points.append(chosen!)
        }
        return points
    }
}
