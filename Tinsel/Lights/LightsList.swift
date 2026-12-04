import SwiftUI
import TinselKit

struct LightsList: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        List {
            if !model.library.groups.isEmpty {
                Section("Groups") {
                    ForEach(model.library.groups) { TargetRow(target: .group($0.id)) }
                }
                .panelRow()
            }
            if !model.library.lights.isEmpty {
                Section("Lights") {
                    ForEach(model.library.lights) { TargetRow(target: .light($0.id)) }
                }
                .panelRow()
            }
        }
        .themedListBackground()
        .overlay {
            if model.library.lights.isEmpty {
                ContentUnavailableView(
                    "No Lights Yet", systemImage: "lightbulb.2",
                    description: Text("Add a light by its IP address, which the Twinkly app shows under the light's settings."))
            }
        }
        .navigationTitle("Lights")
        .refreshable { await model.refresh() }
        .task(id: model.library.lights) { await model.loadLayouts() }
    }
}
