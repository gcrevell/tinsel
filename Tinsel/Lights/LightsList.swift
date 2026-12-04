import SwiftUI
import TinselKit

struct LightsList: View {
    @Environment(AppModel.self) private var model
    @Binding var selection: Target?
    @State private var addingLight = false

    var body: some View {
        List(selection: $selection) {
            if !model.library.groups.isEmpty {
                Section("Groups") {
                    ForEach(model.library.groups) { row(.group($0.id)) }
                }
            }
            if !model.library.lights.isEmpty {
                Section("Lights") {
                    ForEach(model.library.lights) { row(.light($0.id)) }
                }
            }
        }
        .listStyle(.insetGrouped)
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
        .sheet(isPresented: $addingLight) { AddLightSheet() }
        .refreshable { await model.refresh() }
        .task(id: model.library.lights) { await model.loadLayouts() }
    }

    private func row(_ target: Target) -> some View {
        NavigationLink(value: target) { TargetRow(target: target) }
            .listRowBackground(selection == target ? Color.accentPrimary.opacity(0.15) : Color.surfacePanel)
    }
}
