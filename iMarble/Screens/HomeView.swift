import SwiftUI

struct HomeView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let decade = app.progress.decade
        GeometryReader { geo in
            ZStack(alignment: .bottom) {
                ZStack {
                    GroundLayer(decade: decade, mode: nil).equatable()
                        .id(decade)
                        .transition(.opacity)
                }
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.45), value: decade)
                .ignoresSafeArea()

                VStack(spacing: 0) {
                    topRow
                        .padding(.horizontal, 18)
                        .padding(.top, 6)
                    Spacer(minLength: 0)
                    TrayView(decade: decade, shooter: app.progress.shooterDesign, ready: app.introFinished)
                        .frame(height: min(220, geo.size.height * 0.28))
                    Spacer(minLength: 0)
                    panel
                        .frame(maxWidth: 560)
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    private var topRow: some View {
        HStack {
            HStack(spacing: 6) {
                MarbleView(look: .design(.milk), size: 22, shadow: false)
                Text(app.t(.pouchCount, app.progress.pouch.milk))
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(Palette.paper)
                    .contentTransition(.numericText())
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Capsule().fill(Palette.ink.opacity(0.72)))
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(app.t(.pouch)): \(app.t(.pouchCount, app.progress.pouch.milk))")
            Spacer()
            Button {
                SoundEngine.shared.play(.tick)
                app.showSettings = true
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Palette.paper)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Palette.ink.opacity(0.72)))
            }
            .accessibilityLabel(app.t(.settings))
            .accessibilityIdentifier("settingsGear")
        }
    }

    private var panel: some View {
        @Bindable var model = app
        return VStack(spacing: 16) {
            VStack(spacing: 2) {
                Wordmark(size: 46)
                Text(app.t(app.progress.decade.titleKey))
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Palette.secondaryText)
                    .contentTransition(.opacity)
            }
            AmberSegmented(options: Decade.allCases.map { ($0, "\($0.rawValue)") },
                           selection: Binding(get: { app.progress.decade }, set: { app.setDecade($0) }))
                .accessibilityElement(children: .contain)
                .accessibilityLabel(app.t(.decade))

            Button {
                SoundEngine.shared.play(.tick)
                app.quickPlay()
            } label: {
                Label(app.t(.play), systemImage: "play.fill")
            }
            .buttonStyle(PrimaryButtonStyle(tall: true))
            .accessibilityIdentifier("play")

            Grid(horizontalSpacing: 10, verticalSpacing: 10) {
                GridRow {
                    navButton(.modes, icon: "circle.grid.2x2.fill", route: .modes)
                    navButton(.collection, icon: "circle.hexagongrid.fill", route: .collection)
                }
                GridRow {
                    navButton(.records, icon: "list.number", route: .records)
                    Button {
                        SoundEngine.shared.play(.tick)
                        app.showSettings = true
                    } label: {
                        Label(app.t(.settings), systemImage: "slider.horizontal.3")
                    }
                    .buttonStyle(SecondaryButtonStyle())
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 22)
        .padding(.bottom, 14)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: 30, topTrailingRadius: 30, style: .continuous)
                .fill(Palette.chrome)
                .shadow(color: .black.opacity(0.3), radius: 20, y: -4)
                .ignoresSafeArea(edges: .bottom)
        )
    }

    private func navButton(_ key: L10n.Key, icon: String, route: Route) -> some View {
        Button {
            SoundEngine.shared.play(.tick)
            app.path.append(route)
        } label: {
            Label(app.t(key), systemImage: icon)
        }
        .buttonStyle(SecondaryButtonStyle())
        .accessibilityIdentifier("nav.\(key.rawValue)")
    }
}

/// A shallow tray with three marbles that drop in, settle, and nudge each other now and then.
struct TrayView: View {
    let decade: Decade
    let shooter: MarbleDesign
    let ready: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dropped = false
    @State private var nudge = 0

    private var looks: [(MarbleLook, MarbleRing)] {
        [(MarbleLook.game(decade: decade, tint: 0), .none),
         (MarbleLook.design(shooter), .shooter),
         (MarbleLook.game(decade: decade, tint: 4), .none)]
    }

    var body: some View {
        GeometryReader { geo in
            let w = min(geo.size.width * 0.86, 380)
            let h = geo.size.height
            let size = min(h * 0.36, w * 0.2)
            ZStack {
                // The tray.
                Ellipse()
                    .fill(RadialGradient(colors: [Color(hex: 0x3B2A1C), Color(hex: 0x24180F)], center: .center, startRadius: 0, endRadius: w * 0.5))
                    .frame(width: w, height: h * 0.66)
                    .overlay(Ellipse().strokeBorder(LinearGradient(colors: [Color(hex: 0x8A6440), Color(hex: 0x3A2715)], startPoint: .top, endPoint: .bottom), lineWidth: 6))
                    .overlay(Ellipse().inset(by: 10).stroke(Color.black.opacity(0.35), lineWidth: 6).blur(radius: 4))
                    .shadow(color: .black.opacity(0.35), radius: 12, y: 8)
                ForEach(0..<3, id: \.self) { i in
                    let base = CGFloat(i - 1) * size * 1.08
                    let shift = offset(for: i) * size
                    MarbleView(look: looks[i].0, size: size * 1.25, roll: Double(shift / size) * 2, ring: looks[i].1)
                        .offset(x: base + shift, y: dropped ? 0 : -h * 1.6)
                        .animation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.62).delay(Double(i) * 0.12), value: dropped)
                        .animation(reduceMotion ? nil : .spring(response: 0.6, dampingFraction: 0.7), value: nudge)
                }
            }
            .frame(width: geo.size.width, height: h)
        }
        .accessibilityHidden(true)
        .onAppear { if ready { drop() } }
        .onChange(of: ready) { _, isReady in if isReady { drop() } }
        .task(id: dropped) {
            guard dropped, !reduceMotion else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(3.2))
                nudge += 1
            }
        }
    }

    private func offset(for i: Int) -> CGFloat {
        guard nudge > 0 else { return 0 }
        // The middle marble rolls a touch and pushes a neighbour.
        let phase = nudge % 4
        switch (phase, i) {
        case (1, 1): return 0.12
        case (1, 2): return 0.1
        case (3, 1): return -0.12
        case (3, 0): return -0.1
        default: return 0
        }
    }

    private func drop() {
        guard !dropped else { return }
        if reduceMotion {
            dropped = true
            return
        }
        dropped = true
        for i in 0..<3 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.32 + Double(i) * 0.12) {
                SoundEngine.shared.play(.land)
            }
        }
    }
}
