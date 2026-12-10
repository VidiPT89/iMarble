import SwiftUI

struct CollectionView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var spin = 0.0

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 12)], spacing: 12) {
                ForEach(MarbleDesign.allCases, id: \.self) { design in
                    cell(design)
                }
            }
            .padding(16)
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
        .background(Palette.chrome.ignoresSafeArea())
        .navigationTitle(app.t(.collection))
        .navigationBarTitleDisplayMode(.large)
        .toolbarBackground(Palette.chrome, for: .navigationBar)
    }

    @ViewBuilder
    private func cell(_ design: MarbleDesign) -> some View {
        let unlocked = app.progress.isUnlocked(design)
        let selected = app.progress.shooterDesign == design
        Button {
            guard unlocked else { return }
            SoundEngine.shared.play(.land)
            if reduceMotion {
                app.progress.shooterDesign = design
            } else {
                withAnimation(Motion.surface) {
                    app.progress.shooterDesign = design
                    spin += 1
                }
            }
            app.saveProgress()
        } label: {
            VStack(spacing: 8) {
                ZStack {
                    MarbleView(look: .design(design), size: 70,
                               roll: selected ? spin * 2 : 0, ring: selected ? .shooter : .none)
                        .saturation(unlocked ? 1 : 0)
                        .opacity(unlocked ? 1 : 0.45)
                        .blur(radius: unlocked ? 0 : 2.5)
                    if !unlocked {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(Palette.text.opacity(0.8))
                    }
                }
                Text(app.t(design.titleKey))
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Palette.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                if unlocked {
                    Text(selected ? app.t(.inUse) : " ")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(Palette.accentText)
                } else {
                    Text(app.t(PlayerProgress.unlockCondition(design)))
                        .font(.caption2)
                        .foregroundStyle(Palette.secondaryText)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 150, alignment: .top)
            .padding(.vertical, 12)
            .padding(.horizontal, 8)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Palette.surface))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(selected ? Palette.amber : Palette.surfaceStroke, lineWidth: selected ? 1.5 : 1))
        }
        .buttonStyle(PressableCardStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(app.t(design.titleKey))
        .accessibilityValue(unlocked ? (selected ? app.t(.inUse) : "") : app.t(PlayerProgress.unlockCondition(design)))
        .accessibilityHint(unlocked && !selected ? app.t(.tapToUse) : "")
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}

struct RecordsView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        let r = app.progress.records
        ScrollView {
            VStack(spacing: 12) {
                if r.hands == 0 && r.wins == 0 && r.losses == 0 {
                    VStack(spacing: 12) {
                        MarbleView(look: .design(.milk), size: 64)
                        Text(app.t(.emptyRecords))
                            .font(.headline)
                            .foregroundStyle(Palette.secondaryText)
                    }
                    .padding(.top, 60)
                } else {
                    HStack(spacing: 12) {
                        bigStat(app.t(.recWins), r.wins)
                        bigStat(app.t(.recLosses), r.losses)
                        bigStat(app.t(.recDayStreak), r.currentDayStreak(today: app.today))
                    }
                    VStack(spacing: 0) {
                        row(.recHands, r.hands)
                        row(.recDraws, r.draws)
                        row(.recOut, r.knockedOut)
                        row(.recHoles, r.holes)
                        row(.recBurnt, r.burnt)
                        row(.recBestStreak, r.bestWinStreak)
                        row(.recDaily, r.dailyWins)
                        row(.recKeeps, r.marblesWonForKeeps, last: true)
                    }
                    .card(padding: 0)
                }
            }
            .padding(16)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .background(Palette.chrome.ignoresSafeArea())
        .navigationTitle(app.t(.records))
        .navigationBarTitleDisplayMode(.large)
        .toolbarBackground(Palette.chrome, for: .navigationBar)
    }

    private func bigStat(_ title: String, _ value: Int) -> some View {
        VStack(spacing: 4) {
            Text("\(value)")
                .font(.system(size: 34, weight: .heavy))
                .monospacedDigit()
                .foregroundStyle(Palette.text)
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Palette.secondaryText)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, minHeight: 86)
        .card(padding: 10)
        .accessibilityElement(children: .combine)
    }

    private func row(_ key: L10n.Key, _ value: Int, last: Bool = false) -> some View {
        VStack(spacing: 0) {
            HStack {
                Text(app.t(key))
                    .foregroundStyle(Palette.text)
                Spacer()
                Text("\(value)")
                    .font(.body.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(Palette.accentText)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 50)
            if !last { Divider().overlay(Palette.surfaceStroke).padding(.leading, 16) }
        }
        .accessibilityElement(children: .combine)
    }
}
