import SwiftUI
import TinselKit

/// The lights in a group, where each one is, and whether it answered.
struct GroupMembers: View {
    @Environment(AppModel.self) private var model
    let id: UUID

    var body: some View {
        Section {
            ForEach(model.members(of: .group(id))) { light in
                LabeledContent {
                    switch model.reach[light.id] {
                    case .online: StatusPill(text: "Online")
                    case .offline: StatusPill(text: "Offline", tint: .stateWarning)
                    case nil: EmptyView()
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(light.name)
                        Text("\(light.host) · \(light.ledCount.formatted()) LEDs")
                            .font(.footnote.monospacedDigit())
                            .foregroundStyle(Color.textSecondary)
                    }
                }
            }
        } header: {
            Text("Lights in This Group")
        } footer: {
            Text("Everything you change here goes to all of these lights.")
        }
        .panelRow()
    }
}
