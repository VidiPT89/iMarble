import SwiftUI

struct MatchView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var controller: MatchController
    @State private var showPauseRules = false

    init(config: MatchConfig, app: AppModel) {
        _controller = State(initialValue: MatchController(config: config, app: app))
    }

    var body: some View {
        GeometryReader { geo in
            let landscape = geo.size.width > geo.size.height * 1.15
            ZStack {
                Palette.chrome.ignoresSafeArea()
                if landscape {
                    HStack(spacing: 0) {
                        sidePanel
                            .frame(width: min(300, geo.size.width * 0.3))
                        boardArea
                    }
                } else {
                    VStack(spacing: 0) {
                        topBar
                        boardArea
                        bottomBar
                    }
                }
                if controller.paused { pauseOverlay.transition(.opacity) }
                if let result = controller.result {
                    ResultView(result: result, config: controller.config,
                               onAgain: rematch, onHome: goHome)
                        .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
                }
            }
            .animation(reduceMotion ? nil : Motion.surface, value: controller.paused)
            .animation(reduceMotion ? .easeInOut(duration: 0.2) : Motion.surface, value: controller.result)
        }
        .onAppear {
            controller.reduceMotion = reduceMotion
            controller.start()
        }
        .onDisappear { controller.stop() }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { controller.pause() }
        }
        .onChange(of: reduceMotion) { _, value in controller.reduceMotion = value }
        .statusBarHidden(false)
    }

    // MARK: - Pieces

    private var boardArea: some View {
        ZStack(alignment: .top) {
            BoardView(controller: controller)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .padding(.horizontal, 6)
            if let banner = controller.banner {
                OutcomeBanner(text: app.t(banner.key), outcome: banner.key)
                    .id(banner.id)
                    .padding(.top, 14)
                    .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
                    .allowsHitTesting(false)
            }
            if let hb = controller.handBanner {
                HandBannerView(banner: hb, hands: controller.scoreboard.hands)
                    .frame(maxHeight: .infinity)
                    .transition(reduceMotion ? .opacity : .scale(scale: 0.92).combined(with: .opacity))
                    .allowsHitTesting(false)
            }
            if controller.showCoach && controller.canAim {
                GeometryReader { geo in
                    VStack {
                        Text(app.t(.coach))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Palette.paper)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 14).padding(.vertical, 9)
                            .background(Capsule().fill(Palette.ink.opacity(0.88)))
                            .padding(.top, geo.size.height * 0.1)
                        Spacer()
                    }
                    .frame(maxWidth: .infinity)
                }
                .allowsHitTesting(false)
                .transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : Motion.surface, value: controller.banner)
        .animation(reduceMotion ? nil : Motion.surface, value: controller.handBanner)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var pauseButton: some View {
        Button {
            SoundEngine.shared.play(.tick)
            controller.pause()
        } label: {
            Image(systemName: "pause.fill")
        }
        .buttonStyle(IconButtonStyle())
        .accessibilityLabel(app.t(.pause))
        .accessibilityIdentifier("pause")
    }

    private var title: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(controller.config.daily != nil ? app.t(.daily) : app.t(controller.mode.titleKey))
                .font(.headline.weight(.bold))
                .foregroundStyle(Palette.text)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(subtitle)
                .font(.caption.weight(.medium))
                .foregroundStyle(Palette.secondaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
    }

    private var subtitle: String {
        var parts = [app.t(controller.decade.titleKey), app.t(controller.config.level.titleKey)]
        if controller.config.daily != nil { parts.insert(app.t(controller.mode.titleKey), at: 0) }
        if controller.config.forKeeps { parts.append(app.t(.keeps)) }
        return parts.joined(separator: " · ")
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            if app.settings.hand == .left { pauseButton }
            title
            Spacer(minLength: 8)
            ScoreView(mode: controller.mode, scoreboard: controller.scoreboard, playerLook: MarbleLook.design(app.progress.shooterDesign))
            if app.settings.hand == .right { pauseButton }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    private var turnCaption: (String, String) {
        let sb = controller.scoreboard
        let who = sb.current == .me ? app.t(.yourTurn) : app.t(.rivalTurn)
        let caption: String
        switch controller.stage {
        case .playerAim where controller.mode == .covas:
            caption = sb.nextCova.map { app.t(.nextCova, $0) } ?? app.t(.hunt)
        case .playerAim: caption = app.t(.pull)
        case .rivalThinking where sb.current == .rival, .rivalAiming where sb.current == .rival:
            caption = app.t(.rivalAims)
        case .rivalThinking, .rivalAiming:
            // Only in the debug demo, where the rival plays your side too.
            caption = controller.mode == .covas ? (sb.nextCova.map { app.t(.nextCova, $0) } ?? app.t(.hunt)) : app.t(.pull)
        default: caption = " "
        }
        return (who, caption)
    }

    private var bottomBar: some View {
        let (who, caption) = turnCaption
        let sb = controller.scoreboard
        return HStack(spacing: 12) {
            MarbleView(look: sb.current == .me ? MarbleLook.design(app.progress.shooterDesign) : .rivalShooter,
                       size: 34, ring: sb.current == .me ? .shooter : .rival, shadow: false)
            VStack(alignment: .leading, spacing: 2) {
                Text(who)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Palette.text)
                Text(caption)
                    .font(.footnote)
                    .foregroundStyle(Palette.secondaryText)
                    .contentTransition(.opacity)
            }
            .accessibilityElement(children: .combine)
            Spacer()
            if sb.sudden {
                Text(controller.mode == .hole ? app.t(.suddenHole) : app.t(.sudden))
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Palette.ink)
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(Capsule().fill(Palette.amber))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: caption)
    }

    private var sidePanel: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                if app.settings.hand == .left { pauseButton }
                Spacer()
                if app.settings.hand == .right { pauseButton }
            }
            title
            ScoreView(mode: controller.mode, scoreboard: controller.scoreboard, playerLook: MarbleLook.design(app.progress.shooterDesign))
            Spacer()
            bottomBar.padding(.horizontal, -16)
        }
        .padding(18)
    }

    private var pauseOverlay: some View {
        ZStack {
            Color.black.opacity(0.45).ignoresSafeArea()
                .onTapGesture {}
            VStack(spacing: 14) {
                Text(app.t(.pause))
                    .font(.title2.weight(.bold))
                    .foregroundStyle(Palette.text)
                Button(app.t(.resume)) {
                    SoundEngine.shared.play(.tick)
                    showPauseRules = false
                    controller.resume()
                }
                .buttonStyle(PrimaryButtonStyle())
                Button(app.t(.leave)) {
                    SoundEngine.shared.play(.tick)
                    controller.leave()
                    app.goHome()
                }
                .buttonStyle(SecondaryButtonStyle())
                Button {
                    SoundEngine.shared.play(.tick)
                    withAnimation(reduceMotion ? nil : Motion.surface) { showPauseRules.toggle() }
                } label: {
                    Label(app.t(.rules), systemImage: showPauseRules ? "chevron.up" : "book.closed.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Palette.accentText)
                        .frame(minHeight: 44)
                }
                .buttonStyle(.plain)
                if showPauseRules {
                    Text(app.t(controller.mode.rulesKey))
                        .font(.footnote)
                        .foregroundStyle(Palette.text)
                        .multilineTextAlignment(.leading)
                        .lineSpacing(3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .transition(.opacity)
                }
            }
            .frame(maxWidth: 320)
            .card(padding: 22)
            .padding(30)
        }
    }

    // MARK: - Actions

    private func rematch() {
        controller.stop()
        var config = controller.config
        if config.forKeeps && !app.progress.pouch.canStake { config.forKeeps = false }
        let next = MatchController(config: MatchConfig(mode: config.mode, level: config.level, decade: config.decade,
                                                       forKeeps: config.forKeeps, daily: config.daily), app: app)
        next.reduceMotion = reduceMotion
        controller = next
        next.start()
    }

    private func goHome() {
        controller.stop()
        app.goHome()
    }
}

// MARK: - Score

struct ScoreView: View {
    @Environment(AppModel.self) private var app
    let mode: Mode
    let scoreboard: MatchController.Scoreboard
    let playerLook: MarbleLook

    var body: some View {
        let isHole = mode == .hole
        let isCovas = mode == .covas
        let mine = isHole ? scoreboard.points.me : (isCovas ? scoreboard.covas.me : scoreboard.hands.me)
        let theirs = isHole ? scoreboard.points.rival : (isCovas ? scoreboard.covas.rival : scoreboard.hands.rival)
        let unit = isHole ? app.t(.points) : (isCovas ? "\(app.t(.covasRun)) / \(Geometry.covasRoute.count)" : app.t(.hands))
        HStack(spacing: 10) {
            side(look: playerLook, ring: .shooter, value: mine, extra: isHole || isCovas ? nil : scoreboard.handScore.me,
                 route: isCovas, active: scoreboard.current == .me)
            Text(":")
                .font(.title3.weight(.heavy))
                .foregroundStyle(Palette.secondaryText)
            side(look: .rivalShooter, ring: .rival, value: theirs, extra: isHole || isCovas ? nil : scoreboard.handScore.rival,
                 route: isCovas, active: scoreboard.current == .rival)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        // The score keeps its size; a long mode title shrinks or truncates instead.
        .fixedSize()
        .background(Capsule().fill(Palette.surface))
        .overlay(Capsule().strokeBorder(Palette.surfaceStroke, lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(app.t(.you)) \(mine), \(app.t(.rival)) \(theirs), \(unit)")
    }

    private func side(look: MarbleLook, ring: MarbleRing, value: Int, extra: Int?, route: Bool = false, active: Bool) -> some View {
        let matador = route && value >= Geometry.covasRoute.count
        return HStack(spacing: 6) {
            MarbleView(look: look, size: 22, ring: ring, shadow: false)
                .opacity(active ? 1 : 0.55)
            VStack(spacing: 0) {
                if matador {
                    // The run is done: a matador.
                    Image(systemName: "scope")
                        .font(.title3.weight(.heavy))
                        .foregroundStyle(Palette.amber)
                } else {
                    Text("\(value)")
                        .font(.title3.weight(.heavy))
                        .monospacedDigit()
                        .foregroundStyle(Palette.text)
                        .contentTransition(.numericText())
                }
                if route {
                    // One dot per hole of the run, 1 2 3 2 1.
                    HStack(spacing: 2) {
                        ForEach(0..<Geometry.covasRoute.count, id: \.self) { i in
                            Circle()
                                .fill(i < value ? Palette.amber : Palette.secondaryText.opacity(0.3))
                                .frame(width: 4, height: 4)
                        }
                    }
                    .frame(height: 4)
                } else if let extra {
                    HStack(spacing: 2) {
                        ForEach(0..<min(extra, 10), id: \.self) { _ in
                            Circle().fill(Palette.amber).frame(width: 4, height: 4)
                        }
                    }
                    .frame(height: 4)
                }
            }
        }
        .animation(.snappy, value: value)
    }
}

private struct OutcomeBanner: View {
    let text: String
    let outcome: L10n.Key

    var body: some View {
        let color: Color = {
            switch outcome {
            case .out, .sunk, .cova, .matador, .killed: return Palette.amber
            case .burnt, .wrongCova: return Color(hex: 0xE5484D)
            default: return Palette.paper
            }
        }()
        Text(text)
            .font(.headline.weight(.heavy))
            .foregroundStyle(Palette.ink)
            .padding(.horizontal, 18).padding(.vertical, 8)
            .background(Capsule().fill(color))
            .shadow(color: .black.opacity(0.25), radius: 8, y: 4)
            .accessibilityAddTraits(.updatesFrequently)
    }
}

private struct HandBannerView: View {
    @Environment(AppModel.self) private var app
    let banner: MatchController.HandBanner
    let hands: Tally

    var body: some View {
        VStack(spacing: 6) {
            Text(title)
                .font(.title2.weight(.heavy))
                .foregroundStyle(Palette.text)
            Text("\(app.t(.you)) \(hands.me) : \(hands.rival) \(app.t(.rival))")
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(Palette.secondaryText)
            if banner.nextSudden && !banner.matchOver {
                Text(app.t(.sudden))
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Palette.ink)
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(Capsule().fill(Palette.amber))
                    .padding(.top, 4)
            }
        }
        .padding(.horizontal, 26)
        .padding(.vertical, 18)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Palette.chrome.opacity(0.95)))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Palette.amber.opacity(0.6), lineWidth: 1.5))
        .shadow(color: .black.opacity(0.3), radius: 18, y: 8)
    }

    private var title: String {
        switch banner.winner {
        case .me: return app.t(.handYours)
        case .rival: return app.t(.handRival)
        case nil: return app.t(.handDraw)
        }
    }
}
