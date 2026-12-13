import SwiftUI

struct RGB: Equatable {
    var r: Double, g: Double, b: Double

    init(_ hex: UInt32) {
        r = Double((hex >> 16) & 0xFF) / 255
        g = Double((hex >> 8) & 0xFF) / 255
        b = Double(hex & 0xFF) / 255
    }

    init(r: Double, g: Double, b: Double) {
        self.r = r; self.g = g; self.b = b
    }

    func color(_ opacity: Double = 1) -> Color {
        Color(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }

    func mix(_ o: RGB, _ t: Double) -> RGB {
        RGB(r: r + (o.r - r) * t, g: g + (o.g - g) * t, b: b + (o.b - b) * t)
    }

    func lighter(_ t: Double) -> RGB { mix(RGB(0xFFFFFF), t) }
    func darker(_ t: Double) -> RGB { mix(RGB(0x000000), t) }
}

struct MarbleLook: Equatable {
    enum Pattern: Equatable {
        case milk, catsEye, swirl, galaxy, clay, agate, onion, steel, sun, rainbow, night, clear, core
    }

    var pattern: Pattern
    var body: RGB
    var accent: RGB
    var accent2: RGB
    /// 1 is opaque. Clear glass lets the ground through.
    var glass: Double = 0.92
    var matte = false
    var seed: UInt32 = 1

    static func design(_ d: MarbleDesign) -> MarbleLook {
        switch d {
        case .milk:
            return MarbleLook(pattern: .milk, body: RGB(0xF3EEE4), accent: RGB(0xD9E4EC), accent2: RGB(0xFFFFFF), glass: 1, seed: 3)
        case .amber:
            return MarbleLook(pattern: .core, body: RGB(0xF59E0B), accent: RGB(0xFFE7A3), accent2: RGB(0xB45309), glass: 0.9, seed: 5)
        case .catsEye:
            return MarbleLook(pattern: .catsEye, body: RGB(0x9FD3C7), accent: RGB(0x1F8A70), accent2: RGB(0xF2C14E), glass: 0.55, seed: 7)
        case .galaxy:
            return MarbleLook(pattern: .galaxy, body: RGB(0x3B3F8F), accent: RGB(0x0E0B26), accent2: RGB(0xFFF2C2), glass: 0.95, seed: 11)
        case .clay:
            return MarbleLook(pattern: .clay, body: RGB(0xB5653D), accent: RGB(0x7A3E22), accent2: RGB(0xD88B5E), glass: 1, matte: true, seed: 13)
        case .agate:
            return MarbleLook(pattern: .agate, body: RGB(0xC0573A), accent: RGB(0xF4D6B5), accent2: RGB(0x6E2A1C), glass: 0.96, seed: 17)
        case .onion:
            return MarbleLook(pattern: .onion, body: RGB(0xE8D9F0), accent: RGB(0xD7263D), accent2: RGB(0x1B998B), glass: 0.85, seed: 19)
        case .steel:
            return MarbleLook(pattern: .steel, body: RGB(0xA7ADB4), accent: RGB(0x5B6168), accent2: RGB(0xF2F4F6), glass: 1, seed: 23)
        case .matador:
            // Earth of the holes, with a cream and amber swirl.
            return MarbleLook(pattern: .swirl, body: RGB(0x6B4226), accent: RGB(0xF6E7C1), accent2: RGB(0xF59E0B), glass: 0.9, seed: 47)
        case .sun:
            return MarbleLook(pattern: .sun, body: RGB(0xFFD23F), accent: RGB(0xF77F00), accent2: RGB(0xFFF4C2), glass: 0.95, seed: 29)
        case .schoolyard:
            return MarbleLook(pattern: .rainbow, body: RGB(0xEDEFF5), accent: RGB(0xE63946), accent2: RGB(0x2A9D8F), glass: 0.75, seed: 31)
        case .night:
            return MarbleLook(pattern: .night, body: RGB(0x14213D), accent: RGB(0x0B1226), accent2: RGB(0xFFFFFF), glass: 1, seed: 37)
        case .clearGlass:
            return MarbleLook(pattern: .clear, body: RGB(0xDDEFF5), accent: RGB(0xFFFFFF), accent2: RGB(0xA9D6E5), glass: 0.32, seed: 41)
        }
    }

    /// The rival's shooter: deep red glass with a pale swirl.
    static let rivalShooter = MarbleLook(pattern: .swirl, body: RGB(0x7A1E2C), accent: RGB(0xF6F1E7), accent2: RGB(0xE76F51), glass: 0.95, seed: 43)

    /// Marbles in play, by decade. Tints 0 to 2 are warm, 3 to 5 cold, 6 neutral.
    static func game(decade: Decade, tint: Int) -> MarbleLook {
        let warm = tint < 3
        let shade = Double(tint % 3)
        let seed = UInt32(100 + tint * 7 + decade.rawValue)
        if tint == 6 {
            return MarbleLook(pattern: .milk, body: RGB(0xF4F1EA), accent: RGB(0xDCE6EE), accent2: RGB(0xFFFFFF), glass: 1, seed: seed)
        }
        switch decade {
        case .sixties:
            if warm {
                let base = [RGB(0xB5653D), RGB(0xC98552), RGB(0x9C4F33)][Int(shade)]
                return MarbleLook(pattern: .clay, body: base, accent: base.darker(0.35), accent2: base.lighter(0.25), glass: 1, matte: true, seed: seed)
            }
            let tintColor = [RGB(0xBFD7EA), RGB(0xCFE8D5), RGB(0xD9D2EC)][Int(shade)]
            return MarbleLook(pattern: .milk, body: RGB(0xF1EDE4), accent: tintColor, accent2: RGB(0xFFFFFF), glass: 1, seed: seed)
        case .seventies:
            let blades = warm ? [RGB(0xD62828), RGB(0xF77F00), RGB(0xE9C46A)] : [RGB(0x1D4E89), RGB(0x2A9D8F), RGB(0x3A86FF)]
            let second = warm ? [RGB(0xFCBF49), RGB(0xD62828), RGB(0xF4A261)] : [RGB(0x8ECAE6), RGB(0x00B4D8), RGB(0x06D6A0)]
            return MarbleLook(pattern: .catsEye, body: warm ? RGB(0xF7E6C4) : RGB(0xD4ECF2),
                              accent: blades[Int(shade)], accent2: second[Int(shade)], glass: 0.5, seed: seed)
        case .eighties:
            if warm {
                let a = [RGB(0xE63946), RGB(0xF4A261), RGB(0xFF006E)][Int(shade)]
                return MarbleLook(pattern: .swirl, body: RGB(0xFDF0D5), accent: a, accent2: RGB(0xFFBE0B), glass: 0.85, seed: seed)
            }
            let core = [RGB(0x10002B), RGB(0x03045E), RGB(0x240046)][Int(shade)]
            return MarbleLook(pattern: .galaxy, body: [RGB(0x5A189A), RGB(0x0077B6), RGB(0x7B2CBF)][Int(shade)],
                              accent: core, accent2: RGB(0xFFF3B0), glass: 0.95, seed: seed)
        case .nineties:
            let coreColor = warm ? [RGB(0xF59E0B), RGB(0xFB8500), RGB(0xFFB703)][Int(shade)]
                                 : [RGB(0x00B4D8), RGB(0x48CAE4), RGB(0x4361EE)][Int(shade)]
            return MarbleLook(pattern: .core, body: warm ? RGB(0xFFF1D6) : RGB(0xDFF6FB),
                              accent: coreColor, accent2: coreColor.lighter(0.5), glass: 0.42, seed: seed)
        }
    }
}

enum MarbleRing {
    case none, shooter, rival
}

enum MarbleArt {
    /// Draws a marble. `roll` turns the core; the highlight does not turn.
    static func draw(_ ctx: GraphicsContext, look: MarbleLook, at c: CGPoint, radius r: CGFloat,
                     roll: Double = 0, shadowLength: Double = 1, speed: Double = 0,
                     squash: CGFloat = 0, squashAngle: Double = 0, ring: MarbleRing = .none,
                     scale: CGFloat = 1, opacity: Double = 1, tilt: CGFloat = 0, shadow: Bool = true) {
        guard r > 0.5, opacity > 0.01 else { return }
        var base = ctx
        base.opacity = opacity

        // 1. Contact shadow, down and to the right; shorter when the marble is fast.
        if shadow {
            let length = shadowLength * (1 - 0.35 * min(speed / 900, 1)) * Double(scale)
            let off = CGSize(width: r * 0.32 * length, height: r * 0.42 * length)
            let w = r * 2 * (1 + 0.18 * length) * scale
            let h = r * 1.55 * scale
            let rect = CGRect(x: c.x - w / 2 + off.width, y: c.y - h / 2 + off.height + r * 0.15, width: w, height: h)
            base.fill(Path(ellipseIn: rect), with: .radialGradient(
                Gradient(colors: [.black.opacity(0.28), .black.opacity(0.14), .black.opacity(0)]),
                center: CGPoint(x: rect.midX, y: rect.midY), startRadius: 0, endRadius: max(w, h) * 0.52))
        }

        var g = base
        g.translateBy(x: c.x + tilt, y: c.y)
        if squash != 0 {
            g.rotate(by: .radians(squashAngle))
            g.scaleBy(x: 1 - squash, y: 1 + squash * 0.6)
            g.rotate(by: .radians(-squashAngle))
        }
        if scale != 1 { g.scaleBy(x: scale, y: scale) }

        let circle: Path
        if look.matte {
            circle = bumpyCircle(radius: r, seed: look.seed)
        } else {
            circle = Path(ellipseIn: CGRect(x: -r, y: -r, width: r * 2, height: r * 2))
        }

        // 2. Body: darker rim, saturated middle, lighter centre towards the light.
        let a = look.glass
        let body = look.body
        g.fill(circle, with: .radialGradient(
            Gradient(stops: [
                .init(color: body.lighter(look.matte ? 0.18 : 0.42).color(a), location: 0),
                .init(color: body.color(a), location: 0.5),
                .init(color: body.darker(look.matte ? 0.3 : 0.5).color(min(1, a + 0.3)), location: 1),
            ]),
            center: CGPoint(x: -r * 0.35, y: -r * 0.38), startRadius: 0, endRadius: r * 1.55))

        // 3. Core, turned by the distance rolled.
        var core = g
        core.clip(to: circle)
        core.rotate(by: .radians(roll))
        drawPattern(&core, look: look, r: r)

        // Glass depth: the edge darkens.
        g.fill(circle, with: .radialGradient(
            Gradient(colors: [.clear, .black.opacity(0), .black.opacity(look.matte ? 0.16 : 0.3)]),
            center: .zero, startRadius: r * 0.3, endRadius: r))

        // 4. Highlight at the top left and a thread of light on the opposite edge.
        if look.matte {
            g.fill(Path(ellipseIn: CGRect(x: -r * 0.55, y: -r * 0.6, width: r * 0.36, height: r * 0.24)),
                   with: .color(.white.opacity(0.32)))
        } else {
            var hl = g
            hl.rotate(by: .degrees(-32))
            hl.fill(Path(ellipseIn: CGRect(x: -r * 0.42, y: -r * 0.78, width: r * 0.62, height: r * 0.34)),
                    with: .linearGradient(Gradient(colors: [.white.opacity(look.pattern == .steel ? 1 : 0.92), .white.opacity(0.25)]),
                                          startPoint: CGPoint(x: 0, y: -r * 0.78), endPoint: CGPoint(x: 0, y: -r * 0.44)))
            g.fill(Path(ellipseIn: CGRect(x: -r * 0.2, y: -r * 0.36, width: r * 0.13, height: r * 0.13)),
                   with: .color(.white.opacity(0.75)))
            g.stroke(arc(radius: r * 0.82, from: 15, to: 85), with: .color(.white.opacity(0.34)),
                     style: StrokeStyle(lineWidth: max(0.8, r * 0.1), lineCap: .round))
        }

        // 5. The player's shooter wears a thin amber ring.
        switch ring {
        case .shooter:
            g.stroke(Path(ellipseIn: CGRect(x: -r - 1.8, y: -r - 1.8, width: r * 2 + 3.6, height: r * 2 + 3.6)),
                     with: .color(Palette.amber), lineWidth: max(1.4, r * 0.11))
        case .rival:
            g.stroke(Path(ellipseIn: CGRect(x: -r - 1.6, y: -r - 1.6, width: r * 2 + 3.2, height: r * 2 + 3.2)),
                     with: .color(Palette.paper.opacity(0.85)), lineWidth: max(1.2, r * 0.08))
        case .none:
            break
        }
    }

    private static func arc(radius: CGFloat, from a0: Double, to a1: Double) -> Path {
        var p = Path()
        let steps = 16
        for i in 0...steps {
            let a = (a0 + (a1 - a0) * Double(i) / Double(steps)) * .pi / 180
            let pt = CGPoint(x: cos(a) * radius, y: sin(a) * radius)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        return p
    }

    private static func bumpyCircle(radius r: CGFloat, seed: UInt32) -> Path {
        var p = Path()
        let phase = Double(seed % 17)
        let steps = 40
        for i in 0...steps {
            let t = Double(i) / Double(steps) * 2 * .pi
            let rr = r * (1 + 0.035 * sin(5 * t + phase) + 0.022 * sin(9 * t + phase * 1.7))
            let pt = CGPoint(x: cos(t) * rr, y: sin(t) * rr)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }

    private static func drawPattern(_ g: inout GraphicsContext, look: MarbleLook, r: CGFloat) {
        let a = look.accent, b = look.accent2
        switch look.pattern {
        case .milk:
            for k in 0..<3 {
                var p = Path()
                let off = CGFloat(k - 1) * r * 0.45
                p.move(to: CGPoint(x: -r, y: off - r * 0.2))
                p.addCurve(to: CGPoint(x: r, y: off + r * 0.25),
                           control1: CGPoint(x: -r * 0.3, y: off - r * 0.7),
                           control2: CGPoint(x: r * 0.3, y: off + r * 0.75))
                g.stroke(p, with: .color((k == 1 ? b : a).color(0.55)), lineWidth: r * 0.32)
            }
        case .catsEye:
            for k in 0..<4 {
                var vane = g
                vane.rotate(by: .degrees(Double(k) * 45 + 10))
                let w = r * (k % 2 == 0 ? 0.36 : 0.26)
                let vanePath = Path { p in
                    p.move(to: CGPoint(x: -r * 0.95, y: 0))
                    p.addQuadCurve(to: CGPoint(x: r * 0.95, y: 0), control: CGPoint(x: 0, y: -w))
                    p.addQuadCurve(to: CGPoint(x: -r * 0.95, y: 0), control: CGPoint(x: 0, y: w))
                }
                vane.fill(vanePath, with: .color((k % 2 == 0 ? a : b).color(0.92)))
            }
            // The vertical vein.
            g.fill(Path(ellipseIn: CGRect(x: -r * 0.08, y: -r * 0.95, width: r * 0.16, height: r * 1.9)),
                   with: .color(b.lighter(0.2).color(0.85)))
        case .swirl:
            for (color, phase, width) in [(a, 0.0, 0.24), (b, Double.pi, 0.14)] {
                var p = Path()
                let steps = 40
                for i in 0...steps {
                    let t = Double(i) / Double(steps)
                    let ang = t * 3.4 * .pi + phase
                    let rr = r * (0.05 + 0.95 * t)
                    let pt = CGPoint(x: cos(ang) * rr, y: sin(ang) * rr)
                    if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
                }
                g.stroke(p, with: .color(color.color(0.9)), style: StrokeStyle(lineWidth: r * width, lineCap: .round))
            }
        case .galaxy:
            g.fill(Path(ellipseIn: CGRect(x: -r * 0.62, y: -r * 0.62, width: r * 1.24, height: r * 1.24)),
                   with: .radialGradient(Gradient(colors: [a.color(1), a.color(0.85), a.color(0)]),
                                         center: .zero, startRadius: 0, endRadius: r * 0.7))
            var rng = SeededRandom(seed: look.seed)
            for _ in 0..<12 {
                let ang = rng.next() * 2 * .pi
                let rad = r * CGFloat(0.12 + 0.75 * rng.next())
                let size = r * CGFloat(0.06 + 0.07 * rng.next())
                let pt = CGPoint(x: cos(ang) * rad, y: sin(ang) * rad)
                g.fill(Path(ellipseIn: CGRect(x: pt.x - size, y: pt.y - size, width: size * 2, height: size * 2)),
                       with: .color(b.color(0.95)))
            }
        case .clay:
            var rng = SeededRandom(seed: look.seed)
            for _ in 0..<14 {
                let pt = CGPoint(x: CGFloat(rng.signed()) * r * 0.8, y: CGFloat(rng.signed()) * r * 0.8)
                let s = r * CGFloat(0.04 + 0.05 * rng.next())
                g.fill(Path(ellipseIn: CGRect(x: pt.x - s, y: pt.y - s, width: s * 2, height: s * 2)),
                       with: .color((rng.next() > 0.5 ? a : b).color(0.6)))
            }
        case .agate:
            for k in 0..<5 {
                let inset = CGFloat(k) * r * 0.18
                let rect = CGRect(x: -r * 1.1 + inset + r * 0.2, y: -r * 0.9 + inset, width: r * 1.9 - inset * 2, height: r * 1.6 - inset * 2)
                g.stroke(Path(ellipseIn: rect), with: .color((k % 2 == 0 ? a : b).color(0.65)), lineWidth: r * 0.1)
            }
        case .onion:
            for k in 0..<18 {
                var line = g
                line.rotate(by: .degrees(Double(k) * 20))
                var p = Path()
                p.move(to: .zero)
                p.addQuadCurve(to: CGPoint(x: r, y: 0), control: CGPoint(x: r * 0.5, y: r * 0.22))
                let color = [a, b, look.body.darker(0.2)][k % 3]
                line.stroke(p, with: .color(color.color(0.8)), lineWidth: r * 0.09)
            }
        case .steel:
            g.fill(Path(CGRect(x: -r, y: r * 0.05, width: r * 2, height: r)),
                   with: .linearGradient(Gradient(colors: [a.color(0.55), RGB(0x6B4F3A).color(0.35)]),
                                         startPoint: CGPoint(x: 0, y: 0), endPoint: CGPoint(x: 0, y: r)))
            g.fill(Path(CGRect(x: -r, y: -r * 0.02, width: r * 2, height: r * 0.07)), with: .color(b.color(0.6)))
        case .sun:
            for k in 0..<10 {
                var ray = g
                ray.rotate(by: .degrees(Double(k) * 36))
                let p = Path { p in
                    p.move(to: CGPoint(x: r * 0.18, y: -r * 0.12))
                    p.addLine(to: CGPoint(x: r, y: 0))
                    p.addLine(to: CGPoint(x: r * 0.18, y: r * 0.12))
                }
                ray.fill(p, with: .color(a.color(0.85)))
            }
            g.fill(Path(ellipseIn: CGRect(x: -r * 0.3, y: -r * 0.3, width: r * 0.6, height: r * 0.6)), with: .color(b.color(0.9)))
        case .rainbow:
            let colors = [a, RGB(0xF4A261), RGB(0xE9C46A), b, RGB(0x457B9D)]
            for (k, color) in colors.enumerated() {
                var p = Path()
                let y = (CGFloat(k) - 2) * r * 0.32
                p.move(to: CGPoint(x: -r, y: y + r * 0.3))
                p.addCurve(to: CGPoint(x: r, y: y - r * 0.3),
                           control1: CGPoint(x: -r * 0.3, y: y - r * 0.5), control2: CGPoint(x: r * 0.3, y: y + r * 0.5))
                g.stroke(p, with: .color(color.color(0.85)), lineWidth: r * 0.2)
            }
        case .night:
            var rng = SeededRandom(seed: look.seed)
            for _ in 0..<11 {
                let pt = CGPoint(x: CGFloat(rng.signed()) * r * 0.85, y: CGFloat(rng.signed()) * r * 0.85)
                let s = r * CGFloat(0.03 + 0.05 * rng.next())
                g.fill(Path(ellipseIn: CGRect(x: pt.x - s, y: pt.y - s, width: s * 2, height: s * 2)), with: .color(b.color(0.9)))
            }
            g.stroke(Path(ellipseIn: CGRect(x: -r * 0.55, y: -r * 0.55, width: r * 1.1, height: r * 1.1)),
                     with: .color(RGB(0x3A5A9A).color(0.5)), lineWidth: r * 0.12)
        case .clear:
            var rng = SeededRandom(seed: look.seed)
            for _ in 0..<4 {
                let pt = CGPoint(x: CGFloat(rng.signed()) * r * 0.6, y: CGFloat(rng.signed()) * r * 0.6)
                let s = r * CGFloat(0.06 + 0.08 * rng.next())
                g.stroke(Path(ellipseIn: CGRect(x: pt.x - s, y: pt.y - s, width: s * 2, height: s * 2)),
                         with: .color(.white.opacity(0.55)), lineWidth: max(0.6, r * 0.04))
            }
        case .core:
            var p = Path()
            let steps = 24
            for i in 0...steps {
                let t = Double(i) / Double(steps)
                let y = (t * 2 - 1) * Double(r) * 0.85
                let x = sin(t * 2.4 * .pi) * Double(r) * 0.28
                let pt = CGPoint(x: x, y: y)
                if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
            }
            g.stroke(p, with: .color(a.color(0.95)), style: StrokeStyle(lineWidth: r * 0.42, lineCap: .round))
            g.stroke(p, with: .color(b.color(0.9)), style: StrokeStyle(lineWidth: r * 0.13, lineCap: .round))
        }
    }
}

/// A single marble as a SwiftUI view, for menus and the collection.
struct MarbleView: View {
    var look: MarbleLook
    var size: CGFloat
    var roll: Double = 0
    var ring: MarbleRing = .none
    var shadow = true

    var body: some View {
        Canvas { ctx, canvasSize in
            MarbleArt.draw(ctx, look: look, at: CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2 - size * 0.04),
                           radius: size * 0.4, roll: roll, shadowLength: 1, ring: ring, shadow: shadow)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
