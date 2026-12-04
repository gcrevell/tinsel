import SwiftUI
import TinselKit

/// Shows one of a few colors, or any from the picker, on every LED, ringing the swatch the lights are showing.
struct ColorRow: View {
    @Environment(AppModel.self) private var model
    let target: Target
    @State private var pickerColor = RGB.warmWhite.color
    @State private var picked: RGB?
    @State private var choosing: RGB?
    @State private var sending: Task<Void, Never>?
    @State private var taps = 0

    static let presets: [(name: String, rgb: RGB)] = [
        ("Warm white", .warmWhite),
        ("Cool white", RGB(red: 0xEE, green: 0xF2, blue: 0xFF)),
        ("Red", RGB(red: 0xE0, green: 0x10, blue: 0x2F)),
        ("Orange", RGB(red: 0xFF, green: 0x6A, blue: 0x10)),
        ("Green", RGB(red: 0x12, green: 0xC2, blue: 0x5A)),
        ("Blue", RGB(red: 0x2D, green: 0x6B, blue: 0xFF)),
        ("Purple", RGB(red: 0xAE, green: 0x50, blue: 0xFE)),
    ]

    var body: some View {
        let state = model.state(of: target)
        let shown = picked ?? choosing ?? state.color
        HStack(spacing: 0) {
            ForEach(Self.presets, id: \.name) { name, rgb in
                Button { choose(rgb) } label: {
                    Circle()
                        .fill(rgb.color)
                        .frame(width: 30, height: 30)
                        .overlay(Circle().strokeBorder(.black.opacity(0.12)))
                        .padding(4.5)
                        .overlay {
                            if shown == rgb { Circle().strokeBorder(Color.accentPrimary, lineWidth: 2.5) }
                        }
                        .frame(maxWidth: .infinity)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(name)
                .accessibilityAddTraits(shown == rgb ? .isSelected : [])
            }
            ColorPicker("Custom color", selection: $pickerColor, supportsOpacity: false)
                .labelsHidden()
                .frame(maxWidth: .infinity)
        }
        .padding(.vertical, 6)
        .disabled(!state.canTurnOnOrOff)
        .opacity(state.canTurnOnOrOff ? 1 : 0.4)
        .onChange(of: shown, initial: true) {
            if let shown, RGB(pickerColor) != shown { pickerColor = shown.color }
        }
        .onChange(of: pickerColor) {
            if RGB(pickerColor) != shown { picked = RGB(pickerColor) }
        }
        .task(id: picked) {
            guard let picked, (try? await Task.sleep(for: .milliseconds(300))) != nil else { return }
            choose(picked)
        }
    }

    /// Sends a color once the one before has been shown, skipping any tapped since, so the lights end up on the last one.
    private func choose(_ rgb: RGB) {
        picked = nil
        choosing = rgb
        taps += 1
        let previous = sending, tap = taps
        sending = Task {
            await previous?.value
            guard taps == tap else { return }
            await model.setColor(target, to: rgb)
            if taps == tap { choosing = nil }
        }
    }
}
