import XCTest
#if SWIFT_PACKAGE
@testable import MarbleCore
#else
@testable import iMarble
#endif

final class PouchTests: XCTestCase {
    private func summary(winner: Player?, keeps: Bool, mode: Mode = .ring) -> MatchSummary {
        var stats = MatchStats()
        stats.handsPlayed = 2
        if let winner { stats.handsWon[winner] = 2 }
        return MatchSummary(mode: mode, level: .rival, decade: .seventies, dailyDate: nil,
                            winner: winner, forKeeps: keeps, stats: stats)
    }

    func testFriendlyDoesNotTouchThePouch() {
        var p = PlayerProgress()
        _ = p.record(summary(winner: .me, keeps: false), today: "2026-12-10")
        XCTAssertEqual(p.pouch.milk, 8)
        _ = p.record(summary(winner: .rival, keeps: false), today: "2026-12-10")
        XCTAssertEqual(p.pouch.milk, 8)
    }

    func testForKeepsTakesOneAndTheWinnerTakesBoth() {
        var p = PlayerProgress()
        XCTAssertTrue(p.pouch.stake())
        XCTAssertEqual(p.pouch.milk, 7)
        let win = p.record(summary(winner: .me, keeps: true), today: "2026-12-10")
        XCTAssertEqual(p.pouch.milk, 9)
        XCTAssertEqual(win.pouchChange, 1)

        XCTAssertTrue(p.pouch.stake())
        let loss = p.record(summary(winner: .rival, keeps: true), today: "2026-12-10")
        XCTAssertEqual(p.pouch.milk, 8)
        XCTAssertEqual(loss.pouchChange, -1)
        XCTAssertTrue(p.isUnlocked(.amber))
    }

    func testLeavingGivesTheStakeBack() {
        var pouch = Pouch()
        XCTAssertTrue(pouch.stake())
        pouch.settle(winner: nil, leftEarly: true)
        XCTAssertEqual(pouch.milk, 8)
    }

    func testEmptyPouchRefusesForKeeps() {
        var pouch = Pouch(milk: 0)
        XCTAssertFalse(pouch.canStake)
        XCTAssertFalse(pouch.stake())
        XCTAssertEqual(pouch.milk, 0)
    }
}

final class ProgressTests: XCTestCase {
    func testWinsOpenGlass() {
        var p = PlayerProgress()
        var stats = MatchStats()
        stats.handsPlayed = 2
        stats.handsWon.me = 2
        let o = p.record(MatchSummary(mode: .ring, level: .champion, decade: .sixties, dailyDate: nil,
                                      winner: .me, forKeeps: false, stats: stats), today: "2026-12-10")
        XCTAssertTrue(o.newlyUnlocked.contains(.catsEye))
        XCTAssertTrue(o.newlyUnlocked.contains(.galaxy))
        XCTAssertTrue(o.newlyUnlocked.contains(.clay))
        XCTAssertEqual(p.records.wins, 1)
        XCTAssertEqual(p.records.hands, 2)
    }

    func testDailyWinMarksOncePerDayAndBuildsAStreak() {
        var p = PlayerProgress()
        var stats = MatchStats()
        stats.handsWon.me = 2
        func daily(_ date: String) -> PlayerProgress.Outcome {
            p.record(MatchSummary(mode: .line, level: .rival, decade: .eighties, dailyDate: date,
                                  winner: .me, forKeeps: false, stats: stats), today: date)
        }
        XCTAssertTrue(daily("2026-12-08").firstDailyWin)
        XCTAssertFalse(daily("2026-12-08").firstDailyWin, "Playing again the same day does not mark again")
        XCTAssertTrue(daily("2026-12-09").firstDailyWin)
        let third = daily("2026-12-10")
        XCTAssertEqual(p.records.dayStreak, 3)
        XCTAssertEqual(p.records.dailyWins, 3)
        XCTAssertTrue(third.newlyUnlocked.contains(.schoolyard))
        XCTAssertEqual(p.records.currentDayStreak(today: "2026-12-11"), 3)
        XCTAssertEqual(p.records.currentDayStreak(today: "2026-12-12"), 0, "A missed day resets the streak")
        _ = daily("2026-12-13")
        XCTAssertEqual(p.records.dayStreak, 1)
    }

    func testOldSaveWithoutNewFieldsOpensWithDefaults() throws {
        let old = #"{"records":{"wins":3},"decade":60}"#.data(using: .utf8)!
        let p = try JSONDecoder().decode(PlayerProgress.self, from: old)
        XCTAssertEqual(p.records.wins, 3)
        XCTAssertEqual(p.records.dayStreak, 0)
        XCTAssertEqual(p.pouch.milk, 8)
        XCTAssertEqual(p.decade, .sixties)
        XCTAssertEqual(p.shooterDesign, .amber)
        XCTAssertTrue(p.isUnlocked(.milk))
        XCTAssertTrue(p.isUnlocked(.amber))

        let settings = try JSONDecoder().decode(SettingsData.self, from: #"{"language":"pt"}"#.data(using: .utf8)!)
        XCTAssertEqual(settings.language, .pt)
        XCTAssertEqual(settings.appearance, .system)
        XCTAssertTrue(settings.sound)
        XCTAssertEqual(settings.sensitivity, 1)
        XCTAssertEqual(settings.aim, .short)
        XCTAssertEqual(settings.hand, .right)
    }

    func testStoreRoundTrip() {
        let suite = "iMarble.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = Store(defaults: defaults)
        var p = PlayerProgress()
        p.records.wins = 5
        p.decade = .nineties
        XCTAssertTrue(store.save(p))
        XCTAssertEqual(store.loadProgress(), p)
        var s = SettingsData(language: .en)
        s.appearance = .dark
        XCTAssertTrue(store.save(s))
        XCTAssertEqual(store.loadSettings(), s)
    }

    func testInitialLanguageFollowsTheDevice() {
        XCTAssertEqual(Language.initial(preferred: ["pt-PT"]), .pt)
        XCTAssertEqual(Language.initial(preferred: ["pt-BR", "en"]), .pt)
        XCTAssertEqual(Language.initial(preferred: ["en-GB"]), .en)
        XCTAssertEqual(Language.initial(preferred: ["fr-FR"]), .en)
    }
}

final class DailyTests: XCTestCase {
    func testSameDateSameLayout() {
        let a = Layouts.positions(for: .ring, seed: Layouts.daySeed(date: "2026-12-10", mode: .ring))
        let b = Layouts.positions(for: .ring, seed: Layouts.daySeed(date: "2026-12-10", mode: .ring))
        let c = Layouts.positions(for: .ring, seed: Layouts.daySeed(date: "2026-12-11", mode: .ring))
        XCTAssertEqual(a, b)
        XCTAssertNotEqual(a, c)
        let s1 = MatchState(mode: .ring, decade: .sixties, seed: 1, dailyDate: "2026-12-10")
        let s2 = MatchState(mode: .ring, decade: .sixties, seed: 999, dailyDate: "2026-12-10")
        XCTAssertEqual(s1.gameBodies.map(\.pos), s2.gameBodies.map(\.pos))
    }

    func testRingLayoutRespectsSeparation() {
        for day in 1...28 {
            let date = String(format: "2026-02-%02d", day)
            let pts = Layouts.positions(for: .ring, seed: Layouts.daySeed(date: date, mode: .ring))
            for i in 0..<pts.count {
                XCTAssertLessThanOrEqual(pts[i].length, Geometry.ringSpawnRadius + Geometry.minSeparation)
                for j in (i + 1)..<pts.count {
                    XCTAssertGreaterThanOrEqual(pts[i].distance(to: pts[j]), Geometry.minSeparation - 0.001)
                }
            }
        }
    }

    func testFnvMatchesReference() {
        XCTAssertEqual(fnv1a32(""), 2_166_136_261)
        XCTAssertEqual(fnv1a32("a"), 0xE40C_292C)
    }

    func testModeAndDecadeComeFromTheDayOfYear() {
        XCTAssertEqual(DailyChallenge(date: "x", dayOfYear: 5).mode, .ring)
        XCTAssertEqual(DailyChallenge(date: "x", dayOfYear: 6).mode, .hole)
        XCTAssertEqual(DailyChallenge(date: "x", dayOfYear: 6).decade, .eighties)
        XCTAssertEqual(DailyChallenge(date: "x", dayOfYear: 8).mode, .triangle)
        XCTAssertEqual(DailyChallenge(date: "x", dayOfYear: 9).mode, .covas, "Three Holes is in the daily rotation")
        XCTAssertEqual(DailyChallenge(date: "x", dayOfYear: 7).level, .rival)
    }

    func testDayKeyArithmetic() {
        XCTAssertEqual(DayKey.daysBetween("2026-12-31", "2027-01-01"), 1)
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Lisbon")!
        let date = cal.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 23))!
        XCTAssertEqual(DayKey.string(from: date, calendar: cal), "2026-12-10")
    }
}

final class LocalizationTests: XCTestCase {
    func testEveryKeyExistsInBothLanguages() {
        for key in L10n.Key.allCases {
            XCTAssertFalse((L10n.pt[key] ?? "").isEmpty, "pt-PT missing \(key)")
            XCTAssertFalse((L10n.en[key] ?? "").isEmpty, "en missing \(key)")
        }
    }

    func testAuthorshipLinesAreExact() {
        XCTAssertEqual(L10n.developedBy, "Developed by David Arsénio Martins")
        XCTAssertEqual(L10n.website, "https://ividi.dev/")
        XCTAssertEqual(L10n.github, "https://github.com/VidiPT89/")
    }

    func testRuleCardsHaveFourLines() {
        for mode in Mode.allCases {
            for lang in Language.allCases {
                XCTAssertEqual(L10n.text(mode.rulesKey, lang).split(separator: "\n").count, 4, "\(mode) \(lang)")
            }
        }
    }

    func testEveryDesignHasNameAndUnlockPhrase() {
        for d in MarbleDesign.allCases {
            for lang in Language.allCases {
                XCTAssertFalse(L10n.text(d.titleKey, lang).isEmpty)
                XCTAssertFalse(L10n.text(PlayerProgress.unlockCondition(d), lang).isEmpty)
            }
        }
    }
}
