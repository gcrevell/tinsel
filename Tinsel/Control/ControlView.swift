import SwiftUI
import TinselKit

/// What a light or group is showing, in 3D, and the controls for it.
struct ControlView: View {
    @Environment(AppModel.self) private var model
    let target: Target
    @State private var readLayouts = false
    @State private var editing: SavedGroup?

    var body: some View {
        let state = model.state(of: target)
        List {
            Section {
                stage(state)
                    .frame(height: 280)
                    .listRowInsets(EdgeInsets())
            }
            .listRowBackground(Color.stage)
            Section {
                PowerToggle(target: target) {
                    Label { Text("Power") } icon: { IconTile(systemImage: "power") }
                }
                BrightnessSlider(target: target)
            } header: {
                Text("Power & Brightness")
            } footer: {
                if case .offline(let reason) = state {
                    switch target {
                    case .light: Text("Tinsel can't reach this light. \(reason)")
                    case .group: Text("Tinsel can't reach all of this group's lights.\n\(reason)")
                    }
                }
            }
            .panelRow()
            Section {
                ColorRow(target: target)
            } header: {
                Text("Color")
            } footer: {
                Text("Every LED shows the same color.")
            }
            .panelRow()
            Section {
                EffectsRow(target: target)
            } header: {
                Text("Effects")
            } footer: {
                Text("Built into the lights.")
            }
            .panelRow()
        }
        .themedListBackground()
        .navigationTitle(model.name(of: target))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if case .group(let id) = target, let group = model.library.group(id) {
                Button("Edit Group", systemImage: "pencil") { editing = group }
            }
        }
        .sheet(item: $editing) { GroupEditor(group: $0) }
        .refreshable { await model.refresh(target) }
        .task {
            await model.refresh(target)
            await model.loadLayouts(target)
            readLayouts = true
        }
    }

    @ViewBuilder
    private func stage(_ state: TargetState) -> some View {
        if let points = model.points(for: target) {
            InteractiveStage(points: points, colors: state.isOn ? state.glow(count: points.count) : [])
                .overlay(alignment: .topLeading) {
                    StatusLine(state: state)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(.black.opacity(0.5), in: .capsule)
                        .padding(12)
                        .environment(\.colorScheme, .dark)
                }
        } else if case .offline = state {
            Image(systemName: "wifi.slash")
                .font(.largeTitle)
                .foregroundStyle(.white.opacity(0.3))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityLabel("Offline")
        } else if readLayouts {
            ContentUnavailableView(
                "No Layout", systemImage: "cube.transparent",
                description: Text("Tinsel couldn't read where the LEDs are, so it can't draw them."))
                .environment(\.colorScheme, .dark)
        } else {
            ProgressView()
                .tint(.white)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
