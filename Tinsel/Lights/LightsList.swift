import SwiftUI
import TinselKit

struct LightsList: View {
    @Environment(AppModel.self) private var model
    @State private var addingLight = false

    var body: some View {
        List {
            if !model.library.groups.isEmpty {
                Section("Groups") {
                    ForEach(model.library.groups) { row(.group($0.id)) }
                }
                .panelRow()
            }
            if !model.library.lights.isEmpty {
                Section("Lights") {
                    ForEach(model.library.lights) { row(.light($0.id)) }
                }
                .panelRow()
            }
        }
        .themedListBackground()
        .overlay {
            if model.library.lights.isEmpty {
                ContentUnavailableView {
                    Label("No Lights Yet", systemImage: "lightbulb.2")
                } description: {
                    Text("Add a light by its IP address, which the Twinkly app shows under the light's settings.")
                } actions: {
                    Button("Add Light") { addingLight = true }
                        .buttonStyle(.glassProminent)
                }
            }
        }
        .navigationTitle("Lights")
        .toolbar {
            Button("Add Light", systemImage: "plus") { addingLight = true }
        }
        .navigationDestination(for: Target.self) { ControlView(target: $0) }
        .sheet(isPresented: $addingLight) { AddLightSheet() }
        .refreshable { await model.refresh() }
        .task(id: model.library.lights) { await model.loadLayouts() }
    }

    private func row(_ target: Target) -> some View {
        NavigationLink(value: target) { TargetRow(target: target) }
    }
}
