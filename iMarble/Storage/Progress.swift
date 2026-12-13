import Foundation

/// The thirteen glass designs. All cosmetic: none changes the physics.
enum MarbleDesign: String, Codable, CaseIterable, Sendable {
    case milk, amber, catsEye, galaxy, clay, agate, onion, steel, matador, sun, schoolyard, night, clearGlass
}

/// What one finished match tells the records and the collection.
struct MatchSummary: Equatable, Sendable {
    var mode: Mode
    var level: Level
    var decade: Decade
    var dailyDate: String?
    var winner: Player?
    var forKeeps: Bool
    var stats: MatchStats
}

struct Records: Codable, Equatable, Sendable {
    var hands = 0
    var wins = 0
    var losses = 0
    var draws = 0
    var knockedOut = 0
    var holes = 0
    var burnt = 0
    var winStreak = 0
    var bestWinStreak = 0
    var dailyWins = 0
    var dayStreak = 0
    var lastDailyWin: String?
    var marblesWonForKeeps = 0
    var modesWon: [String] = []

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        hands = try c.decodeIfPresent(Int.self, forKey: .hands) ?? 0
        wins = try c.decodeIfPresent(Int.self, forKey: .wins) ?? 0
        losses = try c.decodeIfPresent(Int.self, forKey: .losses) ?? 0
        draws = try c.decodeIfPresent(Int.self, forKey: .draws) ?? 0
        knockedOut = try c.decodeIfPresent(Int.self, forKey: .knockedOut) ?? 0
        holes = try c.decodeIfPresent(Int.self, forKey: .holes) ?? 0
        burnt = try c.decodeIfPresent(Int.self, forKey: .burnt) ?? 0
        winStreak = try c.decodeIfPresent(Int.self, forKey: .winStreak) ?? 0
        bestWinStreak = try c.decodeIfPresent(Int.self, forKey: .bestWinStreak) ?? 0
        dailyWins = try c.decodeIfPresent(Int.self, forKey: .dailyWins) ?? 0
        dayStreak = try c.decodeIfPresent(Int.self, forKey: .dayStreak) ?? 0
        lastDailyWin = try c.decodeIfPresent(String.self, forKey: .lastDailyWin)
        marblesWonForKeeps = try c.decodeIfPresent(Int.self, forKey: .marblesWonForKeeps) ?? 0
        modesWon = try c.decodeIfPresent([String].self, forKey: .modesWon) ?? []
    }

    /// The day streak as it stands today: a missed day resets it.
    func currentDayStreak(today: String) -> Int {
        guard let last = lastDailyWin, let gap = DayKey.daysBetween(last, today) else { return 0 }
        return gap <= 1 ? dayStreak : 0
    }
}

/// The pouch. Plain "milk" marbles are the stake. The shooter is never staked.
struct Pouch: Codable, Equatable, Sendable {
    static let startingMilk = 8
    var milk = Pouch.startingMilk

    enum CodingKeys: String, CodingKey { case milk }

    init(milk: Int = Pouch.startingMilk) { self.milk = milk }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        milk = try c.decodeIfPresent(Int.self, forKey: .milk) ?? Pouch.startingMilk
    }

    var canStake: Bool { milk > 0 }

    /// Takes one milk marble for a match played for keeps.
    mutating func stake() -> Bool {
        guard milk > 0 else { return false }
        milk -= 1
        return true
    }

    /// The winner takes both stakes. A draw or leaving gives the stake back.
    mutating func settle(winner: Player?, leftEarly: Bool = false) {
        if leftEarly || winner == nil {
            milk += 1
        } else if winner == .me {
            milk += 2
        }
    }
}

struct PlayerProgress: Codable, Equatable, Sendable {
    var records = Records()
    var pouch = Pouch()
    var unlocked: [MarbleDesign] = [.milk, .amber]
    var shooterDesign: MarbleDesign = .amber
    var seenCoach: [String] = []
    var lastMode: Mode?
    var lastLevel: Level = .rival
    var decade: Decade = .seventies
    var rivalCounter = 0

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        records = try c.decodeIfPresent(Records.self, forKey: .records) ?? Records()
        pouch = try c.decodeIfPresent(Pouch.self, forKey: .pouch) ?? Pouch()
        let stored = (try? c.decodeIfPresent([String].self, forKey: .unlocked)) ?? nil
        var designs = (stored ?? []).compactMap(MarbleDesign.init(rawValue:))
        for base in [MarbleDesign.milk, .amber] where !designs.contains(base) { designs.append(base) }
        unlocked = designs
        let shooter = (try? c.decodeIfPresent(String.self, forKey: .shooterDesign)) ?? nil
        shooterDesign = shooter.flatMap(MarbleDesign.init(rawValue:)) ?? .amber
        seenCoach = try c.decodeIfPresent([String].self, forKey: .seenCoach) ?? []
        let mode = (try? c.decodeIfPresent(String.self, forKey: .lastMode)) ?? nil
        lastMode = mode.flatMap(Mode.init(rawValue:))
        let level = (try? c.decodeIfPresent(String.self, forKey: .lastLevel)) ?? nil
        lastLevel = level.flatMap(Level.init(rawValue:)) ?? .rival
        let decadeRaw = (try? c.decodeIfPresent(Int.self, forKey: .decade)) ?? nil
        decade = decadeRaw.flatMap(Decade.init(rawValue:)) ?? .seventies
        rivalCounter = try c.decodeIfPresent(Int.self, forKey: .rivalCounter) ?? 0
    }

    func isUnlocked(_ d: MarbleDesign) -> Bool { unlocked.contains(d) }

    struct Outcome: Equatable, Sendable {
        var newlyUnlocked: [MarbleDesign] = []
        var firstDailyWin = false
        var pouchChange = 0
    }

    /// Writes a finished match into the records and opens any glass it earned.
    mutating func record(_ m: MatchSummary, today: String) -> Outcome {
        var outcome = Outcome()
        let s = m.stats
        records.hands += s.handsPlayed
        records.draws += s.handDraws
        records.knockedOut += s.knockedOut.me
        records.holes += s.holes.me
        records.burnt += s.burnt.me

        switch m.winner {
        case .me:
            records.wins += 1
            records.winStreak += 1
            records.bestWinStreak = max(records.bestWinStreak, records.winStreak)
            if !records.modesWon.contains(m.mode.rawValue) { records.modesWon.append(m.mode.rawValue) }
        case .rival:
            records.losses += 1
            records.winStreak = 0
        case nil:
            break
        }

        if m.forKeeps {
            let before = pouch.milk
            pouch.settle(winner: m.winner)
            outcome.pouchChange = pouch.milk - before - 1
            if m.winner == .me { records.marblesWonForKeeps += 1 }
        }

        if let date = m.dailyDate, m.winner == .me, records.lastDailyWin != date {
            let previous = records.currentDayStreak(today: date)
            let gap = records.lastDailyWin.flatMap { DayKey.daysBetween($0, date) }
            records.dayStreak = (gap == 1) ? previous + 1 : 1
            records.lastDailyWin = date
            records.dailyWins += 1
            outcome.firstDailyWin = true
        }

        func open(_ d: MarbleDesign, when condition: Bool) {
            if condition && !unlocked.contains(d) {
                unlocked.append(d)
                outcome.newlyUnlocked.append(d)
            }
        }
        let won = m.winner == .me
        open(.catsEye, when: m.mode == .ring && s.handsWon.me > 0)
        open(.galaxy, when: m.mode == .ring && won && m.level == .champion && m.dailyDate == nil)
        open(.clay, when: m.decade == .sixties)
        open(.agate, when: m.mode == .hole && won)
        open(.onion, when: m.mode == .line && won)
        open(.steel, when: m.mode == .triangle && won)
        open(.matador, when: m.mode == .covas && won)
        open(.sun, when: m.dailyDate != nil && won)
        open(.schoolyard, when: records.currentDayStreak(today: today) >= 3 || records.dayStreak >= 3)
        open(.night, when: records.wins >= 10)
        open(.clearGlass, when: Set(records.modesWon).isSuperset(of: Mode.allCases.map(\.rawValue)))
        return outcome
    }

    static func unlockCondition(_ d: MarbleDesign) -> L10n.Key {
        switch d {
        case .milk: return .unlockMilk
        case .amber: return .unlockAmber
        case .catsEye: return .unlockCatsEye
        case .galaxy: return .unlockGalaxy
        case .clay: return .unlockClay
        case .agate: return .unlockAgate
        case .onion: return .unlockOnion
        case .steel: return .unlockSteel
        case .matador: return .unlockMatador
        case .sun: return .unlockSun
        case .schoolyard: return .unlockSchoolyard
        case .night: return .unlockNight
        case .clearGlass: return .unlockClearGlass
        }
    }
}

enum Language: String, Codable, CaseIterable, Sendable {
    case pt, en

    static func initial(preferred: [String] = Locale.preferredLanguages) -> Language {
        (preferred.first ?? "en").lowercased().hasPrefix("pt") ? .pt : .en
    }
}

enum Appearance: String, Codable, CaseIterable, Sendable {
    case dark, light, system
}

enum AimLength: String, Codable, CaseIterable, Sendable {
    case short, long

    var points: Double { self == .short ? 48 : 140 }
}

enum Handedness: String, Codable, CaseIterable, Sendable {
    case right, left
}

struct SettingsData: Codable, Equatable, Sendable {
    var language: Language
    var appearance: Appearance = .system
    var sound = true
    var haptics = true
    var sensitivity = 1.0
    var aim: AimLength = .short
    var hand: Handedness = .right

    init(language: Language = .initial()) {
        self.language = language
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let lang = (try? c.decodeIfPresent(String.self, forKey: .language)) ?? nil
        language = lang.flatMap(Language.init(rawValue:)) ?? .initial()
        let app = (try? c.decodeIfPresent(String.self, forKey: .appearance)) ?? nil
        appearance = app.flatMap(Appearance.init(rawValue:)) ?? .system
        sound = try c.decodeIfPresent(Bool.self, forKey: .sound) ?? true
        haptics = try c.decodeIfPresent(Bool.self, forKey: .haptics) ?? true
        sensitivity = clamp(try c.decodeIfPresent(Double.self, forKey: .sensitivity) ?? 1, 0.75, 1.25)
        let aimRaw = (try? c.decodeIfPresent(String.self, forKey: .aim)) ?? nil
        aim = aimRaw.flatMap(AimLength.init(rawValue:)) ?? .short
        let handRaw = (try? c.decodeIfPresent(String.self, forKey: .hand)) ?? nil
        hand = handRaw.flatMap(Handedness.init(rawValue:)) ?? .right
    }
}
