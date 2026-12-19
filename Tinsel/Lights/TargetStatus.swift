import SwiftUI
import TinselKit

struct StatusLine: View {
    let state: TargetState

    var body: some View {
        Group {
            switch state {
            case .unknown:
                Text("Checking…").foregroundStyle(Color.textMuted)
            case .offline:
                status("Offline", icon: "wifi.slash", tint: .stateWarning)
            case .off:
                Text("Off").foregroundStyle(Color.textMuted)
            case .on(let status):
                self.status(
                    "\(status.summary) · \(status.brightness)%", icon: status.mode.systemImage, tint: .accentPrimary,
                    iconColor: status.swatch)
            }
        }
        .font(.footnote.weight(.medium))
    }

    private func status(_ text: String, icon: String, tint: Color, iconColor: Color? = nil) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon).font(.caption).foregroundStyle(iconColor ?? tint)
            Text(text).foregroundStyle(tint)
        }
    }
}

/// The target's LEDs, lit the color it's showing, or warm white for anything else.
struct TargetThumbnail: View {
    @Environment(AppModel.self) private var model
    let target: Target
    let state: TargetState

    var body: some View {
        let points = model.points(for: target) ?? []
        PointCloud(
            points: points, colors: state.glow(count: points.count),
            camera: StageCamera(yaw: -0.62, pitch: 0.12), showsGrid: false, radius: 1, dotScale: 0.3)
            .opacity(state.isOn ? 1 : 0.3)
            .clipShape(.rect(cornerRadius: 11))
            .overlay { RoundedRectangle(cornerRadius: 11).strokeBorder(.white.opacity(0.08)) }
            .accessibilityHidden(true)
    }
}

extension TargetState {
    /// Each LED lit the color the target's showing, or warm white for anything else, dimmed with its brightness.
    func glow(count: Int) -> [UInt8] {
        Array(repeating: glow, count: count).flatMap { $0 }
    }

    private var glow: [UInt8] {
        guard case .on(let status) = self else { return [90, 90, 100] }
        let rgb = color ?? .warmWhite
        let level = 0.35 + 0.65 * Double(status.brightness) / 100
        return [rgb.red, rgb.green, rgb.blue].map { UInt8(Double(min(max($0, 0), 255)) * level) }
    }

    /// The color every LED's showing, or nil while the target's off or playing something else.
    var color: RGB? {
        if case .on(let status) = self, status.mode.mode == .color { status.color } else { nil }
    }

    /// The built-in effect that's playing, or nil while the target's off or playing something else.
    var effectID: Int? {
        if case .on(let status) = self, status.mode.mode == .effect { status.effectID } else { nil }
    }

    /// The stored movie that's playing, or nil while the target's off or playing something else.
    var movieName: String? {
        if case .on(let status) = self, status.mode.mode == .movie { status.mode.movieName } else { nil }
    }
}

extension RGB {
    var color: Color {
        Color(red: Double(red) / 255, green: Double(green) / 255, blue: Double(blue) / 255)
    }

    /// In sRGB from 0 to 255, clamping a color from a wider space like the picker's Display P3.
    init(_ color: Color) {
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0
        UIColor(color).getRed(&red, green: &green, blue: &blue, alpha: nil)
        let byte = { (value: CGFloat) in Int((min(max(value, 0), 1) * 255).rounded()) }
        self.init(red: byte(red), green: byte(green), blue: byte(blue))
    }
}

extension LightStatus {
    var swatch: Color? {
        mode.mode == .color ? color.color : nil
    }
}

extension ModeState {
    var systemImage: String {
        switch mode {
        case .color: "circle.fill"
        case .effect: "sparkles"
        case .realtime: "dot.radiowaves.left.and.right"
        default: "play.fill"
        }
    }
}
