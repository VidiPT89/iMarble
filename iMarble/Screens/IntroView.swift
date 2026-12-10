import SwiftUI

/// The short opening: a glass marble rolls in, catches the sun and stops; the name settles;
/// the authorship lines appear; then it lifts and dissolves into the home screen.
struct IntroView: View {
    let decade: Decade
    let onFinish: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppModel.self) private var app
    @State private var start = Date()
    @State private var exitAt: Double?
    @State private var done = false
    @State private var landed = false

    private let rollTime = 1.25
    private let titleAt = 1.35
    private let creditsAt = 1.8
    private let creditsVisible = 2.3
    private let hold = 3.2
    private let exitLength = 0.5

    var body: some View {
        TimelineView(.animation(paused: done)) { timeline in
            let t = timeline.date.timeIntervalSince(start)
            GeometryReader { geo in
                content(t: t, size: geo.size)
            }
            .onChange(of: t >= finishTime) { _, over in
                if over { finish() }
            }
            .onChange(of: !reduceMotion && t >= rollTime) { _, stopped in
                if stopped && !landed {
                    landed = true
                    SoundEngine.shared.play(.land)
                }
            }
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onTapGesture { skip() }
        .accessibilityAction(named: Text(app.t(.skip))) { skip() }
    }

    private var naturalExit: Double { reduceMotion ? 2.6 : creditsVisible + hold }

    private var exitStart: Double { exitAt ?? naturalExit }

    private var finishTime: Double { exitStart + (reduceMotion ? 0.4 : exitLength) }

    private func skip() {
        let t = Date().timeIntervalSince(start)
        if exitAt == nil && t < naturalExit { exitAt = t }
    }

    private func finish() {
        guard !done else { return }
        done = true
        onFinish()
    }

    private func smooth(_ x: Double) -> Double {
        let c = clamp(x, 0, 1)
        return c * c * (3 - 2 * c)
    }

    @ViewBuilder
    private func content(t: Double, size: CGSize) -> some View {
        let exitP = smooth((t - exitStart) / (reduceMotion ? 0.4 : exitLength))
        let fadeIn: Double = reduceMotion ? smooth(t / 0.4) : 1
        let r = min(size.width, size.height) * 0.085
        let center = CGPoint(x: size.width / 2, y: size.height * 0.4)
        let titleP = reduceMotion ? fadeIn : smooth((t - titleAt) / 0.45)
        let creditsP = reduceMotion ? fadeIn : smooth((t - creditsAt) / 0.5)

        ZStack {
            Palette.ink
            GroundLayer(decade: decade, mode: nil).equatable()
                .opacity(reduceMotion ? fadeIn : smooth(t / 0.35))
            LinearGradient(colors: [.clear, Palette.ink.opacity(0.35), Palette.ink.opacity(0.9)],
                           startPoint: .center, endPoint: .bottom)

            Canvas { ctx, _ in
                drawMarble(ctx, t: t, center: center, r: r, width: size.width)
            }
            .opacity(reduceMotion ? fadeIn : 1)

            VStack(spacing: 0) {
                Spacer().frame(height: center.y + r * 1.6)
                Wordmark(size: min(64, size.width * 0.15), color: Palette.paper)
                    .shadow(color: .black.opacity(0.35), radius: 10, y: 4)
                    .opacity(titleP)
                    .scaleEffect(reduceMotion ? 1 : 1.04 - 0.04 * titleP)
                    .offset(y: reduceMotion ? 0 : (1 - titleP) * 10)
                Spacer()
                credits
                    .opacity(creditsP)
                    .offset(y: reduceMotion ? 0 : (1 - creditsP) * 8)
                    .padding(.bottom, max(40, size.height * 0.08))
            }
            .frame(maxWidth: .infinity)
        }
        .opacity(1 - exitP)
        .offset(y: reduceMotion ? 0 : -24 * exitP)
    }

    private var credits: some View {
        VStack(spacing: 8) {
            Text(L10n.developedBy)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Palette.paper)
            Link(L10n.website, destination: URL(string: L10n.website)!)
                .font(.footnote.weight(.medium))
                .foregroundStyle(Palette.amberLight)
            Link(L10n.github, destination: URL(string: L10n.github)!)
                .font(.footnote.weight(.medium))
                .foregroundStyle(Palette.amberLight)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 22)
        .padding(.vertical, 14)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Palette.ink.opacity(0.72)))
    }

    private func drawMarble(_ ctx: GraphicsContext, t: Double, center: CGPoint, r: CGFloat, width: CGFloat) {
        let look = MarbleLook.design(.catsEye)
        if reduceMotion {
            MarbleArt.draw(ctx, look: look, at: center, radius: r, shadowLength: 1.3)
            return
        }
        // Rolling in with an even deceleration, like a real flick.
        let x0 = -r * 2
        let p = clamp(t / rollTime, 0, 1)
        let eased = 1 - (1 - p) * (1 - p)
        let x = x0 + (center.x - x0) * CGFloat(eased)
        let roll = Double(x - x0) / Double(r)
        let speed = (1 - p) * 900
        MarbleArt.draw(ctx, look: look, at: CGPoint(x: x, y: center.y), radius: r,
                       roll: roll, shadowLength: 1.3, speed: speed)

        // A glint of sun as it slows.
        let g = clamp((t - 0.95) / 0.55, 0, 1)
        if g > 0 && g < 1 {
            let bell = sin(g * .pi)
            var glint = ctx
            glint.opacity = bell
            let c = CGPoint(x: x - r * 0.35, y: center.y - r * 0.42)
            let s = r * 0.9 * CGFloat(bell)
            var star = Path()
            star.move(to: CGPoint(x: c.x, y: c.y - s))
            star.addQuadCurve(to: CGPoint(x: c.x + s * 0.5, y: c.y), control: c)
            star.addQuadCurve(to: CGPoint(x: c.x, y: c.y + s), control: c)
            star.addQuadCurve(to: CGPoint(x: c.x - s * 0.5, y: c.y), control: c)
            star.addQuadCurve(to: CGPoint(x: c.x, y: c.y - s), control: c)
            glint.fill(star, with: .color(.white))
            var wide = Path()
            wide.move(to: CGPoint(x: c.x - s, y: c.y))
            wide.addQuadCurve(to: CGPoint(x: c.x + s, y: c.y), control: CGPoint(x: c.x, y: c.y - s * 0.12))
            wide.addQuadCurve(to: CGPoint(x: c.x - s, y: c.y), control: CGPoint(x: c.x, y: c.y + s * 0.12))
            glint.fill(wide, with: .color(.white.opacity(0.8)))
        }

        // A little dust settles where it stopped.
        let d = (t - (rollTime - 0.1)) / 1.1
        if d > 0 && d < 1 {
            var rng = SeededRandom(seed: 99)
            for _ in 0..<16 {
                let a = rng.next() * .pi * 2
                let v = 0.6 + rng.next() * 1.4
                let dist = r * CGFloat(0.9 + v * (1 - pow(1 - d, 2)))
                let px = center.x + cos(a) * dist * 1.3
                let py = center.y + r * 0.7 + sin(a) * dist * 0.35 + CGFloat(d * d) * r * 0.3
                let s = r * CGFloat(0.05 + 0.05 * rng.next())
                ctx.fill(Path(ellipseIn: CGRect(x: px - s, y: py - s, width: s * 2, height: s * 2)),
                         with: .color(GroundArt.style(decade).light.lighter(0.25).color(0.7 * (1 - d))))
            }
        }
    }
}
