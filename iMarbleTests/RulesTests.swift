import XCTest
#if SWIFT_PACKAGE
@testable import MarbleCore
#else
@testable import iMarble
#endif

private func shot(_ vx: Double, _ vy: Double) -> Flick.Shot {
    Flick.Shot(velocity: Vec2(vx, vy), side: .zero)
}

/// A spread of flicks from the risco, to check rule invariants on many real outcomes.
private func sweep() -> [Flick.Shot] {
    var shots: [Flick.Shot] = []
    for angleStep in -8...8 {
        let a = Double.pi / 2 + Double(angleStep) * 0.03
        for speed in stride(from: 300.0, through: 1080.0, by: 130.0) {
            shots.append(Flick.Shot(velocity: Vec2.fromAngle(a, length: speed), side: .zero))
        }
    }
    return shots
}

final class RingTests: XCTestCase {
    func testRingStartsWithSixMarblesInsideTheSpawnZone() {
        let s = MatchState(mode: .ring, decade: .seventies, seed: 7)
        XCTAssertEqual(s.gameBodies.count, 6)
        for b in s.gameBodies { XCTAssertLessThanOrEqual(b.pos.length, Geometry.ringSpawnRadius + 0.001) }
        XCTAssertEqual(s.shooter?.pos, Geometry.risco)
    }

    func testRingRuleInvariantsOverManyShots() {
        var sawContinue = false, sawBurnt = false, sawMiss = false
        for flick in sweep() {
            var s = MatchState(mode: .ring, decade: .seventies, seed: 11)
            s.shoot(flick)
            guard let r = s.runShot() else { return XCTFail("Shot never stopped") }
            if r.handOver { continue }
            if r.burnt {
                sawBurnt = true
                XCTAssertTrue(r.turnEnds)
                XCTAssertEqual(s.current, .rival)
                XCTAssertEqual(s.shooter?.pos, Geometry.risco, "Burnt: the turn ends and the shooter goes back to the risco")
                XCTAssertEqual(s.handScore.me, r.scored, "What was knocked out still counts")
            } else if r.scored > 0 {
                sawContinue = true
                XCTAssertTrue(r.continues)
                XCTAssertEqual(s.current, .me)
                XCTAssertFalse(s.fromRisco, "Shoot again from where the shooter stopped")
                XCTAssertGreaterThan(s.shooter!.pos.length, Geometry.ringRadius)
            } else {
                sawMiss = true
                XCTAssertTrue(r.turnEnds)
                XCTAssertEqual(s.current, .rival)
            }
        }
        XCTAssertTrue(sawBurnt)
        XCTAssertTrue(sawMiss || sawContinue)
    }

    func testRingContinuationExists() {
        // Search the ring layouts for a shot that knocks one out and stays outside.
        for seed in UInt32(1)...UInt32(40) {
            for flick in sweep() {
                var s = MatchState(mode: .ring, decade: .nineties, seed: seed)
                s.shoot(flick)
                if let r = s.runShot(), r.continues {
                    XCTAssertGreaterThan(r.scored, 0)
                    XCTAssertEqual(s.current, .me)
                    return
                }
            }
        }
        XCTFail("No continuation found")
    }

    func testEmptyCircleGivesHandToWhoKnockedMore() {
        var s = MatchState(mode: .ring, decade: .seventies, seed: 3)
        s.debugSetGameBodies([Vec2(0, -90)])
        s.debugSetHandScore(Tally(me: 2, rival: 1))
        s.shoot(shot(0, 1080))
        let r = s.runShot()!
        XCTAssertTrue(r.handOver)
        XCTAssertEqual(r.handWinner, .me)
        XCTAssertEqual(s.hands.me, 1)
        XCTAssertEqual(s.phase, .handOver)
    }

    func testEqualCountIsADrawAndTwoDrawsArmSuddenHand() {
        var s = MatchState(mode: .ring, decade: .seventies, seed: 3)
        s.debugSetGameBodies([Vec2(0, -90)])
        s.debugSetHandScore(Tally(me: 2, rival: 3))
        s.shoot(shot(0, 1080))
        let r = s.runShot()!
        XCTAssertTrue(r.handOver)
        XCTAssertNil(r.handWinner)
        XCTAssertEqual(s.hands, Tally())
        XCTAssertFalse(s.sudden)

        s.nextHand()
        XCTAssertEqual(s.current, .rival, "Starters alternate")
        s.debugSetGameBodies([Vec2(0, -90)])
        s.debugSetHandScore(Tally(me: 1, rival: 0))
        s.shoot(shot(0, 1080))
        let second = s.runShot()!
        XCTAssertNil(second.handWinner)
        XCTAssertTrue(s.sudden, "Two drawn hands in a row: the next is sudden")

        s.nextHand()
        s.shoot(shot(0, 1080))
        // In a sudden hand, the first marble out wins it.
        var guardCount = 0
        var report = s.runShot()!
        while !report.handOver && guardCount < 30 {
            let next = Rival.plan(state: s, level: .champion, seed: UInt32(guardCount))
            s.shoot(next)
            report = s.runShot()!
            guardCount += 1
        }
        XCTAssertTrue(report.handOver)
        XCTAssertNotNil(report.handWinner)
        XCTAssertGreaterThanOrEqual(s.lastHandScore[report.handWinner!], 1)
        XCTAssertEqual(s.lastHandScore[report.handWinner!.other], 0, "The first shot that scores ends the sudden hand")
        XCTAssertFalse(s.sudden)
    }

    func testTwoHandsWinTheMatch() {
        var s = MatchState(mode: .ring, decade: .seventies, seed: 3)
        for hand in 0..<2 {
            if s.current != .me {
                // Let the rival miss on purpose so the player gets a turn.
                s.shoot(Rival.fallback(for: s))
                s.runShot()
            }
            s.debugSetGameBodies([Vec2(0, -90)])
            s.shoot(shot(0, 1080))
            let r = s.runShot()!
            XCTAssertEqual(r.handWinner, .me, "hand \(hand)")
            if hand == 0 { s.nextHand() } else {
                XCTAssertTrue(r.matchOver)
                XCTAssertEqual(r.matchWinner, .me)
                XCTAssertEqual(s.phase, .matchOver)
            }
        }
    }
}

final class HoleTests: XCTestCase {
    private func cleanHole() -> MatchState {
        var s = MatchState(mode: .hole, decade: .seventies, seed: 5)
        s.debugSetGameBodies([Vec2(-150, 220), Vec2(150, 220)])
        return s
    }

    func testFourNeutralsOutsideCapture() {
        for seed in UInt32(1)...UInt32(30) {
            let s = MatchState(mode: .hole, decade: .seventies, seed: seed)
            XCTAssertEqual(s.gameBodies.count, 4)
            for b in s.gameBodies {
                XCTAssertGreaterThan(b.pos.distance(to: Geometry.holeCenter), 16 + Geometry.gameRadius)
            }
        }
    }

    func testShooterInTheHoleIsTwoAndEndsTheTurn() {
        var s = cleanHole()
        let v0 = (150.0 * 150 + 2 * 420 * 240).squareRoot()
        s.shoot(shot(0, v0))
        let r = s.runShot()!
        XCTAssertTrue(r.shooterSunk)
        XCTAssertEqual(r.scored, 2)
        XCTAssertEqual(s.points.me, 2)
        XCTAssertTrue(r.turnEnds)
        XCTAssertEqual(s.current, .rival)
        XCTAssertEqual(s.shooter?.pos, Geometry.risco)
    }

    func testStoppingAgainstTheHoleEndsTheTurn() {
        var s = cleanHole()
        s.shoot(shot(0, (2 * 420 * 190.0).squareRoot()))
        let r = s.runShot()!
        XCTAssertFalse(r.shooterSunk)
        XCTAssertTrue(r.stuck)
        XCTAssertTrue(r.turnEnds)
        XCTAssertEqual(s.current, .rival)
    }

    func testNeutralIsOnePointAndContinues() {
        var found = false
        for seed in UInt32(1)...UInt32(20) where !found {
            var base = MatchState(mode: .hole, decade: .seventies, seed: seed)
            base.debugSetGameBodies([Vec2(0, -60), Vec2(-150, 220), Vec2(150, 220)])
            for flick in sweep() + stride(from: 440.0, through: 600.0, by: 8).map({ shot(0, $0) }) {
                var s = base
                s.shoot(flick)
                let r = s.runShot()!
                if r.scored == 1 && !r.shooterSunk {
                    XCTAssertEqual(s.points.me, 1)
                    if r.stuck {
                        XCTAssertTrue(r.turnEnds)
                    } else {
                        XCTAssertTrue(r.continues)
                        XCTAssertEqual(s.current, .me)
                        found = true
                        break
                    }
                }
            }
        }
        XCTAssertTrue(found)
    }

    func testFivePointsEndTheMatch() {
        var s = cleanHole()
        s.debugSetPoints(Tally(me: 3, rival: 1))
        let v0 = (150.0 * 150 + 2 * 420 * 240).squareRoot()
        s.shoot(shot(0, v0))
        let r = s.runShot()!
        XCTAssertTrue(r.matchOver)
        XCTAssertEqual(r.matchWinner, .me)
        XCTAssertEqual(s.phase, .matchOver)
    }

    func testNoNeutralsLeftAndTiedMeansNextHoleDecides() {
        var s = MatchState(mode: .hole, decade: .seventies, seed: 5)
        s.debugSetGameBodies([Vec2(0, 0)])
        s.debugSetPoints(Tally(me: 1, rival: 2))
        // Push the last neutral in softly, the shooter stays short of it.
        var resolved: ShotReport?
        for speed in stride(from: 420.0, through: 700.0, by: 10) {
            var t = s
            t.shoot(shot(0, speed))
            let r = t.runShot()!
            if r.scored == 1 && !r.shooterSunk {
                resolved = r
                XCTAssertTrue(t.sudden, "Tied with no neutrals left: next hole decides")
                XCTAssertFalse(r.matchOver)
                break
            }
        }
        XCTAssertNotNil(resolved)
    }
}

final class LineTests: XCTestCase {
    func testCrossingTheGoalScoresAndShortShooterContinues() {
        var s = MatchState(mode: .line, decade: .seventies, seed: 1)
        XCTAssertEqual(s.gameBodies.count, 7)
        s.shoot(shot(0, 1080))
        let r = s.runShot()!
        XCTAssertEqual(r.scored, 1)
        XCTAssertFalse(r.burnt)
        XCTAssertTrue(r.continues)
        XCTAssertEqual(s.handScore.me, 1)
        XCTAssertLessThan(s.shooter!.pos.y, Geometry.goalY)
    }

    func testShooterCrossingTheGoalIsBurnt() {
        var s = MatchState(mode: .line, decade: .seventies, seed: 1)
        s.debugSetGameBodies([Vec2(160, 40), Vec2(-160, 40)])
        s.shoot(shot(0, 1080))
        let r = s.runShot()!
        XCTAssertTrue(r.burnt)
        XCTAssertEqual(r.outcome, .burnt)
        XCTAssertTrue(r.turnEnds)
        XCTAssertEqual(s.current, .rival)
    }

    func testEmptyLineDecidesTheHand() {
        var s = MatchState(mode: .line, decade: .seventies, seed: 1)
        s.debugSetGameBodies([Vec2(0, 40)])
        s.shoot(shot(0, 1080))
        let r = s.runShot()!
        XCTAssertTrue(r.handOver)
        XCTAssertEqual(r.handWinner, .me)
    }
}

final class TriangleTests: XCTestCase {
    func testTenStartInsideTheRingWithoutOverlap() {
        for seed in UInt32(1)...UInt32(20) {
            let s = MatchState(mode: .triangle, decade: .sixties, seed: seed)
            let bodies = s.gameBodies
            XCTAssertEqual(bodies.count, 10)
            for b in bodies { XCTAssertLessThan(b.pos.length, Geometry.triangleRadius) }
            for i in 0..<bodies.count {
                for j in (i + 1)..<bodies.count {
                    XCTAssertGreaterThanOrEqual(bodies[i].pos.distance(to: bodies[j].pos), 28 - 0.001)
                }
            }
        }
    }

    func testTriangleFollowsRingRule() {
        var sawBurnt = false
        for flick in sweep() {
            var s = MatchState(mode: .triangle, decade: .seventies, seed: 2)
            s.shoot(flick)
            let r = s.runShot()!
            if r.handOver { continue }
            let inside = r.burnt
            if inside {
                sawBurnt = true
                XCTAssertEqual(s.current, .rival)
            } else if r.scored > 0 {
                XCTAssertTrue(r.continues)
            } else {
                XCTAssertTrue(r.turnEnds)
            }
        }
        XCTAssertTrue(sawBurnt)
    }
}

final class RivalTests: XCTestCase {
    func testEveryLevelProducesAFlickInEveryMode() {
        for mode in Mode.allCases {
            for level in Level.allCases {
                var s = MatchState(mode: mode, decade: .eighties, seed: 9)
                s.shoot(shot(400, 40)) // a player miss, to hand over the turn
                s.runShot()
                if s.current == .me { continue }
                let flick = Rival.plan(state: s, level: level, seed: Rival.seed(hand: 0, turn: 1, index: 0))
                XCTAssertGreaterThan(flick.velocity.length, 0, "\(mode) \(level)")
                s.shoot(flick)
                XCTAssertNotNil(s.runShot(), "\(mode) \(level)")
            }
        }
    }

    func testRivalIsDeterministicForASeed() {
        let s = MatchState(mode: .ring, decade: .seventies, seed: 4, starter: .rival)
        let a = Rival.plan(state: s, level: .rival, seed: 77)
        let b = Rival.plan(state: s, level: .rival, seed: 77)
        XCTAssertEqual(a, b)
    }

    func testNoLegalTargetStillEndsTheTurn() {
        var rng = SeededRandom(seed: 1)
        XCTAssertNil(Rival.choose([], level: .champion, rng: &rng))
        for mode in Mode.allCases {
            var s = MatchState(mode: mode, decade: .seventies, seed: 3, starter: .rival)
            s.shoot(Rival.fallback(for: s))
            let r = s.runShot()!
            XCTAssertTrue(r.turnEnds, "\(mode)")
            XCTAssertFalse(r.burnt, "\(mode)")
            XCTAssertEqual(s.current, .me)
        }
    }

    func testChampionAvoidsTheBurntCandidate() {
        let burnt = RivalCandidate(shot: shot(0, 900),
                                   report: ShotReport(shooter: .rival, outcome: .burnt, scored: 2, burnt: true),
                                   value: 20)
        let safe = RivalCandidate(shot: shot(100, 600),
                                  report: ShotReport(shooter: .rival, outcome: .out, scored: 1, continues: true),
                                  value: 14)
        var rng = SeededRandom(seed: 1)
        XCTAssertEqual(Rival.choose([burnt, safe], level: .champion, rng: &rng), safe)
        XCTAssertEqual(Rival.choose([burnt], level: .champion, rng: &rng), burnt, "Only a burnt one left: take it")
    }

    func testLevelsHaveTheSpecifiedErrors() {
        XCTAssertEqual(Level.kid.rivalProfile, RivalProfile(directionError: 0.22, forceError: 0.18, wait: 0.70))
        XCTAssertEqual(Level.rival.rivalProfile, RivalProfile(directionError: 0.10, forceError: 0.08, wait: 0.50))
        XCTAssertEqual(Level.champion.rivalProfile, RivalProfile(directionError: 0.045, forceError: 0.04, wait: 0.35))
    }
}
