import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var model = app
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    section(app.t(.language)) {
                        AmberSegmented(options: [(Language.pt, L10n.text(.portuguese, .pt)), (Language.en, L10n.text(.english, .en))],
                                       selection: $model.settings.language)
                            .accessibilityElement(children: .contain)
                            .accessibilityLabel(app.t(.language))
                    }
                    section(app.t(.appearance)) {
                        AmberSegmented(options: [(Appearance.dark, app.t(.dark)), (.light, app.t(.light)), (.system, app.t(.system))],
                                       selection: $model.settings.appearance)
                            .accessibilityElement(children: .contain)
                            .accessibilityLabel(app.t(.appearance))
                    }
                    section(app.t(.game)) {
                        VStack(spacing: 0) {
                            toggleRow(app.t(.sound), icon: "speaker.wave.2.fill", isOn: $model.settings.sound)
                            Divider().overlay(Palette.surfaceStroke)
                            toggleRow(app.t(.haptics), icon: "iphone.radiowaves.left.and.right", isOn: $model.settings.haptics)
                            Divider().overlay(Palette.surfaceStroke)
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Label(app.t(.sensitivity), systemImage: "hand.point.up.left.fill")
                                        .foregroundStyle(Palette.text)
                                    Spacer()
                                    Text(String(format: app.lang == .pt ? "×%.2f" : "×%.2f", app.settings.sensitivity)
                                            .replacingOccurrences(of: ".", with: app.lang == .pt ? "," : "."))
                                        .monospacedDigit()
                                        .foregroundStyle(Palette.accentText)
                                }
                                Slider(value: $model.settings.sensitivity, in: 0.75...1.25, step: 0.05)
                                    .tint(Palette.amber)
                                    .accessibilityLabel(app.t(.sensitivity))
                            }
                            .padding(.vertical, 12)
                            Divider().overlay(Palette.surfaceStroke)
                            labeled(app.t(.aim), icon: "scope") {
                                AmberSegmented(options: [(AimLength.short, app.t(.aimShort)), (.long, app.t(.aimLong))],
                                               selection: $model.settings.aim)
                                    .frame(maxWidth: 220)
                            }
                            Divider().overlay(Palette.surfaceStroke)
                            labeled(app.t(.hand), icon: "hand.raised.fill") {
                                AmberSegmented(options: [(Handedness.right, app.t(.right)), (.left, app.t(.left))],
                                               selection: $model.settings.hand)
                                    .frame(maxWidth: 220)
                            }
                        }
                        .padding(.horizontal, 14)
                        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Palette.surface))
                        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Palette.surfaceStroke, lineWidth: 1))
                    }
                    VStack(spacing: 6) {
                        Label(app.t(.privacy), systemImage: "lock.shield.fill")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Palette.secondaryText)
                        Link(app.t(.privacyPolicy), destination: URL(string: L10n.privacyURL)!)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Palette.accentText)
                    }
                    .padding(.top, 4)

                    VStack(spacing: 6) {
                        Wordmark(size: 26)
                        Text(L10n.developedBy)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Palette.text)
                        Link(L10n.website, destination: URL(string: L10n.website)!)
                            .font(.footnote)
                            .foregroundStyle(Palette.accentText)
                        Link(L10n.github, destination: URL(string: L10n.github)!)
                            .font(.footnote)
                            .foregroundStyle(Palette.accentText)
                        Text("\(app.t(.version)) \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.0")")
                            .font(.caption2)
                            .foregroundStyle(Palette.secondaryText)
                            .padding(.top, 2)
                    }
                    .padding(.vertical, 14)
                }
                .padding(18)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            .background(Palette.chrome.ignoresSafeArea())
            .navigationTitle(app.t(.settings))
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Palette.chrome, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(app.t(.close)) { dismiss() }
                        .accessibilityIdentifier("closeSettings")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Palette.accentText)
                }
            }
        }
        .tint(Palette.amber)
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title.uppercased())
                .font(.caption.weight(.bold))
                .foregroundStyle(Palette.secondaryText)
                .padding(.leading, 4)
            content()
        }
    }

    private func toggleRow(_ title: String, icon: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            Label(title, systemImage: icon)
                .foregroundStyle(Palette.text)
        }
        .tint(Palette.amber)
        .frame(minHeight: 52)
    }

    private func labeled<Content: View>(_ title: String, icon: String, @ViewBuilder content: () -> Content) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack {
                Label(title, systemImage: icon).foregroundStyle(Palette.text)
                Spacer()
                content()
            }
            VStack(alignment: .leading, spacing: 8) {
                Label(title, systemImage: icon).foregroundStyle(Palette.text)
                content()
            }
        }
        .padding(.vertical, 10)
    }
}
