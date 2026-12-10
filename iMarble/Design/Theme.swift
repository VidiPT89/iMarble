import SwiftUI
import UIKit

/// iVidi.dev identity: burnt orange, amber and near-black.
enum Palette {
    static let ink = Color(hex: 0x0A0A0F)
    static let amber = Color(hex: 0xF59E0B)
    static let amberDeep = Color(hex: 0xD97706)
    static let amberLight = Color(hex: 0xFBBF24)
    static let paper = Color(hex: 0xF6F1E7)

    /// Chrome background: ink in dark, paper in light.
    static let chrome = Color(dynamic: UIColor(hex: 0x0A0A0F), light: UIColor(hex: 0xF6F1E7))
    /// Raised surfaces on the chrome.
    static let surface = Color(dynamic: UIColor(hex: 0x17171F), light: UIColor(hex: 0xFFFCF5))
    static let surfaceStroke = Color(dynamic: UIColor(white: 1, alpha: 0.08), light: UIColor(white: 0, alpha: 0.08))
    static let text = Color(dynamic: UIColor(hex: 0xF6F1E7), light: UIColor(hex: 0x0A0A0F))
    static let secondaryText = Color(dynamic: UIColor(hex: 0xF6F1E7).withAlphaComponent(0.62),
                                     light: UIColor(hex: 0x0A0A0F).withAlphaComponent(0.6))
    /// Amber readable on both backgrounds.
    static let accentText = Color(dynamic: UIColor(hex: 0xFBBF24), light: UIColor(hex: 0xB45309))
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }

    init(dynamic dark: UIColor, light: UIColor) {
        self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? dark : light })
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: 1)
    }
}

extension Appearance {
    var colorScheme: ColorScheme? {
        switch self {
        case .dark: return .dark
        case .light: return .light
        case .system: return nil
        }
    }
}

// MARK: - Motion

enum Motion {
    /// Surface springs: response about 0.38, damping 0.78.
    static let surface = Animation.spring(response: 0.38, dampingFraction: 0.78)
    /// Buttons are drier.
    static let button = Animation.spring(response: 0.22, dampingFraction: 0.8)
}

// MARK: - Buttons

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled
    var tall = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.headline, design: .default).weight(.bold))
            .foregroundStyle(Palette.ink)
            .frame(maxWidth: .infinity, minHeight: tall ? 58 : 50)
            .padding(.horizontal, 16)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(LinearGradient(colors: [Palette.amberLight, Palette.amber],
                                         startPoint: .top, endPoint: .bottom))
                    .shadow(color: Palette.amberDeep.opacity(0.45), radius: configuration.isPressed ? 2 : 10, y: configuration.isPressed ? 1 : 5)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.35), lineWidth: 1)
                    .blendMode(.overlay)
            )
            .opacity(isEnabled ? (reduceMotion && configuration.isPressed ? 0.75 : 1) : 0.45)
            .scaleEffect(!reduceMotion && configuration.isPressed ? 0.97 : 1)
            .animation(Motion.button, value: configuration.isPressed)
            .contentShape(Rectangle())
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.subheadline, design: .default).weight(.semibold))
            .foregroundStyle(Palette.text)
            .frame(maxWidth: .infinity, minHeight: 48)
            .padding(.horizontal, 12)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Palette.amber.opacity(configuration.isPressed ? 0.14 : 0.0))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Palette.amber.opacity(0.85), lineWidth: 1.5)
            )
            .opacity(isEnabled ? (reduceMotion && configuration.isPressed ? 0.7 : 1) : 0.4)
            .scaleEffect(!reduceMotion && configuration.isPressed ? 0.97 : 1)
            .animation(Motion.button, value: configuration.isPressed)
            .contentShape(Rectangle())
    }
}

/// Small round icon button on the chrome.
struct IconButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(Palette.text)
            .frame(width: 44, height: 44)
            .background(Circle().fill(Palette.surface))
            .overlay(Circle().strokeBorder(Palette.surfaceStroke, lineWidth: 1))
            .scaleEffect(!reduceMotion && configuration.isPressed ? 0.94 : 1)
            .opacity(reduceMotion && configuration.isPressed ? 0.7 : 1)
            .animation(Motion.button, value: configuration.isPressed)
    }
}

// MARK: - Surfaces

struct CardBackground: ViewModifier {
    var padding: CGFloat = 16

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Palette.surface)
                    .shadow(color: .black.opacity(0.12), radius: 12, y: 6)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(Palette.surfaceStroke, lineWidth: 1)
            )
    }
}

extension View {
    func card(padding: CGFloat = 16) -> some View { modifier(CardBackground(padding: padding)) }
}

/// The title wordmark: system font, tight tracking.
struct Wordmark: View {
    var size: CGFloat = 52
    var color: Color = Palette.text

    var body: some View {
        (Text("i").foregroundStyle(Palette.amber) + Text("Marble").foregroundStyle(color))
            .font(.system(size: size, weight: .heavy, design: .default))
            .tracking(-size * 0.045)
            .accessibilityLabel("iMarble")
    }
}

/// A segmented chooser with an amber thumb that slides between choices.
struct AmberSegmented<Value: Hashable>: View {
    let options: [(Value, String)]
    @Binding var selection: Value
    var onChange: ((Value) -> Void)?
    @Namespace private var thumb
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 4) {
            ForEach(options, id: \.0) { option in
                let selected = option.0 == selection
                Button {
                    guard option.0 != selection else { return }
                    SoundEngine.shared.play(.tick)
                    if reduceMotion { selection = option.0 } else {
                        withAnimation(Motion.button) { selection = option.0 }
                    }
                    onChange?(option.0)
                } label: {
                    Text(option.1)
                        .font(.system(.subheadline, design: .default).weight(selected ? .bold : .semibold))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .foregroundStyle(selected ? Palette.ink : Palette.text)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background {
                            if selected {
                                Capsule().fill(Palette.amber)
                                    .matchedGeometryEffect(id: "thumb", in: thumb)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Capsule().fill(Palette.surface))
        .overlay(Capsule().strokeBorder(Palette.surfaceStroke, lineWidth: 1))
    }
}
