import SwiftUI
import TinselKit

/// Every group and light, and whether each knows where its LEDs are.
struct MapList: View {
    @Environment(AppModel.self) private var model
    @State private var setup: Target?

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
                                Text("Tinsel flashes the LEDs in colors and finds each one with the camera, so patterns follow the real shape of your tree.")
                                    .font(.subheadline)
                                    .foregroundStyle(Color.textSecondary)
                            }
                        }
                        .padding(.vertical, 6)
                    }
                    .panelRow()
                    if !model.library.groups.isEmpty {
                        Section("Groups") {
                            ForEach(model.library.groups) { MapRow(target: .group($0.id)) { setup = $0 } }
                        }
                        .panelRow()
                    }
                    Section {
                        ForEach(model.library.lights) { MapRow(target: .light($0.id)) { setup = $0 } }
                    } header: {
                        Text("Lights")
                    } footer: {
                        Text("A light in a group is mapped with the rest of its group.")
                    }
                    .panelRow()
                }
                .themedListBackground()
                .task { await model.loadLayouts() }
                .sheet(item: $setup) { MapSetupSheet(target: $0) }
            }
        }
        .background(Color.surfacePage)
        .navigationTitle("Map")
    }
}

struct MapRow: View {
    @Environment(AppModel.self) private var model
    let target: Target
    let open: (Target) -> Void

    var body: some View {
        let state = model.state(of: target)
        let offline = if case .offline = state { true } else { false }
        Button { open(target) } label: {
            label(state)
        }
        .buttonStyle(.plain)
        .disabled(offline || group != nil)
        .opacity(group == nil ? 1 : 0.6)
    }

    private func label(_ state: TargetState) -> some View {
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
            if group == nil {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.textMuted)
            }
        }
        .padding(.vertical, 2)
        .contentShape(.rect)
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
        } else if let mapped = model.mapState(of: target) {
            switch mapped {
            case .inDepth: StatusPill(text: "Mapped in 3D")
            case .flat: StatusPill(text: "Mapped flat", tint: .stateInfo)
            case .unmapped: StatusPill(text: "Not mapped", tint: .textMuted, dot: false)
            }
        }
    }
}
