import XCTest
#if SWIFT_PACKAGE
@testable import MarbleCore
#else
@testable import iMarble
#endif

final class FlickTests: XCTestCase {
    func testPullBelowThresholdDoesNotFire() {
        XCTAssertNil(Flick.shot(pull: Vec2(0, -11.9)))
        XCTAssertNil(Flick.speed(forPull: 0))
    }

    func testFullPullReachesTopSpeed() {
        let shot = Flick.shot(pull: Vec2(0, -160))
        XCTAssertEqual(shot?.velocity.length ?? 0, 1080, accuracy: 0.001)
        XCTAssertEqual(shot?.velocity.y ?? 0, 1080, accuracy: 0.001, "Pulling down shoots up")
        let beyond = Flick.shot(pull: Vec2(0, -400))
        XCTAssertEqual(beyond?.velocity.length ?? 0, 1080, accuracy: 0.001, "The pull is capped at 160")
    }

    func testThresholdGivesMinimumSpeed() {
        XCTAssertEqual(Flick.speed(forPull: 12) ?? 0, 220, accuracy: 0.001)
    }

    func testSensitivityMultiplies() {
        let base = Flick.speed(forPull: 100)!
        XCTAssertEqual(Flick.speed(forPull: 100, sensitivity: 1.25)!, base * 1.25, accuracy: 0.001)
        XCTAssertEqual(Flick.speed(forPull: 100, sensitivity: 0.75)!, base * 0.75, accuracy: 0.001)
    }

    func testOffCentreGrabAddsLimitedSideVelocity() {
        let centred = Flick.shot(pull: Vec2(0, -100), grab: Vec2(0, 3))!
        XCTAssertEqual(centred.side, .zero)
        let offCentre = Flick.shot(pull: Vec2(0, -100), grab: Vec2(80, 0))!
        XCTAssertEqual(offCentre.side.length, 180, accuracy: 0.001, "Side speed caps at 180")
        XCTAssertEqual(offCentre.side.dot(offCentre.velocity), 0, accuracy: 0.001)
    }

    func testRecoilIsCapped() {
        XCTAssertEqual(Flick.recoil(forPull: 500), 10, accuracy: 0.001)
    }
}

final class PhysicsTests: XCTestCase {
    func testCollidingMarblesNeverOverlap() {
        var w = World(deceleration: 420)
        w.bodies = [
            Body(id: 1, kind: .game(tint: 0), pos: Vec2(0, 0), radius: 14),
            Body(id: 2, kind: .shooter(.me), pos: Vec2(0, -120), radius: 16),
            Body(id: 3, kind: .game(tint: 1), pos: Vec2(10, 30), radius: 14),
        ]
        w.flick(id: 2, velocity: Vec2(0, 1000))
        var collided = false
        for _ in 0..<1200 {
            for e in w.step() { if case .collision = e { collided = true } }
            for i in 0..<w.bodies.count {
                for j in (i + 1)..<w.bodies.count {
                    let a = w.bodies[i], b = w.bodies[j]
                    XCTAssertGreaterThanOrEqual(a.pos.distance(to: b.pos), a.radius + b.radius - 0.05)
                }
            }
            if w.isSettled { break }
        }
        XCTAssertTrue(collided)
        XCTAssertTrue(w.isSettled)
    }

    func testHeadOnCollisionTransfersMostSpeed() {
        var w = World(deceleration: 0)
        w.bodies = [
            Body(id: 1, kind: .shooter(.me), pos: Vec2(0, 0), radius: 14),
            Body(id: 2, kind: .game(tint: 0), pos: Vec2(0, 40), radius: 14),
        ]
        w.flick(id: 1, velocity: Vec2(0, 600))
        for _ in 0..<20 { w.step() }
        let a = w.body(1)!.vel.y, b = w.body(2)!.vel.y
        XCTAssertEqual(a, 600 * (1 - 0.58) / 2, accuracy: 1)
        XCTAssertEqual(b, 600 * (1 + 0.58) / 2, accuracy: 1)
    }

    func testLipKeepsMarblesOnTheBoard() {
        var w = World(deceleration: 420)
        w.bodies = [Body(id: 1, kind: .game(tint: 0), pos: Vec2(150, 200), radius: 14)]
        w.flick(id: 1, velocity: Vec2(1000, 1000))
        var bounced = false
        for _ in 0..<1200 {
            for e in w.step() { if case .wall = e { bounced = true } }
            let b = w.bodies[0]
            XCTAssertLessThanOrEqual(abs(b.pos.x), World.halfWidth - b.radius + 0.001)
            XCTAssertLessThanOrEqual(abs(b.pos.y), World.halfHeight - b.radius + 0.001)
            if w.isSettled { break }
        }
        XCTAssertTrue(bounced)
    }

    func testMarblesStopBelowEightPointsPerSecond() {
        var w = World(deceleration: 420)
        w.bodies = [Body(id: 1, kind: .game(tint: 0), pos: .zero, radius: 14)]
        w.flick(id: 1, velocity: Vec2(7, 0))
        w.step()
        XCTAssertTrue(w.isSettled)
    }

    func testLongShotsAreDampedToAStop() {
        var w = World(deceleration: 320)
        w.bodies = [Body(id: 1, kind: .game(tint: 0), pos: .zero, radius: 14)]
        w.flick(id: 1, velocity: Vec2(1080, 300))
        var steps = 0
        while !w.isSettled && steps < 120 * 10 { w.step(); steps += 1 }
        XCTAssertTrue(w.isSettled)
        XCTAssertLessThan(Double(steps) * World.dt, 3.5)
    }

    func testHoleCapturesSlowMarbleOnly() {
        var slow = World(deceleration: 420, hole: Hole(center: Geometry.holeCenter))
        slow.bodies = [Body(id: 1, kind: .game(tint: 6), pos: Vec2(0, 0), radius: 14)]
        slow.flick(id: 1, velocity: Vec2(0, 200))
        var captured = false
        for _ in 0..<240 {
            for e in slow.step() { if case .captured = e { captured = true } }
        }
        XCTAssertTrue(captured)
        XCTAssertTrue(slow.bodies.isEmpty)

        var fast = World(deceleration: 420, hole: Hole(center: Geometry.holeCenter))
        fast.bodies = [Body(id: 1, kind: .game(tint: 6), pos: Vec2(0, -60), radius: 14)]
        fast.flick(id: 1, velocity: Vec2(0, 900))
        var fastCaptured = false
        for _ in 0..<30 {
            for e in fast.step() { if case .captured = e { fastCaptured = true } }
        }
        XCTAssertFalse(fastCaptured, "Above 280 the marble kisses the lip and rolls on")
        XCTAssertEqual(fast.bodies.count, 1)
    }

    func testPhysicsIsDeterministic() {
        func run() -> [Vec2] {
            var s = MatchState(mode: .triangle, decade: .eighties, seed: 42)
            s.shoot(Flick.Shot(velocity: Vec2(30, 900), side: Vec2(60, 0)))
            s.runShot()
            return s.world.bodies.map(\.pos)
        }
        XCTAssertEqual(run(), run())
    }
}
