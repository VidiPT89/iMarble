import XCTest
#if SWIFT_PACKAGE
@testable import MarbleCore
#else
@testable import iMarble
#endif

/// A roll from `from` that arrives at `to` at about `arrival` points per second.
private func roll(from: Vec2, to: Vec2, arrival: Double, decel: Double = 420) -> Flick.Shot {
    let d = to - from
    let v0 = (arrival * arrival + 2 * decel * max(d.length - 12, 0)).squareRoot()
    return Flick.Shot(velocity: d.normalized * v0, side: .zero)
}

final class CovasTests: XCTestCase {
    func testThreeHolesInARowAndOnlyTheShooterOnTheGround() {
        let s = MatchState(mode: .covas, decade: .seventies, seed: 1)
        XCTAssertEqual(s.world.holes.count, 3)
        XCTAssertTrue(s.world.keepsCaptured)
        XCTAssertTrue(s.gameBodies.isEmpty)
        XCTAssertEqual(s.world.bodies.count, 1, "The rival's marble is still in their hand")
        XCTAssertEqual(s.shooter?.pos, Geometry.risco)
        XCTAssertEqual(s.nextCova(for: .me), 0)
        XCTAssertEqual(Geometry.covasRoute, [0, 1, 2, 1, 0])
        // Straight line, the first hole nearest the risco.
        XCTAssertTrue(Geometry.covas.allSatisfy { $0.x == Geometry.risco.x })
        XCTAssertLessThan(Geometry.covas[0].y, Geometry.covas[1].y)
        XCTAssertLessThan(Geometry.covas[1].y, Geometry.covas[2].y)
    }

    func testMakingTheNextHoleKeepsTheTurnAndTheMarbleStaysInIt() {
        var s = MatchState(mode: .covas, decade: .seventies, seed: 1)
        s.shoot(roll(from: Geometry.risco, to: Geometry.covas[0], arrival: 150))
        let r = s.runShot()!
        XCTAssertEqual(r.outcome, .cova)
        XCTAssertTrue(r.continues)
        XCTAssertEqual(s.current, .me)
        XCTAssertEqual(s.covas.me, 1)
        XCTAssertEqual(s.nextCova(for: .me), 1)
        XCTAssertEqual(s.shooter?.pos, Geometry.covas[0], "The marble rests in the hole")
        XCTAssertEqual(s.shooter?.inHole, 0)

        // From inside hole 1, on to hole 2: the hole it sits in does not hold it back.
        s.shoot(roll(from: Geometry.covas[0], to: Geometry.covas[1], arrival: 150))
        let second = s.runShot()!
        XCTAssertEqual(second.outcome, .cova)
        XCTAssertEqual(s.covas.me, 2)
        XCTAssertEqual(s.shooter?.inHole, 1)
    }

    func testMissingPassesTheTurnAndTheMarbleStaysWhereItStopped() {
        var s = MatchState(mode: .covas, decade: .seventies, seed: 1)
        s.shoot(Flick.Shot(velocity: Vec2(300, 200), side: .zero))
        let r = s.runShot()!
        XCTAssertEqual(r.outcome, .miss)
        XCTAssertTrue(r.turnEnds)
        XCTAssertEqual(s.current, .rival)
        let mine = s.marble(of: .me)
        XCTAssertNotNil(mine, "Your marble stays on the ground")
        XCTAssertNotEqual(mine?.pos, Geometry.risco)
        XCTAssertNotNil(s.shooter)
        XCTAssertNotEqual(s.shooter?.id, mine?.id, "The rival puts their own marble down")
        XCTAssertEqual(s.world.bodies.count, 2)

        // Back to you: you play from where your marble stopped, not from the risco.
        s.shoot(Flick.Shot(velocity: Vec2(-300, 0), side: .zero))
        s.runShot()
        XCTAssertEqual(s.current, .me)
        XCTAssertEqual(s.shooter?.id, mine?.id)
        XCTAssertNotEqual(s.shooter?.pos, Geometry.risco)
    }

    func testAHoleOutOfOrderEndsTheTurnWithoutProgress() {
        var s = MatchState(mode: .covas, decade: .seventies, seed: 1)
        // Next is hole 1; drop into hole 2 from the side.
        s.debugPlaceMarble(.me, at: Geometry.covas[1] + Vec2(-120, 0))
        s.shoot(roll(from: Geometry.covas[1] + Vec2(-120, 0), to: Geometry.covas[1], arrival: 150))
        let r = s.runShot()!
        XCTAssertEqual(r.outcome, .wrongCova)
        XCTAssertTrue(r.stuck)
        XCTAssertTrue(r.turnEnds)
        XCTAssertEqual(s.covas.me, 0)
        XCTAssertEqual(s.marble(of: .me)?.inHole, 1)
    }

    func testTheLastHoleMakesAMatadorWhoKeepsPlaying() {
        var s = MatchState(mode: .covas, decade: .seventies, seed: 1)
        s.debugSetCovas(Tally(me: 4, rival: 0))
        s.debugPlaceMarble(.me, at: Geometry.covas[1], hole: 1)
        s.shoot(roll(from: Geometry.covas[1], to: Geometry.covas[0], arrival: 150))
        let r = s.runShot()!
        XCTAssertEqual(r.outcome, .matador)
        XCTAssertTrue(r.becameMatador)
        XCTAssertTrue(r.continues)
        XCTAssertTrue(s.isMatador(.me))
        XCTAssertNil(s.nextCova(for: .me))
    }

    func testAMatadorHittingTheRivalWinsTheMatch() {
        var s = MatchState(mode: .covas, decade: .seventies, seed: 1)
        s.debugSetCovas(Tally(me: 5, rival: 2))
        s.debugPlaceMarble(.rival, at: Vec2(60, 120))
        s.debugPlaceMarble(.me, at: Vec2(60, -60))
        s.shoot(Flick.Shot(velocity: Vec2(0, 600), side: .zero))
        let r = s.runShot()!
        XCTAssertTrue(r.killed)
        XCTAssertEqual(r.outcome, .killed)
        XCTAssertTrue(r.matchOver)
        XCTAssertEqual(r.matchWinner, .me)
        XCTAssertEqual(s.phase, .matchOver)
        XCTAssertEqual(s.lastHandScore, Tally(me: 5, rival: 2))
    }

    func testHittingTheRivalBeforeTheRunIsDoneDoesNothing() {
        var s = MatchState(mode: .covas, decade: .seventies, seed: 1)
        s.debugSetCovas(Tally(me: 3, rival: 2))
        s.debugPlaceMarble(.rival, at: Vec2(60, 120))
        s.debugPlaceMarble(.me, at: Vec2(60, -60))
        s.shoot(Flick.Shot(velocity: Vec2(0, 600), side: .zero))
        let r = s.runShot()!
        XCTAssertFalse(r.killed)
        XCTAssertFalse(r.matchOver)
        XCTAssertEqual(s.current, .rival)
    }

    func testKnockingTheRivalIntoTheirNextHoleCountsForThem() {
        var s = MatchState(mode: .covas, decade: .seventies, seed: 1)
        s.debugPlaceMarble(.rival, at: Geometry.covas[0] + Vec2(0, -40))
        s.debugPlaceMarble(.me, at: Geometry.covas[0] + Vec2(0, -100))
        s.shoot(Flick.Shot(velocity: Vec2(0, 330), side: .zero))
        let r = s.runShot()!
        XCTAssertEqual(s.marble(of: .rival)?.inHole, 0, "The rival's marble went into hole 1")
        XCTAssertEqual(s.covas.rival, 1)
        XCTAssertEqual(s.covas.me, 0)
        XCTAssertTrue(r.turnEnds)
        XCTAssertEqual(s.current, .rival)
        XCTAssertEqual(s.nextCova(for: .rival), 1)
    }

    func testANudgedMarbleSettlesBackToTheBottomOfItsHole() {
        var w = World(deceleration: 420, holes: Geometry.covas.map { Hole(center: $0) }, keepsCaptured: true)
        var b = Body(id: 1, kind: .shooter(.me), pos: Geometry.covas[1] + Vec2(8, 0), radius: Geometry.shooterRadius)
        b.inHole = 1
        b.vel = Vec2(5, 0)
        w.bodies = [b]
        for _ in 0..<10 { w.step() }
        XCTAssertEqual(w.bodies[0].pos, Geometry.covas[1], "It cannot rest hanging over the pit")
        XCTAssertEqual(w.bodies[0].inHole, 1)
    }

    func testWinningThreeHolesOpensTheMatadorGlass() {
        var p = PlayerProgress()
        var stats = MatchStats()
        stats.handsPlayed = 1
        stats.handsWon = Tally(me: 1, rival: 0)
        let o = p.record(MatchSummary(mode: .covas, level: .kid, decade: .seventies, dailyDate: nil,
                                      winner: .me, forKeeps: false, stats: stats), today: "2026-12-13")
        XCTAssertTrue(o.newlyUnlocked.contains(.matador))
        XCTAssertTrue(p.records.modesWon.contains("covas"))
    }

    /// Rival against rival, by the same rules: every match ends, and in a sensible number of shots.
    func testRivalAgainstRivalFinishes() {
        for level in Level.allCases {
            var lengths: [Int] = []
            var starterWins = 0
            for seed in UInt32(1)...UInt32(40) {
                var s = MatchState(mode: .covas, decade: .seventies, seed: seed, starter: seed % 2 == 0 ? .me : .rival)
                var shots = 0
                while s.phase != .matchOver && shots < 400 {
                    let flick = Rival.plan(state: s, level: level, seed: fnv1a32("\(seed):\(shots)"))
                    s.shoot(flick)
                    XCTAssertNotNil(s.runShot())
                    shots += 1
                }
                XCTAssertEqual(s.phase, .matchOver, "\(level) seed \(seed) never ended")
                lengths.append(shots)
                if s.matchWinner == (seed % 2 == 0 ? .me : .rival) { starterWins += 1 }
            }
            let mean = Double(lengths.reduce(0, +)) / Double(lengths.count)
            print("covas \(level): mean \(mean) shots, min \(lengths.min()!), max \(lengths.max()!), starter won \(starterWins)/40")
        }
    }
}
