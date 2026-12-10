import SwiftUI

struct ResultView: View {
    @Environment(AppModel.self) private var app
    let result: MatchController.Result
    let config: MatchConfig
    let onAgain: () -> Void
    let onHome: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.4).ignoresSafeArea()
                .allowsHitTesting(true)
            VStack(spacing: 16) {
                header
                lastHand
                pouchLine
                if result.dailyDone {
                    Label(app.t(.dailyDone), systemImage: "sun.max.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Palette.accentText)
                }
                if !result.newGlass.isEmpty { newGlass }
                VStack(spacing: 10) {
                    Button(app.t(.again)) {
                        SoundEngine.shared.play(.tick)
                        onAgain()
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    Button(app.t(.home)) {
                        SoundEngine.shared.play(.tick)
                        onHome()
                    }
                    .buttonStyle(SecondaryButtonStyle())
                }
                .padding(.top, 4)
            }
            .frame(maxWidth: 360)
            .card(padding: 22)
            .padding(24)
        }
    }

    private var titleKey: L10n.Key {
        switch result.winner {
        case .me: return .resultWin
        case .rival: return .resultLose
        case nil: return .resultDraw
        }
    }

    private var header: some View {
        VStack(spacing: 8) {
            MarbleView(look: result.winner == .rival ? .rivalShooter : MarbleLook.design(app.progress.shooterDesign),
                       size: 72, ring: result.winner == .rival ? .rival : .shooter)
            Text(app.t(titleKey))
                .font(.title2.weight(.heavy))
                .multilineTextAlignment(.center)
                .foregroundStyle(Palette.text)
            Text([config.daily != nil ? app.t(.daily) : nil, app.t(config.mode.titleKey), app.t(config.decade.titleKey)]
                    .compactMap { $0 }.joined(separator: " · "))
                .font(.footnote.weight(.medium))
                .foregroundStyle(Palette.secondaryText)
        }
        .accessibilityElement(children: .combine)
    }

    private var lastHand: some View {
        VStack(spacing: 4) {
            Text(result.isHole ? app.t(.points) : app.t(.lastHand))
                .font(.caption.weight(.semibold))
                .textCase(.uppercase)
                .foregroundStyle(Palette.secondaryText)
            HStack(spacing: 14) {
                Text(app.t(.you)).foregroundStyle(Palette.secondaryText)
                Text("\(result.lastHand.me)  :  \(result.lastHand.rival)")
                    .font(.title.weight(.heavy))
                    .monospacedDigit()
                    .foregroundStyle(Palette.text)
                Text(app.t(.rival)).foregroundStyle(Palette.secondaryText)
            }
            .font(.subheadline.weight(.semibold))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Palette.chrome.opacity(0.6)))
        .accessibilityElement(children: .combine)
    }

    private var pouchLine: some View {
        let text: String
        if !result.forKeeps {
            text = app.t(.pouchFriendly)
        } else if result.pouchChange > 0 {
            text = app.t(.pouchUp, result.pouchChange)
        } else if result.pouchChange < 0 {
            text = app.t(.pouchDown, -result.pouchChange)
        } else {
            text = app.t(.pouchSame)
        }
        return HStack(spacing: 8) {
            MarbleView(look: .design(.milk), size: 22, shadow: false)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(Palette.text)
        }
        .accessibilityElement(children: .combine)
    }

    private var newGlass: some View {
        VStack(spacing: 6) {
            Text(app.t(.newGlass))
                .font(.caption.weight(.semibold))
                .textCase(.uppercase)
                .foregroundStyle(Palette.accentText)
            HStack(spacing: 14) {
                ForEach(result.newGlass, id: \.self) { d in
                    VStack(spacing: 2) {
                        MarbleView(look: .design(d), size: 44)
                        Text(app.t(d.titleKey))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(Palette.text)
                    }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}
