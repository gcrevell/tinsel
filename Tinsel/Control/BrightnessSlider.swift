import SwiftUI
import TinselKit

/// Sets how bright a light or group is once the slider settles, and holds the new level while the lights catch up.
struct BrightnessSlider: View {
    @Environment(AppModel.self) private var model
    let target: Target
    @State private var level: Double?
    @State private var sending: Task<Void, Never>?

    var body: some View {
        let state = model.state(of: target)
        let brightness = model.brightness(of: target)
        let shown = level ?? Double(brightness ?? 0)
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label { Text("Brightness") } icon: { IconTile(systemImage: "sun.max.fill", tint: .synAmber) }
                    .accessibilityHidden(true)
                Spacer()
                if brightness != nil {
                    Text("\(Int(shown.rounded()))%")
                        .font(.body.monospacedDigit())
                        .foregroundStyle(Color.textSecondary)
                        .accessibilityHidden(true)
                }
            }
            Slider(value: Binding { shown } set: { level = $0 }, in: 0...100) {
                Text("Brightness")
            } minimumValueLabel: {
                Image(systemName: "sun.min").foregroundStyle(Color.textMuted).accessibilityHidden(true)
            } maximumValueLabel: {
                Image(systemName: "sun.max").foregroundStyle(Color.textMuted).accessibilityHidden(true)
            }
            .accessibilityValue(Text("\(Int(shown.rounded()))%"))
        }
        .padding(.vertical, 4)
        .disabled(!state.canTurnOnOrOff)
        .task(id: level) {
            guard let level, (try? await Task.sleep(for: .milliseconds(300))) != nil else { return }
            send(level)
        }
    }

    /// Sends each level once the one before has been set, so the lights end up at the last.
    private func send(_ value: Double) {
        let previous = sending
        sending = Task {
            await previous?.value
            await model.setBrightness(target, to: Int(value.rounded()))
            if level == value { level = nil }
        }
    }
}
