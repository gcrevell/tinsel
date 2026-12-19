import SwiftUI
import UIKit

/// The Satellite Nebula theme's colors, each for the role its name says.
extension Color {
    static let surfacePage = Color(dark: 0x1C1C1F, light: 0xF2F2F4)
    static let surfacePanel = Color(dark: 0x252529, light: 0xFFFFFF)
    static let surfaceRaised = Color(dark: 0x2E2E33, light: 0xE9E9ED)
    static let borderDefault = Color(dark: 0x3A3A41, light: 0xD9D8DF)
    static let textPrimary = Color(dark: 0xEEEDF9, light: 0x1A1824)
    static let textSecondary = Color(dark: 0xBAB8CC, light: 0x4A4759)
    static let textMuted = Color(dark: 0x8E87B0, light: 0x6B6880)
    static let onAccent = Color(hex: 0xEEEDF9)
    static let accentPrimary = Color(dark: 0xAE50FE, light: 0x7209B7)
    static let accentDeep = Color(hex: 0x7209B7)
    static let accentSecondary = Color(dark: 0xFF580C, light: 0xB53C07)
    static let stateError = Color(dark: 0xFF525A, light: 0xC62839)
    static let stateSuccess = Color(dark: 0x00DD8B, light: 0x1B7A36)
    static let stateWarning = Color(dark: 0xFCB100, light: 0x8F4F00)
    static let stateInfo = Color(dark: 0x86B1FF, light: 0x2A5FC4)
    static let synAmber = Color(dark: 0xFFCB36, light: 0x776800)
    static let synCyan = Color(dark: 0x00DDF4, light: 0x00709C)
    static let synMagenta = Color(dark: 0xFF59E4, light: 0xA0259A)
    static let synLime = Color(dark: 0xC3FF90, light: 0x4F7300)

    /// Behind the LEDs in a 3D preview, which stays dark so they glow in light mode too.
    static let stage = Color(hex: 0x08080B)

    init(hex: UInt32) {
        self.init(uiColor: UIColor(hex: hex))
    }

    init(dark: UInt32, light: UInt32) {
        self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

struct IconTile: View {
    let systemImage: String
    var tint: Color = .accentPrimary

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: 30, height: 30)
            .background(tint.opacity(0.18), in: .rect(cornerRadius: 8))
    }
}

struct StatusPill: View {
    let text: String
    var tint: Color = .stateSuccess
    var dot = true

    var body: some View {
        HStack(spacing: 5) {
            if dot {
                Circle().fill(tint).frame(width: 6, height: 6)
            }
            Text(text)
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(tint)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(tint.opacity(0.15), in: .capsule)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(isEnabled ? Color.onAccent : Color.textMuted)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(
                isEnabled ? (configuration.isPressed ? Color(hex: 0xAE50FE) : .accentDeep) : .surfaceRaised,
                in: .capsule)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(Color.accentPrimary)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(Color.surfaceRaised.opacity(configuration.isPressed ? 0.6 : 1), in: .capsule)
    }
}

extension View {
    func panelRow() -> some View {
        listRowBackground(Color.surfacePanel)
    }

    func themedListBackground() -> some View {
        scrollContentBackground(.hidden).background(Color.surfacePage)
    }
}
