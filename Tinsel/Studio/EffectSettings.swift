import SwiftUI
import TinselKit

/// A row for each of the chosen effect's settings.
struct EffectSettings: View {
    @Environment(Studio.self) private var studio

    var body: some View {
        ForEach(studio.effect.parameters) { parameter in
            switch parameter.kind {
            case .range(let min, let max, let step):
                RangeRow(label: parameter.label, range: min...max, step: step, value: number(parameter.key))
            case .color:
                ColorPicker(parameter.label, selection: color(parameter.key), supportsOpacity: false)
            case .choice(let choices):
                Picker(parameter.label, selection: text(parameter.key)) {
                    ForEach(choices, id: \.value) { Text($0.label).tag($0.value) }
                }
            case .code:
                CodeEditor(label: parameter.label, source: text(parameter.key))
            }
        }
    }

    private func number(_ key: String) -> Binding<Double> {
        Binding {
            if case .number(let number) = studio.options[key] { number } else { 0 }
        } set: {
            studio.options[key] = .number($0)
        }
    }

    private func text(_ key: String) -> Binding<String> {
        Binding {
            if case .text(let text) = studio.options[key] { text } else { "" }
        } set: {
            studio.options[key] = .text($0)
        }
    }

    private func color(_ key: String) -> Binding<Color> {
        let hex = text(key)
        return Binding {
            Color(hex: UInt32(hex.wrappedValue.dropFirst(), radix: 16) ?? 0)
        } set: {
            var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0
            UIColor($0).getRed(&red, green: &green, blue: &blue, alpha: nil)
            let byte = { (channel: CGFloat) in Int((min(1, max(0, channel)) * 255).rounded()) }
            hex.wrappedValue = String(format: "#%02x%02x%02x", byte(red), byte(green), byte(blue))
        }
    }
}

/// A slider that lands on each step, with the value it's at.
private struct RangeRow: View {
    let label: String
    let range: ClosedRange<Double>
    let step: Double
    @Binding var value: Double

    var body: some View {
        let shown = value.formatted(.number.precision(.fractionLength(0...2)))
        VStack(alignment: .leading, spacing: 4) {
            LabeledContent(label) {
                Text(shown).font(.body.monospacedDigit())
            }
            .accessibilityHidden(true)
            Slider(value: Binding { value } set: { value = (($0 - range.lowerBound) / step).rounded() * step + range.lowerBound }, in: range) {
                Text(label)
            }
            .accessibilityValue(Text(shown))
        }
        .padding(.vertical, 4)
    }
}

private struct CodeEditor: View {
    let label: String
    @Binding var source: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label)
            TextEditor(text: $source)
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(.white)
                .scrollContentBackground(.hidden)
                .padding(8)
                .frame(minHeight: 180)
                .background(Color.stage, in: .rect(cornerRadius: 10))
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .accessibilityLabel(label)
            Text("JavaScript that runs for every LED, every frame, and returns [r, g, b].")
                .font(.footnote)
                .foregroundStyle(Color.textSecondary)
        }
        .padding(.vertical, 4)
    }
}
