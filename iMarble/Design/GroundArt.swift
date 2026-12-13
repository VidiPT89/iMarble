import SwiftUI

/// Maps board units (y up, origin at the centre) to the screen.
struct BoardTransform: Equatable {
    var scale: CGFloat
    var origin: CGPoint

    init(fitting size: CGSize, padding: CGFloat = 8) {
        let w = max(size.width - padding * 2, 10)
        let h = max(size.height - padding * 2, 10)
        scale = min(w / CGFloat(World.halfWidth * 2), h / CGFloat(World.halfHeight * 2))
        origin = CGPoint(x: size.width / 2, y: size.height / 2)
    }

    func screen(_ v: Vec2) -> CGPoint {
        CGPoint(x: origin.x + CGFloat(v.x) * scale, y: origin.y - CGFloat(v.y) * scale)
    }

    func board(_ p: CGPoint) -> Vec2 {
        Vec2(Double((p.x - origin.x) / scale), Double((origin.y - p.y) / scale))
    }

    func length(_ d: Double) -> CGFloat { CGFloat(d) * scale }

    var boardRect: CGRect {
        let w = CGFloat(World.halfWidth * 2) * scale
        let h = CGFloat(World.halfHeight * 2) * scale
        return CGRect(x: origin.x - w / 2, y: origin.y - h / 2, width: w, height: h)
    }
}

enum GroundArt {
    struct Style {
        var base: RGB
        var dark: RGB
        var light: RGB
        var shadowLength: Double
    }

    static func style(_ decade: Decade) -> Style {
        switch decade {
        case .sixties: return Style(base: RGB(0xC4A574), dark: RGB(0x9E7F4F), light: RGB(0xDCC293), shadowLength: 1.35)
        case .seventies: return Style(base: RGB(0xA67C52), dark: RGB(0x7E5A37), light: RGB(0xC29A6E), shadowLength: 1.75)
        case .eighties: return Style(base: RGB(0x8C6A45), dark: RGB(0x6A4E31), light: RGB(0xA88560), shadowLength: 0.7)
        case .nineties: return Style(base: RGB(0x9A7550), dark: RGB(0x775636), light: RGB(0xB48E68), shadowLength: 1.0)
        }
    }

    static let cement = RGB(0xB7B1A8)
    static let chalk = Color(white: 0.97)

    /// The whole ground: earth, soft patches made of sines, grain, pebbles and light.
    static func drawGround(_ ctx: GraphicsContext, size: CGSize, decade: Decade, transform: BoardTransform? = nil,
                           hopscotch: Bool = true) {
        let s = style(decade)
        let full = CGRect(origin: .zero, size: size)
        ctx.fill(Path(full), with: .color(s.base.color()))

        let phase = Double(decade.rawValue) * 0.37
        let m = max(size.width, size.height)
        for i in 0..<26 {
            let fi = Double(i)
            let x = size.width * CGFloat(0.5 + 0.48 * sin(fi * 1.71 + phase))
            let y = size.height * CGFloat(0.5 + 0.48 * sin(fi * 2.37 + phase * 1.3))
            let rad = m * CGFloat(0.08 + 0.09 * abs(sin(fi * 0.93 + phase)))
            let tone = i % 3 == 0 ? s.light : s.dark
            let alpha = 0.10 + 0.08 * abs(sin(fi * 1.3))
            ctx.fill(Path(ellipseIn: CGRect(x: x - rad, y: y - rad * 0.8, width: rad * 2, height: rad * 1.6)),
                     with: .radialGradient(Gradient(colors: [tone.color(alpha), tone.color(0)]),
                                           center: CGPoint(x: x, y: y), startRadius: 0, endRadius: rad))
        }

        var rng = SeededRandom(seed: UInt32(decade.rawValue * 977))
        let grains = Int(min(520, size.width * size.height / 900))
        for _ in 0..<grains {
            let x = CGFloat(rng.next()) * size.width
            let y = CGFloat(rng.next()) * size.height
            let d = CGFloat(0.6 + 1.4 * rng.next())
            let tone = rng.next() > 0.5 ? s.dark.darker(0.2) : s.light.lighter(0.15)
            ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: d, height: d)), with: .color(tone.color(0.35)))
        }

        // A few pebbles, with their own highlight.
        for _ in 0..<9 {
            let x = CGFloat(rng.next()) * size.width
            let y = CGFloat(rng.next()) * size.height
            let w = CGFloat(3 + 5 * rng.next()), h = w * CGFloat(0.6 + 0.3 * rng.next())
            let stone = RGB(0x8D8173).mix(s.base, 0.35)
            ctx.fill(Path(ellipseIn: CGRect(x: x + 1.2, y: y + 1.6, width: w, height: h)), with: .color(.black.opacity(0.18)))
            ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: w, height: h)), with: .color(stone.color(0.9)))
            ctx.fill(Path(ellipseIn: CGRect(x: x + w * 0.2, y: y + h * 0.15, width: w * 0.35, height: h * 0.3)), with: .color(.white.opacity(0.3)))
        }

        if decade == .nineties, let t = transform {
            drawCementRim(ctx, size: size, transform: t, rng: &rng)
        } else if decade == .nineties {
            drawCementRim(ctx, size: size, transform: BoardTransform(fitting: size, padding: 0), rng: &rng)
        }
        // Not under the numbered holes of Three Holes, where its 1 2 3 would mislead.
        if decade == .eighties && hopscotch {
            drawHopscotch(ctx, transform: transform ?? BoardTransform(fitting: size, padding: 0))
        }

        drawLight(ctx, size: size, decade: decade)
    }

    private static func drawCementRim(_ ctx: GraphicsContext, size: CGSize, transform t: BoardTransform, rng: inout SeededRandom) {
        let inner = t.boardRect.insetBy(dx: t.length(18), dy: t.length(18))
        var rim = Path(CGRect(origin: .zero, size: size))
        rim.addRoundedRect(in: inner, cornerSize: CGSize(width: t.length(10), height: t.length(10)))
        ctx.fill(rim, with: .color(cement.color()), style: FillStyle(eoFill: true))
        // Concrete speckle.
        for _ in 0..<160 {
            let x = CGFloat(rng.next()) * size.width
            let y = CGFloat(rng.next()) * size.height
            if inner.contains(CGPoint(x: x, y: y)) { continue }
            let d = CGFloat(0.8 + 1.6 * rng.next())
            ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: d, height: d)),
                     with: .color((rng.next() > 0.5 ? cement.darker(0.25) : cement.lighter(0.3)).color(0.6)))
        }
        // The inner kerb edge and one expansion joint across the rim.
        ctx.stroke(Path(roundedRect: inner, cornerSize: CGSize(width: t.length(10), height: t.length(10))),
                   with: .color(.black.opacity(0.22)), lineWidth: 2)
        ctx.stroke(Path(roundedRect: inner.insetBy(dx: -2, dy: -2), cornerSize: CGSize(width: t.length(11), height: t.length(11))),
                   with: .color(.white.opacity(0.25)), lineWidth: 1)
        let jy = t.screen(Vec2(0, 60)).y
        var joint = Path()
        joint.move(to: CGPoint(x: 0, y: jy))
        joint.addLine(to: CGPoint(x: inner.minX, y: jy))
        joint.move(to: CGPoint(x: inner.maxX, y: jy + 6))
        joint.addLine(to: CGPoint(x: size.width, y: jy + 6))
        ctx.stroke(joint, with: .color(.black.opacity(0.28)), lineWidth: 1.4)
    }

    private static func drawHopscotch(_ ctx: GraphicsContext, transform t: BoardTransform) {
        // A faded schoolyard hopscotch in the corner, out of play.
        let cell = 30.0
        let origin = Vec2(-172, 132)
        var p = Path()
        for row in 0..<3 {
            let y = origin.y + Double(row) * cell
            let a = t.screen(Vec2(origin.x, y)), b = t.screen(Vec2(origin.x + cell, y + cell))
            p.addRect(CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(b.x - a.x), height: abs(b.y - a.y)))
        }
        let a = t.screen(Vec2(origin.x + cell, origin.y + cell)), b = t.screen(Vec2(origin.x + cell * 2, origin.y + cell * 2))
        p.addRect(CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(b.x - a.x), height: abs(b.y - a.y)))
        ctx.stroke(p, with: .color(chalk.opacity(0.22)), style: StrokeStyle(lineWidth: max(1.2, t.length(2)), dash: [t.length(14), t.length(5)]))
        for (i, label) in ["1", "2", "3"].enumerated() {
            let c = t.screen(Vec2(origin.x + cell / 2, origin.y + cell / 2 + Double(i) * cell))
            ctx.draw(Text(label).font(.system(size: max(8, t.length(13)), weight: .bold)).foregroundColor(chalk.opacity(0.2)), at: c)
        }
    }

    private static func drawLight(_ ctx: GraphicsContext, size: CGSize, decade: Decade) {
        let full = Path(CGRect(origin: .zero, size: size))
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let far = max(size.width, size.height) * 0.78
        switch decade {
        case .sixties:
            ctx.fill(full, with: .linearGradient(Gradient(colors: [RGB(0xFFD58A).color(0.22), .clear]),
                                                 startPoint: .zero, endPoint: CGPoint(x: size.width * 0.7, y: size.height * 0.6)))
            ctx.fill(full, with: .radialGradient(Gradient(colors: [.clear, RGB(0xB8741A).color(0.3)]),
                                                 center: center, startRadius: far * 0.45, endRadius: far))
        case .seventies:
            ctx.fill(full, with: .linearGradient(Gradient(colors: [RGB(0xFF9E5E).color(0.2), .clear, RGB(0x3B1F0E).color(0.22)]),
                                                 startPoint: CGPoint(x: size.width, y: 0), endPoint: CGPoint(x: 0, y: size.height)))
            ctx.fill(full, with: .radialGradient(Gradient(colors: [.clear, .black.opacity(0.22)]),
                                                 center: center, startRadius: far * 0.5, endRadius: far))
        case .eighties:
            ctx.fill(full, with: .radialGradient(Gradient(colors: [.white.opacity(0.1), .clear]),
                                                 center: center, startRadius: 0, endRadius: far * 0.8))
            ctx.fill(full, with: .radialGradient(Gradient(colors: [.clear, .black.opacity(0.16)]),
                                                 center: center, startRadius: far * 0.55, endRadius: far))
        case .nineties:
            ctx.fill(full, with: .color(RGB(0x9CC3E6).color(0.07)))
            ctx.fill(full, with: .radialGradient(Gradient(colors: [.clear, RGB(0x1C2733).color(0.2)]),
                                                 center: center, startRadius: far * 0.55, endRadius: far))
        }
    }

    // MARK: - Chalk

    /// A hand-drawn chalk circle: not perfect, with small gaps and a wavering width.
    static func chalkCircle(_ ctx: GraphicsContext, center: CGPoint, radius: CGFloat, width: CGFloat, seed: UInt32, opacity: Double = 0.88) {
        var rng = SeededRandom(seed: seed)
        let p1 = rng.next() * 6, p2 = rng.next() * 6
        let gapStart = rng.next() * 2 * .pi
        let steps = 140
        for pass in 0..<2 {
            for i in 0..<steps {
                let t0 = Double(i) / Double(steps) * 2 * .pi
                let t1 = Double(i + 1) / Double(steps) * 2 * .pi
                // About 2% of the stroke misses.
                let d = abs(remainder(t0 - gapStart, 2 * .pi))
                if d < 0.07 || abs(remainder(t0 - gapStart - 2.4, 2 * .pi)) < 0.035 { continue }
                func point(_ t: Double) -> CGPoint {
                    let wobble = 1 + 0.012 * sin(3 * t + p1) + 0.007 * sin(7 * t + p2)
                    let rr = radius * CGFloat(wobble) + CGFloat(pass) * 0.8
                    return CGPoint(x: center.x + cos(t) * rr, y: center.y + sin(t) * rr)
                }
                var seg = Path()
                seg.move(to: point(t0))
                seg.addLine(to: point(t1))
                let w = width * CGFloat(0.8 + 0.35 * sin(5 * t0 + p2) + 0.1 * sin(13 * t0))
                ctx.stroke(seg, with: .color(chalk.opacity(pass == 0 ? opacity : opacity * 0.3)),
                           style: StrokeStyle(lineWidth: pass == 0 ? w : w * 0.5, lineCap: .round))
            }
        }
    }

    static func chalkLine(_ ctx: GraphicsContext, from a: CGPoint, to b: CGPoint, width: CGFloat, seed: UInt32, opacity: Double = 0.88) {
        var rng = SeededRandom(seed: seed)
        let steps = 40
        let phase = rng.next() * 6
        let normal = CGPoint(x: -(b.y - a.y), y: b.x - a.x)
        let len = max(hypot(normal.x, normal.y), 1)
        for i in 0..<steps {
            let t0 = CGFloat(i) / CGFloat(steps), t1 = CGFloat(i + 1) / CGFloat(steps)
            func pt(_ t: CGFloat) -> CGPoint {
                let off = CGFloat(sin(Double(t) * 9 + phase)) * width * 0.35
                return CGPoint(x: a.x + (b.x - a.x) * t + normal.x / len * off,
                               y: a.y + (b.y - a.y) * t + normal.y / len * off)
            }
            var seg = Path()
            seg.move(to: pt(t0))
            seg.addLine(to: pt(t1))
            let w = width * CGFloat(0.8 + 0.3 * sin(Double(t0) * 17 + phase))
            ctx.stroke(seg, with: .color(chalk.opacity(opacity)), style: StrokeStyle(lineWidth: w, lineCap: .round))
        }
    }

    /// Chalk, hole and lines for a mode, in board space.
    static func drawMarkings(_ ctx: GraphicsContext, transform t: BoardTransform, mode: Mode, decade: Decade) {
        let chalkWidth = max(1.6, t.length(2.6))
        let seed = UInt32(decade.rawValue) &* 31 &+ UInt32(mode.rawValue.count)

        // The low lip around the board.
        let rect = t.boardRect
        ctx.stroke(Path(roundedRect: rect, cornerSize: CGSize(width: 10, height: 10)), with: .color(.black.opacity(0.22)), lineWidth: 3)
        ctx.stroke(Path(roundedRect: rect.insetBy(dx: 2.5, dy: 2.5), cornerSize: CGSize(width: 8, height: 8)), with: .color(.white.opacity(0.1)), lineWidth: 1)

        // The risco, where the first flick of a turn starts.
        let risco = t.screen(Geometry.risco)
        chalkLine(ctx, from: CGPoint(x: risco.x - t.length(34), y: risco.y + t.length(22)),
                  to: CGPoint(x: risco.x + t.length(34), y: risco.y + t.length(22)), width: chalkWidth, seed: seed &+ 3, opacity: 0.7)

        switch mode {
        case .ring:
            chalkCircle(ctx, center: t.screen(.zero), radius: t.length(Geometry.ringRadius), width: chalkWidth, seed: seed)
        case .triangle:
            chalkCircle(ctx, center: t.screen(.zero), radius: t.length(Geometry.triangleRadius), width: chalkWidth, seed: seed &+ 9)
        case .line:
            let goalA = t.screen(Vec2(-World.halfWidth + 12, Geometry.goalY))
            let goalB = t.screen(Vec2(World.halfWidth - 12, Geometry.goalY))
            chalkLine(ctx, from: goalA, to: goalB, width: chalkWidth * 1.25, seed: seed &+ 5)
            let lineA = t.screen(Vec2(-140, Geometry.lineY)), lineB = t.screen(Vec2(140, Geometry.lineY))
            chalkLine(ctx, from: lineA, to: lineB, width: chalkWidth * 0.6, seed: seed &+ 7, opacity: 0.35)
        case .hole:
            let c = t.screen(Geometry.holeCenter)
            chalkCircle(ctx, center: c, radius: t.length(Geometry.stuckRadius), width: chalkWidth * 0.6, seed: seed &+ 11, opacity: 0.32)
            drawHole(ctx, center: c, radius: t.length(22), decade: decade)
        case .covas:
            // Three holes dug in a line, numbered in chalk beside each one.
            for (i, p) in Geometry.covas.enumerated() {
                let c = t.screen(p)
                drawHole(ctx, center: c, radius: t.length(22), decade: decade)
                let label = Text("\(i + 1)")
                    .font(.system(size: max(10, t.length(17)), weight: .heavy, design: .rounded))
                    .foregroundColor(chalk.opacity(0.62))
                ctx.draw(label, at: CGPoint(x: c.x + t.length(44), y: c.y))
            }
        }
    }

    /// A hole in the earth: a rim of loose soil, then the dark pit.
    static func drawHole(_ ctx: GraphicsContext, center c: CGPoint, radius r: CGFloat, decade: Decade) {
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - r * 1.35, y: c.y - r * 1.3, width: r * 2.7, height: r * 2.6)),
                 with: .radialGradient(Gradient(colors: [.black.opacity(0.0), .black.opacity(0.18), .clear]),
                                       center: c, startRadius: r * 0.9, endRadius: r * 1.35))
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                 with: .radialGradient(Gradient(stops: [
                    .init(color: Color(hex: 0x0D0805), location: 0),
                    .init(color: Color(hex: 0x24160C), location: 0.6),
                    .init(color: style(decade).dark.darker(0.3).color(), location: 1),
                 ]), center: CGPoint(x: c.x + r * 0.15, y: c.y + r * 0.2), startRadius: 0, endRadius: r))
        var lipLight = Path()
        lipLight.addArc(center: c, radius: r - 0.5, startAngle: .degrees(20), endAngle: .degrees(160), clockwise: false)
        ctx.stroke(lipLight, with: .color(.white.opacity(0.18)), lineWidth: 1.5)
    }
}

/// The ground and the chalk, redrawn only when the decade, mode or size changes.
struct GroundLayer: View, Equatable {
    var decade: Decade
    var mode: Mode?
    var boardSize: CGSize?

    var body: some View {
        Canvas(rendersAsynchronously: false) { ctx, size in
            let t = BoardTransform(fitting: boardSize ?? size)
            GroundArt.drawGround(ctx, size: size, decade: decade, transform: boardSize == nil ? nil : t,
                                 hopscotch: mode != .covas)
            if let mode {
                GroundArt.drawMarkings(ctx, transform: t, mode: mode, decade: decade)
            }
        }
        .accessibilityHidden(true)
    }
}
