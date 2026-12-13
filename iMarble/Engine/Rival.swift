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

    /// Three Holes asks for soft, exact rolls into a hole a palm wide. With the
    /// knock-out errors every level would make every hole, and whoever starts would
    /// run the whole course and win, so here the hands are less steady.
    func rivalProfile(for mode: Mode, hunting: Bool = false) -> RivalProfile {
        var p = rivalProfile
        guard mode == .covas else { return p }
        switch self {
        case .kid: p.directionError = hunting ? 0.60 : 0.42; p.forceError = 0.28
        case .rival: p.directionError = hunting ? 0.40 : 0.24; p.forceError = 0.16
        case .champion: p.directionError = hunting ? 0.28 : 0.17; p.forceError = 0.11
        }
        return p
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
        var profile = level.rivalProfile(for: state.mode, hunting: state.mode == .covas && state.isMatador(state.current))
        if state.mode == .covas {
            // A short roll is not much easier than a long one: a thumb wobbles by about
            // the same width either way, so the angle error grows as the roll shortens.
            let reach = chosen.velocity.length * chosen.velocity.length / (2 * state.decade.deceleration)
            profile.directionError *= clamp((110 / max(reach, 1)).squareRoot(), 1, 2.2)
        }
        return applyError(to: chosen, profile: profile, rng: &rng)
    }

    /// Flicks that arrive at `target` at about these speeds, by the ground's friction.
    static func rolls(from start: Vec2, to target: Vec2, arrivals: [Double], spread: [Double] = [0],
                      deceleration: Double, stopShort: Double = 12) -> [Flick.Shot] {
        let to = target - start
        guard to.length > 1 else { return [] }
        let distance = max(to.length - stopShort, 0)
        var shots: [Flick.Shot] = []
        for angle in spread {
            for arrival in arrivals {
                let v0 = min((arrival * arrival + 2 * deceleration * distance).squareRoot(), Flick.maxSpeed)
                shots.append(Flick.Shot(velocity: to.normalized.rotated(by: angle) * v0, side: .zero))
            }
        }
        return shots
    }

    static func candidates(for state: MatchState) -> [Flick.Shot] {
        guard let s = state.shooter else { return [] }
        if state.mode == .covas {
            let decel = state.decade.deceleration
            if let next = state.nextCova(for: state.current) {
                return rolls(from: s.pos, to: Geometry.covas[next], arrivals: [70, 130, 190, 240],
                             spread: [0, -0.06, 0.06], deceleration: decel)
            }
            // A matador goes for the rival's marble, firmly enough to reach it.
            guard let prey = state.marble(of: state.current.other) else { return [] }
            return rolls(from: s.pos, to: prey.pos, arrivals: [150, 250, 360], spread: [0, -0.03, 0.03],
                         deceleration: decel, stopShort: 0)
        }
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
            case .covas:
                pushes = []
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
        let report = copy.runShot() ?? ShotReport()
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
        if state.mode == .covas && !report.matchOver {
            value += covasPosition(after: copy, player: me)
        }
        return RivalCandidate(shot: shot, report: report, value: value)
    }

    /// Three Holes: a little worth for ending near the next hole, or near the prey,
    /// and a little less for stopping close to a rival matador.
    static func covasPosition(after state: MatchState, player: Player) -> Double {
        guard let mine = state.marble(of: player) else { return 0 }
        var value = 0.0
        let target: Vec2?
        if let next = state.nextCova(for: player) {
            target = Geometry.covas[next]
        } else {
            target = state.marble(of: player.other)?.pos
        }
        if let target {
            value += 3 * (1 - min(mine.pos.distance(to: target), 220) / 220)
        }
        if state.isMatador(player.other), let hunter = state.marble(of: player.other) {
            value -= 2 * (1 - min(mine.pos.distance(to: hunter.pos), 160) / 160)
        }
        return max(value, 0.01)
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
        case .covas:
            let goal = state.nextCova(for: state.current).map { Geometry.covas[$0] } ?? Geometry.covas[1]
            away = (goal - s.pos).normalized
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
