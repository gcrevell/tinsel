import SwiftUI
import TinselKit

/// Every group and light, and whether each knows where its LEDs are in 3D.
struct MapList: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Group {
            if model.library.lights.isEmpty {
                ContentUnavailableView(
                    "No Lights Yet", systemImage: "cube.transparent",
                    description: Text("Add a light on the Lights tab to map it."))
            } else {
                List {
                    Section {
                        HStack(alignment: .top, spacing: 14) {
                            IconTile(systemImage: "camera.viewfinder")
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Map your lights in 3D").font(.headline)
                                Text("Tinsel lights each LED in turn and finds it with the camera, so patterns follow the real shape of your tree.")
                                    .font(.subheadline)
                                    .foregroundStyle(Color.textSecondary)
                            }
                        }
                        .padding(.vertical, 6)
                    }
                    .panelRow()
                    if !model.library.groups.isEmpty {
                        Section("Groups") {
                            ForEach(model.library.groups) { MapRow(target: .group($0.id)) }
                        }
                        .panelRow()
                    }
                    Section {
                        ForEach(model.library.lights) { MapRow(target: .light($0.id)) }
                    } header: {
                        Text("Lights")
                    } footer: {
                        Text("A light in a group is mapped with the rest of its group.")
                    }
                    .panelRow()
                }
                .themedListBackground()
                .task { await model.loadLayouts() }
            }
        }
        .background(Color.surfacePage)
        .navigationTitle("Map")
    }
}

struct MapRow: View {
    @Environment(AppModel.self) private var model
    let target: Target

    var body: some View {
        let state = model.state(of: target)
        HStack(spacing: 12) {
            TargetThumbnail(target: target, state: state)
                .frame(width: 48, height: 48)
            VStack(alignment: .leading, spacing: 3) {
                Text(model.name(of: target))
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.textPrimary)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(Color.textSecondary)
                pill(state).padding(.top, 2)
            }
            .lineLimit(1)
            Spacer(minLength: 8)
        }
        .padding(.vertical, 2)
        .opacity(group == nil ? 1 : 0.6)
        .accessibilityElement(children: .combine)
    }

    private var group: SavedGroup? {
        if case .light(let id) = target { model.library.group(containing: id) } else { nil }
    }

    private var detail: String {
        let members = model.members(of: target)
        let leds = "\(members.reduce(0) { $0 + $1.ledCount }.formatted()) LEDs"
        if case .group = target { return "\(members.count) lights · \(leds)" }
        return group.map { "\(leds) · mapped with \($0.name)" } ?? leds
    }

    @ViewBuilder private func pill(_ state: TargetState) -> some View {
        if case .offline = state {
            StatusPill(text: "Offline", tint: .stateWarning)
        } else if let mapped = model.isMapped(target) {
            if mapped {
                StatusPill(text: "Mapped in 3D")
            } else {
                StatusPill(text: "Not mapped", tint: .textMuted, dot: false)
            }
        }
    }
}
