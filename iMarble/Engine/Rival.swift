import Foundation

struct RivalProfile: Equatable, Sendable {
    var directionError: Double
    var forceError: Double
    /// Seconds of thinking before the faint aim appears.
    var wait: Double
}

extension Level {
    var rivalProfile: RivalProfile {
        switch self {
        case .kid: return RivalProfile(directionError: 0.22, forceError: 0.18, wait: 0.70)
        case .rival: return RivalProfile(directionError: 0.10, forceError: 0.08, wait: 0.50)
        case .champion: return RivalProfile(directionError: 0.045, forceError: 0.04, wait: 0.35)
        }
    }
}

struct RivalCandidate: Equatable, Sendable {
    var shot: Flick.Shot
    var report: ShotReport
    /// Estimated worth of the shot, before any level penalty.
    var value: Double

    var risky: Bool { report.burnt || report.stuck }
}

/// The rival is a pure function: state plus seed gives a flick.
/// It estimates its shots with the same engine the player uses.
enum Rival {
    /// How long the faint aim line stays before the flick.
    static let aimHold = 0.45
    static let speeds: [Double] = [300, 410, 530, 660, 800, 960]

    static func seed(hand: Int, turn: Int, index: Int, counter: Int = 0) -> UInt32 {
        fnv1a32("rival:\(hand):\(turn):\(index):\(counter)")
    }

    static func plan(state: MatchState, level: Level, seed: UInt32) -> Flick.Shot {
        var rng = SeededRandom(seed: seed)
        let evaluated = candidates(for: state).map { evaluate(state: state, shot: $0) }
        let chosen = choose(evaluated, level: level, rng: &rng)?.shot ?? fallback(for: state)
        return applyError(to: chosen, profile: level.rivalProfile, rng: &rng)
    }

    static func candidates(for state: MatchState) -> [Flick.Shot] {
        guard let s = state.shooter else { return [] }
        var shots: [Flick.Shot] = []
        for t in state.gameBodies {
            var pushes: [Vec2] = []
            let straight = (t.pos - s.pos).normalized
            switch state.mode {
            case .ring, .triangle:
                let radial = t.pos.normalized
                pushes = radial == .zero ? [straight] : [radial, straight]
            case .line:
                pushes = [Vec2(0, 1), straight]
            case .hole:
                pushes = [(Geometry.holeCenter - t.pos).normalized]
            }
            for d in pushes where d != .zero {
                let ghost = t.pos - d * (s.radius + t.radius)
                let aim = ghost - s.pos
                guard aim.length > 1 else { continue }
                let a = aim.normalized
                guard a.dot(d) > 0.15 else { continue }
                for speed in speeds {
                    shots.append(Flick.Shot(velocity: a * speed, side: .zero))
                }
            }
        }
        if state.mode == .hole {
            let toHole = Geometry.holeCenter - s.pos
            let distance = max(toHole.length - 12, 0)
            for arrival in [110.0, 190.0, 250.0] {
                let v0 = min((arrival * arrival + 2 * state.decade.deceleration * distance).squareRoot(), Flick.maxSpeed)
                shots.append(Flick.Shot(velocity: toHole.normalized * v0, side: .zero))
            }
        }
        return shots
    }

    static func evaluate(state: MatchState, shot: Flick.Shot) -> RivalCandidate {
        var copy = state
        copy.shoot(shot)
        let report = copy.runShot() ?? ShotReport(shooter: state.current)
        let me = state.current
        var value = Double(report.scored) * 10
        if report.continues { value += 4 }
        if report.handOver {
            if report.handWinner == me { value += 30 } else if report.handWinner == me.other { value -= 30 }
        }
        if report.matchOver {
            if report.matchWinner == me { value += 50 } else { value -= 50 }
        }
        if report.shooterSunk { value -= 2 }
        return RivalCandidate(shot: shot, report: report, value: value)
    }

    /// Level-aware choice. Returns nil when no candidate gains anything.
    static func choose(_ candidates: [RivalCandidate], level: Level, rng: inout SeededRandom) -> RivalCandidate? {
        let gaining = candidates.filter { $0.value > 0 }
        guard !gaining.isEmpty else { return nil }
        switch level {
        case .champion:
            let safe = gaining.filter { !$0.risky }
            let pool = safe.isEmpty ? gaining : safe
            return pool.max { $0.value < $1.value }
        case .rival:
            func score(_ c: RivalCandidate) -> Double { c.value - (c.risky ? 8 : 0) }
            let best = gaining.max { score($0) < score($1) }
            return best.flatMap { score($0) > 0 ? $0 : nil } ?? gaining.max { $0.value < $1.value }
        case .kid:
            let top = gaining.sorted { $0.value > $1.value }.prefix(4)
            let index = min(Int(rng.next() * Double(top.count)), top.count - 1)
            return top[top.startIndex + index]
        }
    }

    /// A short flick away from trouble when there is nothing to aim at.
    static func fallback(for state: MatchState) -> Flick.Shot {
        guard let s = state.shooter else { return Flick.Shot(velocity: Vec2(0, -260), side: .zero) }
        var away: Vec2
        switch state.mode {
        case .ring, .triangle: away = s.pos.normalized
        case .line: away = Vec2(0, -1)
        case .hole: away = (s.pos - Geometry.holeCenter).normalized
        }
        if away == .zero { away = Vec2(0, -1) }
        return Flick.Shot(velocity: away * 260, side: .zero)
    }

    static func applyError(to shot: Flick.Shot, profile: RivalProfile, rng: inout SeededRandom) -> Flick.Shot {
        let angle = profile.directionError * rng.signed()
        let force = 1 + profile.forceError * rng.signed()
        let speed = clamp(shot.velocity.length * force, Flick.minSpeed * 0.8, Flick.maxSpeed)
        return Flick.Shot(velocity: shot.velocity.normalized.rotated(by: angle) * speed, side: shot.side)
    }
}
