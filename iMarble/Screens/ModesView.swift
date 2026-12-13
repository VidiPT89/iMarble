import SwiftUI

struct ModesView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                ForEach(Mode.allCases, id: \.self) { mode in
                    card(choice: .mode(mode), title: app.t(mode.titleKey), tag: app.t(mode.tagKey)) {
                        ModeIcon(mode: mode, decade: app.progress.decade)
                    }
                    .accessibilityIdentifier("mode.\(mode.rawValue)")
                }
                card(choice: .daily, title: app.t(.daily), tag: app.t(.tagDaily)) {
                    DailyIcon(won: app.dailyWonToday)
                }
                .accessibilityIdentifier("mode.daily")
            }
            .padding(16)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .background(Palette.chrome.ignoresSafeArea())
        .navigationTitle(app.t(.modes))
        .navigationBarTitleDisplayMode(.large)
        .toolbarBackground(Palette.chrome, for: .navigationBar)
    }

    private func card<Icon: View>(choice: ModeChoice, title: String, tag: String, @ViewBuilder icon: () -> Icon) -> some View {
        Button {
            SoundEngine.shared.play(.tick)
            app.path.append(.setup(choice))
        } label: {
            HStack(spacing: 14) {
                icon().frame(width: 66, height: 66)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(Palette.text)
                    Text(tag)
                        .font(.subheadline)
                        .foregroundStyle(Palette.secondaryText)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(Palette.amber)
            }
            .card(padding: 14)
        }
        .buttonStyle(PressableCardStyle())
    }
}

struct PressableCardStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(!reduceMotion && configuration.isPressed ? 0.98 : 1)
            .opacity(reduceMotion && configuration.isPressed ? 0.8 : 1)
            .animation(Motion.button, value: configuration.isPressed)
    }
}

/// A small round patch of ground with the mode's chalk and marbles, drawn in Canvas.
struct ModeIcon: View {
    let mode: Mode
    let decade: Decade

    var body: some View {
        Canvas { ctx, size in
            let clip = Path(ellipseIn: CGRect(origin: .zero, size: size))
            var g = ctx
            g.clip(to: clip)
            GroundArt.drawGround(g, size: size, decade: decade == .nineties ? .eighties : decade)
            let focus: Vec2
            let span: Double
            switch mode {
            case .ring: focus = .zero; span = 240
            case .triangle: focus = .zero; span = 220
            case .hole: focus = Geometry.holeCenter; span = 180
            case .line: focus = Vec2(0, 90); span = 300
            case .covas: focus = Geometry.covas[1]; span = 290
            }
            let scale = size.width / CGFloat(span)
            let t = BoardTransform(scale: scale, origin: CGPoint(x: size.width / 2 + CGFloat(focus.x) * scale,
                                                                 y: size.height / 2 + CGFloat(focus.y) * scale))
            let chalkWidth = max(1.2, size.width / 45)
            switch mode {
            case .ring:
                GroundArt.chalkCircle(g, center: t.screen(.zero), radius: t.length(Geometry.ringRadius), width: chalkWidth, seed: 3)
            case .triangle:
                GroundArt.chalkCircle(g, center: t.screen(.zero), radius: t.length(Geometry.triangleRadius), width: chalkWidth, seed: 5)
            case .line:
                GroundArt.chalkLine(g, from: t.screen(Vec2(-140, Geometry.goalY)), to: t.screen(Vec2(140, Geometry.goalY)), width: chalkWidth, seed: 7)
            case .hole:
                let c = t.screen(Geometry.holeCenter)
                let r = t.length(22)
                g.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                       with: .radialGradient(Gradient(colors: [Color(hex: 0x0D0805), Color(hex: 0x3A2414)]), center: c, startRadius: 0, endRadius: r))
            case .covas:
                for p in Geometry.covas {
                    let c = t.screen(p)
                    let r = t.length(24)
                    g.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                           with: .radialGradient(Gradient(colors: [Color(hex: 0x0D0805), Color(hex: 0x3A2414)]), center: c, startRadius: 0, endRadius: r))
                }
                // One marble on its way from hole 1 to hole 2.
                MarbleArt.draw(g, look: .game(decade: decade, tint: 1), at: t.screen(Geometry.covas[0] + Vec2(16, 48)),
                               radius: t.length(Geometry.shooterRadius * 1.2), shadowLength: 0.8)
            }
            let positions = Layouts.positions(for: mode, seed: 21)
            for (i, p) in positions.enumerated() {
                let tint = mode == .hole ? 6 : i % 6
                MarbleArt.draw(g, look: .game(decade: decade, tint: tint), at: t.screen(p), radius: t.length(Geometry.gameRadius),
                               shadowLength: 0.8)
            }
            ctx.stroke(clip, with: .color(.black.opacity(0.25)), lineWidth: 1)
        }
        .accessibilityHidden(true)
    }
}

extension BoardTransform {
    init(scale: CGFloat, origin: CGPoint) {
        self.init(fitting: CGSize(width: 10, height: 10))
        self.scale = scale
        self.origin = origin
    }
}

struct DailyIcon: View {
    var won: Bool

    var body: some View {
        ZStack {
            Circle().fill(LinearGradient(colors: [Palette.amberLight, Palette.amberDeep], startPoint: .topLeading, endPoint: .bottomTrailing))
            MarbleView(look: .design(.sun), size: 52, shadow: false)
            if won {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Palette.ink, Palette.paper)
                    .offset(x: 22, y: 22)
            }
        }
        .accessibilityHidden(true)
    }
}

struct ModeSetupView: View {
    @Environment(AppModel.self) private var app
    let choice: ModeChoice
    @State private var level: Level = .rival
    @State private var forKeeps = false
    @State private var showRules = false

    private var daily: DailyChallenge? {
        if case .daily = choice { return app.daily }
        return nil
    }

    private var mode: Mode {
        switch choice {
        case let .mode(m): return m
        case .daily: return app.daily.mode
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                header
                if let daily {
                    dailyCard(daily)
                } else {
                    levelPicker
                }
                stakePicker
                rulesCard
                Button {
                    SoundEngine.shared.play(.tick)
                    app.start(MatchConfig(mode: mode, level: daily?.level ?? level, decade: daily?.decade ?? app.progress.decade,
                                          forKeeps: forKeeps, daily: daily))
                } label: {
                    Label(app.t(.play), systemImage: "play.fill")
                }
                .buttonStyle(PrimaryButtonStyle(tall: true))
                .accessibilityIdentifier("startMatch")
            }
            .padding(18)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .background(Palette.chrome.ignoresSafeArea())
        .navigationTitle(daily != nil ? app.t(.daily) : app.t(mode.titleKey))
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Palette.chrome, for: .navigationBar)
        .onAppear {
            level = app.progress.lastLevel
            if !app.progress.pouch.canStake { forKeeps = false }
        }
    }

    private var header: some View {
        VStack(spacing: 10) {
            Group {
                if daily != nil {
                    DailyIcon(won: app.dailyWonToday)
                } else {
                    ModeIcon(mode: mode, decade: app.progress.decade)
                }
            }
            .frame(width: 110, height: 110)
            .shadow(color: .black.opacity(0.2), radius: 10, y: 5)
            Text(daily != nil ? app.t(.tagDaily) : app.t(mode.tagKey))
                .font(.subheadline)
                .foregroundStyle(Palette.secondaryText)
                .multilineTextAlignment(.center)
            if daily == nil {
                Text(app.t(app.progress.decade.titleKey))
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Palette.accentText)
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(Capsule().strokeBorder(Palette.amber.opacity(0.7), lineWidth: 1))
            }
        }
    }

    private func dailyCard(_ d: DailyChallenge) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(app.t(.today).uppercased())
                .font(.caption.weight(.bold))
                .foregroundStyle(Palette.accentText)
            Text("\(app.t(d.mode.titleKey)) · \(app.t(d.decade.titleKey))")
                .font(.title3.weight(.bold))
                .foregroundStyle(Palette.text)
            Text(app.t(.dailyNote))
                .font(.subheadline)
                .foregroundStyle(Palette.secondaryText)
            if app.dailyWonToday {
                Label(app.t(.dailyWonToday), systemImage: "checkmark.seal.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.accentText)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private var levelPicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(app.t(.level).uppercased())
                .font(.caption.weight(.bold))
                .foregroundStyle(Palette.secondaryText)
            ForEach(Level.allCases, id: \.self) { l in
                Button {
                    SoundEngine.shared.play(.tick)
                    withAnimation(Motion.button) { level = l }
                } label: {
                    HStack(spacing: 12) {
                        HStack(spacing: 3) {
                            ForEach(0..<3) { i in
                                Circle()
                                    .fill(i <= Level.allCases.firstIndex(of: l)! ? Palette.amber : Palette.secondaryText.opacity(0.3))
                                    .frame(width: 8, height: 8)
                            }
                        }
                        Text(app.t(l.titleKey))
                            .font(.body.weight(.semibold))
                            .foregroundStyle(Palette.text)
                        Spacer()
                        Image(systemName: level == l ? "checkmark.circle.fill" : "circle")
                            .font(.title3)
                            .foregroundStyle(level == l ? Palette.amber : Palette.secondaryText.opacity(0.5))
                    }
                    .padding(.horizontal, 14)
                    .frame(minHeight: 50)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Palette.surface))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(level == l ? Palette.amber : Palette.surfaceStroke, lineWidth: level == l ? 1.5 : 1))
                }
                .buttonStyle(PressableCardStyle())
                .accessibilityAddTraits(level == l ? .isSelected : [])
            }
        }
    }

    private var stakePicker: some View {
        let canStake = app.progress.pouch.canStake
        return VStack(alignment: .leading, spacing: 10) {
            Text(app.t(.stake).uppercased())
                .font(.caption.weight(.bold))
                .foregroundStyle(Palette.secondaryText)
            AmberSegmented(options: [(false, app.t(.friendly)), (true, app.t(.keeps))], selection: $forKeeps)
                .disabled(!canStake)
                .opacity(canStake ? 1 : 0.6)
            Text(canStake ? (forKeeps ? app.t(.stakeKeeps) : app.t(.stakeFriendly)) : app.t(.emptyPouch))
                .font(.footnote)
                .foregroundStyle(Palette.secondaryText)
            HStack(spacing: 6) {
                MarbleView(look: .design(.milk), size: 20, shadow: false)
                Text("\(app.t(.pouch)): \(app.t(.pouchCount, app.progress.pouch.milk))")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Palette.text)
            }
        }
    }

    private var rulesCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                SoundEngine.shared.play(.tick)
                withAnimation(Motion.surface) { showRules.toggle() }
            } label: {
                HStack {
                    Label(app.t(.rules), systemImage: "book.closed.fill")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Palette.text)
                    Spacer()
                    Image(systemName: "chevron.down")
                        .rotationEffect(.degrees(showRules ? 180 : 0))
                        .foregroundStyle(Palette.amber)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if showRules {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(app.t(mode.rulesKey).split(separator: "\n").enumerated()), id: \.offset) { item in
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text("\(item.offset + 1)")
                                .font(.caption.weight(.heavy))
                                .foregroundStyle(Palette.ink)
                                .frame(width: 20, height: 20)
                                .background(Circle().fill(Palette.amber))
                            Text(String(item.element))
                                .font(.subheadline)
                                .foregroundStyle(Palette.text)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .card(padding: 14)
    }
}
