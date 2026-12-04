import SwiftUI
import TinselKit

/// Names a group and picks its lights, for a new group or one that's saved.
struct GroupEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let group: SavedGroup?
    @State private var name: String
    @State private var lightIDs: [String]
    @State private var problem: String?
    @State private var confirmingDelete = false

    init(group: SavedGroup?) {
        self.group = group
        _name = State(initialValue: group?.name ?? "")
        _lightIDs = State(initialValue: group?.lightIDs ?? [])
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    TextField("Group Name", text: $name)
                        .font(.title3.weight(.semibold))
                        .submitLabel(.done)
                }
                .panelRow()
                Section {
                    ForEach(model.library.lights, content: row)
                } header: {
                    Text("Lights")
                } footer: {
                    Text(summary)
                }
                .panelRow()
                if let problem {
                    Section {
                        Label(problem, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(Color.stateError)
                    }
                    .panelRow()
                }
                if let group {
                    Section {
                        Button("Delete Group", role: .destructive) { confirmingDelete = true }
                            .frame(maxWidth: .infinity)
                            .confirmationDialog("Delete \(group.name)?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                                Button("Delete Group", role: .destructive) {
                                    dismiss()
                                    model.removeGroup(group.id)
                                }
                            } message: {
                                Text("Its lights stay in Tinsel.")
                            }
                    } footer: {
                        Text("The lights stay. Only the group goes.")
                    }
                    .panelRow()
                }
            }
            .themedListBackground()
            .navigationTitle(group == nil ? "New Group" : "Edit Group")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", systemImage: "checkmark", action: save)
                        .buttonStyle(.glassProminent)
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || lightIDs.count < 2)
                }
            }
        }
        .tint(.accentPrimary)
    }

    private func row(_ light: SavedLight) -> some View {
        let isChosen = lightIDs.contains(light.id)
        return Button {
            if isChosen { lightIDs.removeAll { $0 == light.id } } else { lightIDs.append(light.id) }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: isChosen ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(isChosen ? Color.accentPrimary : Color.textMuted)
                TargetThumbnail(target: .light(light.id), state: model.state(of: .light(light.id)))
                    .frame(width: 40, height: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text(light.name)
                        .foregroundStyle(Color.textPrimary)
                    Text(detail(light))
                        .font(.subheadline)
                        .foregroundStyle(Color.textSecondary)
                }
                .lineLimit(1)
            }
            .contentShape(.rect)
        }
        .accessibilityLabel(light.name)
        .accessibilityValue(detail(light))
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    private func detail(_ light: SavedLight) -> String {
        let leds = "\(light.ledCount.formatted()) LEDs"
        guard let other = otherGroup(of: light.id) else { return leds }
        return "\(leds) · In \(other.name)"
    }

    private func otherGroup(of lightID: String) -> SavedGroup? {
        model.library.group(containing: lightID).flatMap { $0.id == group?.id ? nil : $0 }
    }

    /// What the group will be, and what saving it takes from other groups, since a light is in at most one.
    private var summary: String {
        let chosen = lightIDs.compactMap(model.library.light)
        guard chosen.count >= 2 else { return "Choose at least two lights to play together." }
        let leds = chosen.reduce(0) { $0 + $1.ledCount }
        var lines = ["\(chosen.count) lights · \(leds.formatted()) LEDs."]
        for other in model.library.groups where other.id != group?.id {
            let moving = chosen.filter { other.lightIDs.contains($0.id) }
            guard !moving.isEmpty else { continue }
            let line = switch other.lightIDs.count - moving.count {
            case 0: "\(other.name) is deleted, since all its lights move here."
            case 1: "\(other.name) is deleted, since only one of its lights would be left."
            default: "\(moving.map(\.name).formatted()) \(moving.count == 1 ? "leaves" : "leave") \(other.name)."
            }
            lines.append(line)
        }
        return lines.joined(separator: " ")
    }

    private func save() {
        var saved = group ?? SavedGroup(name: name, lightIDs: [])
        saved.name = name
        saved.setLights(lightIDs)
        do {
            try model.save(saved)
            dismiss()
        } catch {
            problem = error.localizedDescription
        }
    }
}
