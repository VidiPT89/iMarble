import SwiftUI

/// The schoolyard seen from above. The whole board is always in view: no camera, no zoom.
struct BoardView: View {
    let controller: MatchController
    @Environment(AppModel.self) private var app
    @State private var rejected = false

    var body: some View {
        GeometryReader { geo in
            let t = BoardTransform(fitting: geo.size)
            ZStack {
                GroundLayer(decade: controller.decade, mode: controller.mode, boardSize: geo.size)
                    .equatable()
                BoardCanvas(controller: controller, transform: t,
                            playerLook: MarbleLook.design(app.progress.shooterDesign),
                            aimLength: app.settings.aim.points)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .local)
                    .onChanged { value in
                        if controller.drag == nil {
                            guard !rejected else { return }
                            let ok = controller.beginDrag(at: t.board(value.startLocation),
                                                          touchRadius: Double(30 / t.scale))
                            if !ok { rejected = true; return }
                        }
                        controller.updateDrag(to: t.board(value.location))
                    }
                    .onEnded { _ in
                        rejected = false
                        controller.endDrag()
                    }
            )
            // The board is drawn, not made of views: nothing in it for VoiceOver.
            .accessibilityHidden(true)
            .overlay(alignment: .topLeading) { shooterAccessibility(t) }
        }
    }

    /// An invisible button over the shooter, for VoiceOver, only while you can aim. Touches
    /// go to the drag gesture underneath. Placed with padding (real layout, unlike an offset
    /// or .position) so its frame is the shooter's and not the whole board's.
    @ViewBuilder
    private func shooterAccessibility(_ t: BoardTransform) -> some View {
        if controller.canAim, let s = controller.state.shooter {
            let p = t.screen(s.pos)
            Button { controller.accessibleShot() } label: {
                Color.clear.frame(width: 48, height: 48)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(app.t(.yourShooter))
            .accessibilityHint(app.t(.shootHint))
            .allowsHitTesting(false)
            .padding(.leading, max(0, p.x - 24))
            .padding(.top, max(0, p.y - 24))
        }
    }
}

private struct BoardCanvas: View {
    let controller: MatchController
    let transform: BoardTransform
    let playerLook: MarbleLook
    let aimLength: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let frame = controller.frame
        Canvas { ctx, _ in
            _ = frame
            draw(ctx)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func look(for kind: BodyKind) -> (MarbleLook, MarbleRing) {
        switch kind {
        case .shooter(.me): return (playerLook, .shooter)
        case .shooter(.rival): return (MarbleLook.rivalShooter, .rival)
        case let .game(tint): return (MarbleLook.game(decade: controller.decade, tint: tint), .none)
        }
    }

    /// Three Holes: the next hole of the player on turn, or for a matador the rival's marble.
    private func covasGoal(_ state: MatchState) -> (pos: Vec2, radius: Double)? {
        if let next = state.nextCova(for: state.current) {
            return (Geometry.covas[next], 30)
        }
        return state.marble(of: state.current.other).map { ($0.pos, Geometry.shooterRadius + 9) }
    }

    private func draw(_ ctx: GraphicsContext) {
        let t = transform
        let state = controller.state
        let effects = controller.effects
        let style = GroundArt.style(controller.decade)
        let alpha = controller.alpha

        // Dust under the marbles.
        for p in effects.particles where !p.glint {
            let k = 1 - p.age / p.life
            let c = t.screen(p.pos)
            let s = CGFloat(p.size) * t.scale * 1.2
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - s, y: c.y - s, width: s * 2, height: s * 2)),
                     with: .color(style.light.lighter(0.1).color(0.55 * k)))
        }

        // Marbles leaving the ground.
        for g in effects.ghosts {
            let (lk, ring) = look(for: g.kind)
            let p = min(g.age / g.life, 1)
            let c = t.screen(g.pos)
            if g.sinkTarget != nil {
                MarbleArt.draw(ctx, look: lk, at: c, radius: t.length(g.radius), roll: reduceMotion ? 0 : g.rolled / g.radius,
                               shadowLength: style.shadowLength * (1 - p), ring: ring,
                               scale: CGFloat(max(0.05, 1 - p * 0.85)), opacity: 1 - p * 0.6, tilt: CGFloat(p * 3))
            } else {
                MarbleArt.draw(ctx, look: lk, at: c, radius: t.length(g.radius), roll: reduceMotion ? 0 : g.rolled / g.radius,
                               shadowLength: style.shadowLength, speed: g.vel.length, ring: ring, opacity: 1 - p)
            }
        }

        // Pull and aim, under the shooter.
        var recoil = Vec2.zero
        if let d = controller.drag, let s = state.shooter {
            let pull = d.current - s.pos
            let power = Flick.power(forPull: pull.length)
            let dir = (-pull).normalized
            recoil = pull.normalized * Flick.recoil(forPull: pull.length) * (reduceMotion ? 0 : 1)
            let center = t.screen(s.pos + recoil)
            let finger = t.screen(s.pos + pull.normalized * min(pull.length, Flick.maxPull))
            if let power {
                var band = Path()
                band.move(to: center)
                band.addLine(to: finger)
                ctx.stroke(band, with: .color(Palette.amberDeep.opacity(0.5)),
                           style: StrokeStyle(lineWidth: (2.5 + 5 * power) * t.scale + 1.5, lineCap: .round))
                ctx.stroke(band, with: .color(Palette.amberLight.opacity(0.9)),
                           style: StrokeStyle(lineWidth: (1.2 + 2.5 * power) * t.scale, lineCap: .round))
                ctx.fill(Path(ellipseIn: CGRect(x: finger.x - 5, y: finger.y - 5, width: 10, height: 10)),
                         with: .color(Palette.amberLight))
                let start = s.pos + dir * (s.radius + 4)
                let end = start + dir * aimLength
                var aim = Path()
                aim.move(to: t.screen(start))
                aim.addLine(to: t.screen(end))
                ctx.stroke(aim, with: .color(.white.opacity(0.85)),
                           style: StrokeStyle(lineWidth: max(1.5, 2 * t.scale), lineCap: .round, dash: [6, 5]))
            } else {
                ctx.stroke(Path(ellipseIn: CGRect(x: center.x - t.length(24), y: center.y - t.length(24),
                                                  width: t.length(48), height: t.length(48))),
                           with: .color(.white.opacity(0.35)), style: StrokeStyle(lineWidth: 1.5, dash: [3, 4]))
            }
        }

        // The rival's faint aim.
        if let dir = controller.rivalAim, let s = state.shooter {
            let start = s.pos + dir * (s.radius + 4)
            var aim = Path()
            aim.move(to: t.screen(start))
            aim.addLine(to: t.screen(start + dir * 48))
            ctx.stroke(aim, with: .color(Palette.paper.opacity(0.45)),
                       style: StrokeStyle(lineWidth: max(1.2, 1.8 * t.scale), lineCap: .round, dash: [4, 5]))
        }

        // Three Holes: a chalk-dust ring around where the player on turn has to go next.
        if controller.mode == .covas, controller.stage != .rolling, controller.stage != .finished,
           let goal = covasGoal(state) {
            let c = t.screen(goal.pos)
            let r = t.length(goal.radius)
            let pulse = reduceMotion ? 0.5 : 0.5 + 0.5 * sin(controller.clock * 2.6)
            let tone = state.current == .me ? Palette.amberLight : Palette.paper
            ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                       with: .color(tone.opacity(0.45 + 0.3 * pulse)),
                       style: StrokeStyle(lineWidth: max(1.5, t.length(2.2)), lineCap: .round, dash: [t.length(6), t.length(5)]))
        }

        // Your shooter glows softly while it waits for your thumb.
        if controller.canAim, controller.drag == nil, let s = state.shooter {
            let c = t.screen(s.pos)
            let pulse = reduceMotion ? 0.5 : 0.5 + 0.5 * sin(controller.clock * 3.2)
            let r = t.length(s.radius + 7 + 3 * pulse)
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                     with: .radialGradient(Gradient(colors: [Palette.amber.opacity(0.0), Palette.amber.opacity(0.28 * (0.6 + 0.4 * pulse)), .clear]),
                                           center: c, startRadius: t.length(s.radius) * 0.9, endRadius: r))
        }

        // Marbles in play, interpolated between physics steps.
        let thinking = controller.stage == .rivalThinking && !reduceMotion
        for b in state.world.bodies {
            let pos = b.prevPos + (b.pos - b.prevPos) * alpha
            var screenPos = t.screen(b.kind.isShooter && controller.drag != nil ? pos + recoil : pos)
            var tilt: CGFloat = 0
            if thinking, case .shooter(.rival) = b.kind {
                tilt = CGFloat(sin(controller.clock * 5) * 1.6) * t.scale
                screenPos.y -= t.scale * 0.6
            }
            let (lk, ring) = look(for: b.kind)
            // Resting at the bottom of a hole: a little smaller, and no shadow on the ground.
            let sunk = b.inHole != nil && !b.isMoving && controller.mode == .covas
            let squash = effects.squashes[b.id]
            let squashAmount = squash.map { CGFloat($0.amount * (1 - $0.age / Effects.Squash.life)) } ?? 0
            MarbleArt.draw(ctx, look: lk, at: screenPos, radius: t.length(b.radius),
                           roll: reduceMotion ? 0 : b.rolled / b.radius,
                           shadowLength: sunk ? 0 : style.shadowLength, speed: b.motion.length,
                           squash: squashAmount, squashAngle: -(squash?.angle ?? 0), ring: ring,
                           scale: sunk ? 0.84 : 1, tilt: tilt)
        }

        // Glints of glass on a win.
        for p in effects.particles where p.glint {
            let k = 1 - p.age / p.life
            let c = t.screen(p.pos)
            let s = CGFloat(p.size) * t.scale * CGFloat(0.6 + 0.4 * k)
            var star = Path()
            star.move(to: CGPoint(x: c.x, y: c.y - s))
            star.addQuadCurve(to: CGPoint(x: c.x + s, y: c.y), control: c)
            star.addQuadCurve(to: CGPoint(x: c.x, y: c.y + s), control: c)
            star.addQuadCurve(to: CGPoint(x: c.x - s, y: c.y), control: c)
            star.addQuadCurve(to: CGPoint(x: c.x, y: c.y - s), control: c)
            ctx.fill(star, with: .color(Color.white.opacity(0.95 * k)))
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - s * 0.35, y: c.y - s * 0.35, width: s * 0.7, height: s * 0.7)),
                     with: .color(Palette.amberLight.opacity(0.8 * k)))
        }
    }
}
