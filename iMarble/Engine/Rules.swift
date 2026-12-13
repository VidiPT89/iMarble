import Foundation

enum ShotOutcome: String, Equatable, Sendable {
    case out, sunk, burnt, miss
    /// Three Holes: the next hole of the run, a hole out of order,
    /// the last hole of the run, and the rival's marble hit by a matador.
    case cova, wrongCova, matador, killed
}

struct Tally: Equatable, Codable, Sendable {
    var me = 0
    var rival = 0

    subscript(_ p: Player) -> Int {
        get { p == .me ? me : rival }
        set { if p == .me { me = newValue } else { rival = newValue } }
    }

    var leader: Player? {
        if me == rival { return nil }
        return me > rival ? .me : .rival
    }
}

struct ShotReport: Equatable, Sendable {
    var outcome: ShotOutcome = .miss
    /// Marbles knocked out, or points in the hole.
    var scored = 0
    var shooterSunk = false
    var burnt = false
    /// The shooter stopped against the hole without falling in, or, in Three Holes,
    /// fell into a hole out of order.
    var stuck = false
    /// Three Holes: this shot finished the run of holes.
    var becameMatador = false
    /// Three Holes: a matador hit the rival's marble.
    var killed = false
    var continues = false
    var handOver = false
    var handWinner: Player?
    var matchOver = false
    var matchWinner: Player?

    var turnEnds: Bool { !continues }
}

enum MatchPhase: Equatable, Sendable {
    case aiming, rolling, handOver, matchOver
}

/// Per-match numbers kept for the records.
struct MatchStats: Equatable, Codable, Sendable {
    var handsPlayed = 0
    var handDraws = 0
    var handsWon = Tally()
    var knockedOut = Tally()
    var holes = Tally()
    var burnt = Tally()
}

enum MatchEvent: Equatable, Sendable {
    case physics(PhysicsEvent)
    /// A marble crossed the chalk and left the ground.
    case knockedOut(Body)
}

/// The rules of a match, on top of the physics. Pure value type: no clock, no drawing.
struct MatchState: Equatable, Sendable {
    static let handsToWin = 2
    static let holePointsToWin = 5

    let mode: Mode
    let decade: Decade
    let baseSeed: UInt32
    /// Calendar day for the daily schoolyard, `yyyy-MM-dd`.
    let dailyDate: String?
    /// Three Holes: how far along the run 1, 2, 3, 2, 1 each player is.
    /// The full run makes a matador.
    private(set) var covas = Tally()
    /// Three Holes: each player's own marble, which stays where it stops between turns.
    private(set) var marbleIDs: [Player: Int] = [:]

    private(set) var world: World
    private(set) var current: Player
    private(set) var handStarter: Player
    private(set) var hands = Tally()
    private(set) var points = Tally()
    private(set) var handScore = Tally()
    private(set) var lastHandScore = Tally()
    private(set) var handNumber = 0
    private(set) var drawStreak = 0
    private(set) var sudden = false
    private(set) var shotCount = 0
    private(set) var phase: MatchPhase = .aiming
    private(set) var shooterID: Int?
    private(set) var matchWinner: Player?
    private(set) var stats = MatchStats()
    private(set) var kinds: [Int: BodyKind] = [:]
    private var nextID = 0

    // Tracking for the shot in flight.
    private var shotScored: [Int] = []
    private var shotShooterSunk = false
    private var shotShooterCrossed = false
    private var shotNeutralsSunk = 0
    private var shotShooterCaptured = false
    private var shotOtherCaptured = false
    private var shotHitRival = false
    private var shotFromMatador = false

    init(mode: Mode, decade: Decade, seed: UInt32, dailyDate: String? = nil, starter: Player = .me) {
        self.mode = mode
        self.decade = decade
        self.baseSeed = seed
        self.dailyDate = dailyDate
        self.current = starter
        self.handStarter = starter
        self.world = World(deceleration: decade.deceleration)
        startHand()
    }

    // MARK: - Queries

    var shooter: Body? { shooterID.flatMap { world.body($0) } }

    var gameBodies: [Body] { world.bodies.filter { !$0.kind.isShooter } }

    /// Three Holes: the player's own marble, if it is on the ground yet.
    func marble(of player: Player) -> Body? { marbleIDs[player].flatMap { world.body($0) } }

    /// Three Holes: true once the player has gone 1, 2, 3, 2, 1.
    func isMatador(_ player: Player) -> Bool { covas[player] >= Geometry.covasRoute.count }

    /// Three Holes: the index of the next hole the player has to make, nil for a matador.
    func nextCova(for player: Player) -> Int? {
        isMatador(player) ? nil : Geometry.covasRoute[covas[player]]
    }

    func layoutSeed(forHand hand: Int) -> UInt32 {
        if let dailyDate {
            return hand == 0
                ? Layouts.daySeed(date: dailyDate, mode: mode)
                : fnv1a32(dailyDate + ":" + mode.salt + ":\(hand)")
        }
        return hand == 0 ? baseSeed : fnv1a32("\(baseSeed):\(hand)")
    }

    // MARK: - Hand setup

    private mutating func startHand() {
        var w: World
        switch mode {
        case .hole:
            w = World(deceleration: decade.deceleration, hole: Hole(center: Geometry.holeCenter))
        case .covas:
            w = World(deceleration: decade.deceleration, holes: Geometry.covas.map { Hole(center: $0) }, keepsCaptured: true)
        default:
            w = World(deceleration: decade.deceleration)
        }
        let positions = Layouts.positions(for: mode, seed: layoutSeed(forHand: handNumber))
        for (i, p) in positions.enumerated() {
            let tint: Int
            switch mode {
            case .ring: tint = i
            case .hole: tint = 6
            case .line, .triangle, .covas: tint = i % 6
            }
            let body = Body(id: makeID(), kind: .game(tint: tint), pos: p, radius: Geometry.gameRadius)
            kinds[body.id] = body.kind
            w.bodies.append(body)
        }
        world = w
        handScore = Tally()
        covas = Tally()
        marbleIDs = [:]
        phase = .aiming
        shooterID = nil
        placeShooter(for: current)
    }

    private mutating func makeID() -> Int {
        nextID += 1
        return nextID
    }

    private mutating func placeShooter(for player: Player) {
        if mode == .covas {
            // Each marble stays where it stopped. The first time, it goes down at the risco.
            if let id = marbleIDs[player], world.body(id) != nil {
                shooterID = id
                return
            }
            let body = Body(id: makeID(), kind: .shooter(player), pos: freeSpot(near: Geometry.risco),
                            radius: Geometry.shooterRadius)
            kinds[body.id] = body.kind
            world.bodies.append(body)
            marbleIDs[player] = body.id
            shooterID = body.id
            return
        }
        if let id = shooterID { world.remove(id: id) }
        let body = Body(id: makeID(), kind: .shooter(player), pos: freeSpot(near: Geometry.risco),
                        radius: Geometry.shooterRadius)
        kinds[body.id] = body.kind
        world.bodies.append(body)
        shooterID = body.id
    }

    private func freeSpot(near point: Vec2) -> Vec2 {
        let clearance = Geometry.shooterRadius + Geometry.gameRadius + 1
        func free(_ p: Vec2) -> Bool {
            world.bodies.allSatisfy { $0.pos.distance(to: p) >= clearance }
        }
        if free(point) { return point }
        for step in 1...8 {
            for sign in [1.0, -1.0] {
                let p = point + Vec2(sign * Double(step) * 18, 0)
                if free(p) { return p }
            }
        }
        return point + Vec2(0, -24)
    }

    // MARK: - Playing

    mutating func shoot(_ shot: Flick.Shot) {
        guard phase == .aiming, let id = shooterID else { return }
        world.flick(id: id, velocity: shot.velocity, side: shot.side)
        phase = .rolling
        shotScored = []
        shotShooterSunk = false
        shotShooterCrossed = false
        shotNeutralsSunk = 0
        shotShooterCaptured = false
        shotOtherCaptured = false
        shotHitRival = false
        shotFromMatador = mode == .covas && isMatador(current)
        shotCount += 1
    }

    struct StepResult: Sendable {
        var events: [MatchEvent] = []
        var report: ShotReport?
    }

    /// Advances one physics step and, when everything has stopped, resolves the shot.
    mutating func step() -> StepResult {
        var result = StepResult()
        guard phase == .rolling else { return result }
        let physics = world.step()
        for event in physics {
            result.events.append(.physics(event))
            switch event {
            case let .captured(id, _, _, _):
                if id == shooterID {
                    shotShooterSunk = true
                    shotShooterCaptured = true
                } else if mode == .hole {
                    shotNeutralsSunk += 1
                } else if mode == .covas && id == marbleIDs[current.other] {
                    shotOtherCaptured = true
                }
            case let .collision(a, b, _, _, _):
                if mode == .covas, let mine = shooterID, let theirs = marbleIDs[current.other],
                   Set([a, b]) == Set([mine, theirs]) {
                    shotHitRival = true
                }
            default:
                break
            }
        }

        switch mode {
        case .ring, .triangle:
            let radius = Geometry.ringRadius(for: mode) ?? Geometry.ringRadius
            for body in gameBodies where body.pos.length > radius {
                shotScored.append(body.id)
                world.remove(id: body.id)
                result.events.append(.knockedOut(body))
            }
        case .line:
            for body in gameBodies where body.pos.y > Geometry.goalY {
                shotScored.append(body.id)
                world.remove(id: body.id)
                result.events.append(.knockedOut(body))
            }
            if let s = shooter, s.pos.y > Geometry.goalY {
                shotShooterCrossed = true
            }
        case .hole, .covas:
            break
        }

        if world.isSettled {
            result.report = resolve()
        }
        return result
    }

    /// Runs the shot in flight until it stops. Used by tests and by the rival's estimates.
    @discardableResult
    mutating func runShot(maxSteps: Int = 120 * 20) -> ShotReport? {
        for _ in 0..<maxSteps {
            if let report = step().report { return report }
        }
        return nil
    }

    private mutating func resolve() -> ShotReport {
        let me = current
        var report = ShotReport()

        switch mode {
        case .ring, .triangle, .line:
            let outs = shotScored.count
            handScore[me] += outs
            stats.knockedOut[me] += outs
            report.scored = outs
            let burnt: Bool
            if mode == .line {
                burnt = shotShooterCrossed
            } else {
                let radius = Geometry.ringRadius(for: mode) ?? Geometry.ringRadius
                burnt = (shooter?.pos.length ?? .infinity) < radius
            }
            report.burnt = burnt
            if burnt { stats.burnt[me] += 1 }
            report.outcome = burnt ? .burnt : (outs > 0 ? .out : .miss)

            if sudden && outs > 0 {
                endHand(winner: me, report: &report)
            } else if gameBodies.isEmpty {
                endHand(winner: handScore.leader, report: &report)
            } else if burnt || outs == 0 {
                endTurn()
            } else {
                report.continues = true
                continueTurn()
            }

        case .hole:
            let sunk = shotShooterSunk
            let pts = shotNeutralsSunk + (sunk ? 2 : 0)
            points[me] += pts
            stats.holes[me] += shotNeutralsSunk + (sunk ? 1 : 0)
            report.scored = pts
            report.shooterSunk = sunk
            let stuck = !sunk && (shooter.map { $0.pos.distance(to: Geometry.holeCenter) < Geometry.stuckRadius } ?? false)
            report.stuck = stuck
            report.outcome = pts > 0 ? .sunk : .miss

            if points[me] >= MatchState.holePointsToWin || (sudden && pts > 0) {
                endHoleMatch(winner: me, report: &report)
            } else if gameBodies.isEmpty {
                if let leader = points.leader {
                    endHoleMatch(winner: leader, report: &report)
                } else {
                    sudden = true
                    endTurn()
                }
            } else if sunk || stuck || shotNeutralsSunk == 0 {
                endTurn()
            } else {
                report.continues = true
                continueTurn()
            }

        case .covas:
            resolveCovas(me: me, report: &report)
        }

        return report
    }

    private mutating func resolveCovas(me: Player, report: inout ShotReport) {
        // Knocked by you into their own next hole: luck, and it counts for them.
        if shotOtherCaptured, let theirs = marble(of: me.other), let hole = theirs.inHole,
           hole == nextCova(for: me.other) {
            covas[me.other] += 1
            stats.holes[me.other] += 1
        }
        if shotFromMatador && shotHitRival {
            report.killed = true
            report.outcome = .killed
            endSingleGame(winner: me, score: covas, report: &report)
            return
        }
        // Where the marble came to rest decides: a hole it fell into this shot.
        if shotShooterCaptured, let hole = shooter?.inHole {
            if let target = nextCova(for: me), hole == target {
                covas[me] += 1
                stats.holes[me] += 1
                report.scored = 1
                report.becameMatador = isMatador(me)
                report.outcome = report.becameMatador ? .matador : .cova
                report.continues = true
                continueTurn()
                return
            }
            report.stuck = true
            report.outcome = .wrongCova
        } else {
            report.outcome = .miss
        }
        endTurn()
    }

    private mutating func continueTurn() {
        phase = .aiming
    }

    private mutating func endTurn() {
        current = current.other
        placeShooter(for: current)
        phase = .aiming
    }

    private mutating func endHand(winner: Player?, report: inout ShotReport) {
        stats.handsPlayed += 1
        lastHandScore = handScore
        report.handOver = true
        report.handWinner = winner
        if let winner {
            hands[winner] += 1
            stats.handsWon[winner] += 1
            drawStreak = 0
            sudden = false
            if hands[winner] >= MatchState.handsToWin {
                matchWinner = winner
                report.matchOver = true
                report.matchWinner = winner
                phase = .matchOver
                return
            }
        } else {
            stats.handDraws += 1
            drawStreak += 1
            sudden = drawStreak >= 2
        }
        phase = .handOver
    }

    private mutating func endHoleMatch(winner: Player, report: inout ShotReport) {
        endSingleGame(winner: winner, score: points, report: &report)
    }

    /// The Hole and Three Holes are one game each: the first win is the match.
    private mutating func endSingleGame(winner: Player, score: Tally, report: inout ShotReport) {
        stats.handsPlayed += 1
        stats.handsWon[winner] += 1
        lastHandScore = score
        hands[winner] += 1
        matchWinner = winner
        report.handOver = true
        report.handWinner = winner
        report.matchOver = true
        report.matchWinner = winner
        phase = .matchOver
    }

    /// Sets up the next hand after a hand banner. Starters alternate.
    mutating func nextHand() {
        guard phase == .handOver else { return }
        handNumber += 1
        handStarter = handStarter.other
        current = handStarter
        startHand()
    }

    // MARK: - Test and estimate helpers

    /// Places bodies by hand. Only for tests and fixed cases.
    mutating func debugSetGameBodies(_ positions: [Vec2]) {
        world.bodies.removeAll { !$0.kind.isShooter }
        for p in positions {
            let body = Body(id: makeID(), kind: .game(tint: 0), pos: p, radius: Geometry.gameRadius)
            kinds[body.id] = body.kind
            world.bodies.append(body)
        }
    }

    mutating func debugSetHandScore(_ t: Tally) { handScore = t }

    mutating func debugSetPoints(_ t: Tally) { points = t }

    mutating func debugSetCovas(_ t: Tally) { covas = t }

    /// Three Holes: puts a player's marble down at a spot, in a hole if `hole` is given.
    mutating func debugPlaceMarble(_ player: Player, at p: Vec2, hole: Int? = nil) {
        if let id = marbleIDs[player] { world.remove(id: id) }
        var body = Body(id: makeID(), kind: .shooter(player), pos: p, radius: Geometry.shooterRadius)
        body.inHole = hole
        kinds[body.id] = body.kind
        world.bodies.append(body)
        marbleIDs[player] = body.id
        if player == current { shooterID = body.id }
    }
}
