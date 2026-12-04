import SwiftUI
import TinselKit

/// Turns a light or group on and off, showing the new position straight away while the lights catch up.
struct PowerToggle<Label: View>: View {
    @Environment(AppModel.self) private var model
    let target: Target
    @ViewBuilder let label: Label
    @State private var turningOn: Bool?

    var body: some View {
        let state = model.state(of: target)
        Toggle(isOn: Binding {
            turningOn ?? state.isOn
        } set: { on in
            turningOn = on
            Task {
                await model.setPower(target, on: on)
                turningOn = nil
            }
        }) {
            label
        }
        .disabled(!state.canTurnOnOrOff)
    }
}
