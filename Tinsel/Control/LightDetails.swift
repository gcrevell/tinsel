import SwiftUI
import TinselKit

/// A light's name, where it is on the network, how many LEDs it has, whether they're mapped, and its group.
struct LightDetails: View {
    @Environment(AppModel.self) private var model
    let id: String
    @State private var name = ""
    @FocusState private var isNaming: Bool

    var body: some View {
        if let light = model.library.light(id) {
            Section("Light") {
                LabeledContent("Name") {
                    TextField("Name", text: $name)
                        .multilineTextAlignment(.trailing)
                        .submitLabel(.done)
                        .focused($isNaming)
                }
                .task(id: light.name) { name = light.name }
                .onChange(of: isNaming) {
                    if !isNaming { rename(light) }
                }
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

    private func rename(_ light: SavedLight) {
        guard !name.trimmingCharacters(in: .whitespaces).isEmpty else {
            name = light.name
            return
        }
        Task {
            await model.renameLight(id, to: name)
            name = model.library.light(id)?.name ?? name
        }
    }
}
