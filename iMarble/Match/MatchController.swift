import SwiftUI
import Observation
import QuartzCore

private final class DisplayLinkProxy: NSObject {
    var onTick: ((CADisplayLink) -> Void)?
    @objc func tick(_ link: CADisplayLink) { onTick?(link) }
}

/// Drives one match: the fixed-step clock, the rival, the effects, sound and haptics.
@MainActor
@Observable
final class MatchController {
    enum Stage: Equatable {
        case playerAim, rivalThinking, rivalAiming, rolling, between, handBanner, finished
    }

    struct Drag: Equatable {
        var grab: Vec2
        var current: Vec2
    }

    struct Banner: Equatable {
        var key: L10n.Key
        var id: Int
    }

    struct HandBanner: Equatable {
        var winner: Player?
        var matchOver: Bool
        var nextSudden: Bool
    }

    struct Scoreboard: Equatable {
        var hands = Tally()
        var points = Tally()
        var handScore = Tally()
        var covas = Tally()
        /// Three Holes: the next hole (1 to 3) for whoever is playing, nil for a matador.
        var nextCova: Int?
        var current: Player = .me
        var sudden = false
    }

    struct Result: Equatable {
        var winner: Player?
        var lastHand: Tally
        var scoreKey: L10n.Key
        var forKeeps: Bool
        var pouchChange: Int
        var newGlass: [MarbleDesign]
        var dailyDone: Bool
    }

    let config: MatchConfig

    @ObservationIgnored private(set) var state: MatchState
    @ObservationIgnored private(set) var effects = Effects()
    @ObservationIgnored private(set) var alpha = 1.0
    @ObservationIgnored private(set) var clock = 0.0
    @ObservationIgnored private(set) var rivalAim: Vec2?

    /// Changes every frame; the board canvas reads it to redraw.
    private(set) var frame = 0
    private(set) var stage: Stage = .playerAim
    private(set) var scoreboard = Scoreboard()
    private(set) var banner: Banner?
    private(set) var handBanner: HandBanner?
    private(set) var paused = false
    private(set) var showCoach: Bool
    private(set) var result: Result?
    var drag: Drag?
    @ObservationIgnored var reduceMotion = false

    @ObservationIgnored private let app: AppModel
    @ObservationIgnored private var link: CADisplayLink?
    @ObservationIgnored private let proxy = DisplayLinkProxy()
    @ObservationIgnored private var lastTime: CFTimeInterval = 0
    @ObservationIgnored private var accumulator = 0.0
    @ObservationIgnored private var stageTimer = 0.0
    @ObservationIgnored private var bannerTimer = 0.0
    @ObservationIgnored private var plannedShot: Flick.Shot?
    @ObservationIgnored private var planTask: Task<Void, Never>?
    @ObservationIgnored private var bannerCounter = 0
    @ObservationIgnored private(set) var staked = false
    #if DEBUG
    @ObservationIgnored private var debugShots = 0
    @ObservationIgnored private var debugFrozen = false
    #endif

    init(config: MatchConfig, app: AppModel) {
        self.config = config
        self.app = app
        var seed = config.daily == nil ? UInt32.random(in: 1...UInt32.max) : 1
        var coin = UInt32.random(in: 0...1)
        #if DEBUG
        if config.daily == nil, let fixed = app.debugSeed {
            seed = fixed
            coin = fixed
        }
        #endif
        // A single game (The Hole, Three Holes) has no second hand to even out who
        // starts, so that is a toss, as in the schoolyard. The daily one is fixed by the date.
        var starter = Player.me
        if config.mode.isSingleGame {
            let toss = config.daily.map { fnv1a32($0.date + ":starter") } ?? coin
            starter = toss % 2 == 0 ? .me : .rival
        }
        state = MatchState(mode: config.mode, decade: config.decade, seed: seed, dailyDate: config.daily?.date, starter: starter)
        showCoach = !app.progress.seenCoach.contains(config.mode.rawValue)
        updateScoreboard()
    }

    /// The stake is taken when the match really starts, never in init:
    /// SwiftUI may build a view (and this controller) more than once.
    @ObservationIgnored private var started = false

    var mode: Mode { config.mode }
    var decade: Decade { config.decade }

    // MARK: - Lifecycle

    func start() {
        guard link == nil else { return }
        if !started {
            started = true
            if config.forKeeps, app.progress.pouch.stake() {
                staked = true
                app.saveProgress()
            }
            // The toss of a single game is shown, so a rival's first flick is not a surprise.
            if mode.isSingleGame {
                let key: L10n.Key = state.current == .me ? .youStart : .rivalStarts
                bannerCounter += 1
                banner = Banner(key: key, id: bannerCounter)
                bannerTimer = 1.6
                AccessibilityNotification.Announcement(app.t(key)).post()
            }
        }
        proxy.onTick = { [weak self] link in
            MainActor.assumeIsolated { self?.tick(link) }
        }
        let l = CADisplayLink(target: proxy, selector: #selector(DisplayLinkProxy.tick(_:)))
        l.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        l.add(to: .main, forMode: .common)
        link = l
        lastTime = 0
        beginTurn()
    }

    func stop() {
        link?.invalidate()
        link = nil
        planTask?.cancel()
        SoundEngine.shared.setRoll(speed: 0)
    }

    func pause() {
        guard stage != .finished, !paused else { return }
        paused = true
        drag = nil
        SoundEngine.shared.setRoll(speed: 0)
    }

    func resume() {
        paused = false
        lastTime = 0
    }

    /// Leaving mid-match counts neither a win nor a loss, and gives the stake back.
    func leave() {
        if stage != .finished && staked {
            app.progress.pouch.settle(winner: nil, leftEarly: true)
            staked = false
            app.saveProgress()
        }
        stop()
    }

    // MARK: - Clock

    private func tick(_ link: CADisplayLink) {
        let now = link.timestamp
        var dt = lastTime == 0 ? 1.0 / 60 : now - lastTime
        lastTime = now
        dt = min(max(dt, 0), 1.0 / 20)
        guard !paused else { return }
        #if DEBUG
        if debugFrozen { return }
        #endif
        clock += dt
        effects.update(dt: dt)

        if bannerTimer > 0 {
            bannerTimer -= dt
            if bannerTimer <= 0 { banner = nil }
        }

        switch stage {
        case .rolling:
            accumulator += dt
            while accumulator >= World.dt && stage == .rolling {
                accumulator -= World.dt
                let result = state.step()
                handle(result.events)
                if let report = result.report { handle(report) }
            }
            alpha = stage == .rolling ? accumulator / World.dt : 1
            let fastest = state.world.bodies.map { $0.motion.length }.max() ?? 0
            SoundEngine.shared.setRoll(speed: stage == .rolling ? fastest : 0)
        case .between:
            stageTimer -= dt
            if stageTimer <= 0 { beginTurn() }
        case .rivalThinking:
            stageTimer -= dt
            if stageTimer <= 0, let shot = plannedShot {
                rivalAim = shot.velocity.normalized
                stage = .rivalAiming
                stageTimer = Rival.aimHold
            }
        case .rivalAiming:
            stageTimer -= dt
            if stageTimer <= 0, let shot = plannedShot {
                plannedShot = nil
                rivalAim = nil
                fire(shot)
            }
        case .handBanner:
            stageTimer -= dt
            if stageTimer <= 0 {
                handBanner = nil
                if state.phase == .matchOver {
                    finish()
                } else {
                    state.nextHand()
                    effects = Effects()
                    updateScoreboard()
                    beginTurn()
                }
            }
        case .playerAim, .finished:
            break
        }
        frame &+= 1
    }

    private func beginTurn() {
        guard state.phase == .aiming else { return }
        updateScoreboard()
        #if DEBUG
        if let n = app.debugFreezeAfter, debugShots >= n {
            debugFrozen = true
            markCoachSeen()
            stage = state.current == .me ? .playerAim : .rivalThinking
            frame &+= 1
            return
        }
        if state.current == .me && app.debugAutoplay {
            markCoachSeen()
            startRivalTurn()
            return
        }
        #endif
        if state.current == .me {
            stage = .playerAim
            Haptics.shared.prepare()
        } else {
            startRivalTurn()
        }
    }

    private func startRivalTurn() {
        stage = .rivalThinking
        stageTimer = config.level.rivalProfile.wait
        plannedShot = nil
        rivalAim = nil
        let snapshot = state
        let level = config.level
        let seed = Rival.seed(hand: state.handNumber, turn: state.shotCount, index: 0, counter: app.progress.rivalCounter)
        app.progress.rivalCounter &+= 1
        planTask?.cancel()
        planTask = Task { [weak self] in
            let shot = await Task.detached(priority: .userInitiated) {
                Rival.plan(state: snapshot, level: level, seed: seed)
            }.value
            guard !Task.isCancelled else { return }
            self?.plannedShot = shot
        }
    }

    private func fire(_ shot: Flick.Shot) {
        state.shoot(shot)
        stage = .rolling
        accumulator = 0
        SoundEngine.shared.play(.release(power: shot.power))
    }

    // MARK: - Player input (board units)

    var canAim: Bool { stage == .playerAim && !paused && state.current == .me }

    /// Starts a pull if the touch lands on the shooter.
    func beginDrag(at point: Vec2, touchRadius: Double) -> Bool {
        guard canAim, let s = state.shooter else { return false }
        guard point.distance(to: s.pos) <= max(touchRadius, s.radius + 6) else { return false }
        drag = Drag(grab: point - s.pos, current: point)
        return true
    }

    func updateDrag(to point: Vec2) {
        guard drag != nil else { return }
        drag?.current = point
    }

    func endDrag() {
        guard let d = drag, let s = state.shooter else { drag = nil; return }
        drag = nil
        guard canAim else { return }
        let pull = d.current - s.pos
        guard let shot = Flick.shot(pull: pull, grab: d.grab, sensitivity: app.settings.sensitivity) else { return }
        Haptics.shared.play(shot.power > 700 ? .medium : .light)
        markCoachSeen()
        fire(shot)
    }

    /// VoiceOver: a medium flick straight at the obvious target.
    func accessibleShot() {
        guard canAim, let s = state.shooter else { return }
        var target: Vec2
        switch mode {
        case .ring, .triangle:
            target = state.gameBodies.min { $0.pos.distance(to: s.pos) < $1.pos.distance(to: s.pos) }?.pos ?? .zero
        case .line: target = s.pos + Vec2(0, 100)
        case .hole: target = Geometry.holeCenter
        case .covas:
            target = state.nextCova(for: .me).map { Geometry.covas[$0] }
                ?? state.marble(of: .rival)?.pos ?? Geometry.covas[1]
        }
        let dir = (target - s.pos).normalized
        var pull = 90.0
        if mode == .covas {
            // A roll that reaches the target and drops in, not a knock-out flick.
            let reach = max(target.distance(to: s.pos) - 12, 0)
            let speed = (150 * 150 + 2 * decade.deceleration * reach).squareRoot() / app.settings.sensitivity
            let t = clamp((speed - Flick.minSpeed) / (Flick.maxSpeed - Flick.minSpeed), 0, 1)
            pull = Flick.minPull + t * (Flick.maxPull - Flick.minPull)
        }
        guard let shot = Flick.shot(pull: -dir * pull, sensitivity: app.settings.sensitivity) else { return }
        markCoachSeen()
        fire(shot)
    }

    private func markCoachSeen() {
        guard showCoach else { return }
        showCoach = false
        if !app.progress.seenCoach.contains(mode.rawValue) {
            app.progress.seenCoach.append(mode.rawValue)
            app.saveProgress()
        }
    }

    // MARK: - Events

    private func handle(_ events: [MatchEvent]) {
        for event in events {
            switch event {
            case let .physics(.collision(a, b, point, normal, strength)):
                guard strength > 25 else { continue }
                SoundEngine.shared.play(.click(strength: strength, clay: decade == .sixties))
                if strength > 90 { Haptics.shared.play(.light) }
                if !reduceMotion {
                    let amount = 0.06 * min(1, strength / 500)
                    effects.squash(a, angle: normal.angle, amount: amount)
                    effects.squash(b, angle: normal.angle, amount: amount)
                    effects.dust(at: point, count: 6 + Int(4 * min(1, strength / 600)), strength: strength)
                }
            case let .physics(.wall(_, point, strength)):
                SoundEngine.shared.play(.wall(strength: strength))
                if !reduceMotion && strength > 300 { effects.dust(at: point, count: 4, strength: strength * 0.5) }
            case let .physics(.captured(id, _, at, velocity)):
                SoundEngine.shared.play(.hole)
                Haptics.shared.play(.medium)
                // In Three Holes the marble stays in the hole: nothing leaves the ground.
                if mode == .hole, !reduceMotion, let kind = state.kinds[id] {
                    let radius = kind.isShooter ? Geometry.shooterRadius : Geometry.gameRadius
                    effects.ghosts.append(.init(kind: kind, pos: at, vel: velocity, rolled: 0, radius: radius,
                                                life: 0.38, sinkTarget: Geometry.holeCenter, start: at))
                }
            case .physics(.lipKiss):
                SoundEngine.shared.play(.click(strength: 200, clay: true))
            case let .knockedOut(body):
                if !reduceMotion {
                    effects.ghosts.append(.init(kind: body.kind, pos: body.pos, vel: body.motion, rolled: body.rolled,
                                                radius: body.radius, life: 0.5, sinkTarget: nil, start: body.pos))
                }
            }
        }
    }

    private func handle(_ report: ShotReport) {
        #if DEBUG
        debugShots += 1
        #endif
        bannerCounter += 1
        banner = Banner(key: report.outcome.titleKey, id: bannerCounter)
        bannerTimer = 1.1
        if report.burnt {
            SoundEngine.shared.play(.burnt)
            Haptics.shared.play(.rigid)
        }
        if report.becameMatador || report.killed {
            Haptics.shared.play(.rigid)
        }
        updateScoreboard()
        if report.matchOver || report.handOver {
            handBanner = mode.isSingleGame ? nil : HandBanner(winner: report.handWinner, matchOver: report.matchOver, nextSudden: state.sudden)
            stage = .handBanner
            stageTimer = report.matchOver ? (mode.isSingleGame ? 0.9 : 1.3) : 1.8
        } else {
            stage = .between
            stageTimer = 0.35
        }
    }

    private func updateScoreboard() {
        let s = Scoreboard(hands: state.hands, points: state.points, handScore: state.handScore,
                           covas: state.covas, nextCova: state.nextCova(for: state.current).map { $0 + 1 },
                           current: state.current, sudden: state.sudden)
        if s != scoreboard { scoreboard = s }
    }

    private func finish() {
        stage = .finished
        SoundEngine.shared.setRoll(speed: 0)
        let summary = MatchSummary(mode: mode, level: config.level, decade: decade, dailyDate: config.daily?.date,
                                   winner: state.matchWinner, forKeeps: staked, stats: state.stats)
        let outcome = app.progress.record(summary, today: app.today)
        app.saveProgress()
        let scoreKey: L10n.Key = mode == .hole ? .points : (mode == .covas ? .covasRun : .lastHand)
        result = Result(winner: state.matchWinner, lastHand: state.lastHandScore, scoreKey: scoreKey,
                        forKeeps: staked, pouchChange: outcome.pouchChange, newGlass: outcome.newlyUnlocked,
                        dailyDone: outcome.firstDailyWin)
        staked = false
        if state.matchWinner == .me {
            SoundEngine.shared.play(.win)
            if !reduceMotion { effects.glints(around: Vec2(0, 20), spread: 110, count: 18) }
        } else {
            SoundEngine.shared.play(.lose)
        }
        let key: L10n.Key = state.matchWinner == .me ? .resultWin : (state.matchWinner == .rival ? .resultLose : .resultDraw)
        AccessibilityNotification.Announcement(app.t(key)).post()
    }
}
