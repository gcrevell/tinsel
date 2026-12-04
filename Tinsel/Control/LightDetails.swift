import SwiftUI
import TinselKit

/// Where a light is on the network, how many LEDs it has, whether they're mapped, and its group.
struct LightDetails: View {
    @Environment(AppModel.self) private var model
    let id: String

    var body: some View {
        if let light = model.library.light(id) {
            Section("Light") {
                LabeledContent("IP address", value: light.host)
                    .monospacedDigit()
                LabeledContent("LEDs", value: light.ledCount.formatted())
                if let layout = model.layouts[id] {
                    LabeledContent("3D layout", value: layout.isMapped ? "Mapped" : "Not mapped")
                }
                if let group = model.library.group(containing: id) {
                    LabeledContent("Group", value: group.name)
                }
            }
            .panelRow()
        }
    }
}
