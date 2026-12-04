import SwiftUI
import TinselKit

/// Swiping a row offers to remove its light or delete its group, once that's confirmed.
struct RemoveSwipe: ViewModifier {
    @Environment(AppModel.self) private var model
    let target: Target
    @State private var confirming = false

    func body(content: Content) -> some View {
        let verb = if case .group = target { "Delete" } else { "Remove" }
        content
            // Not `.destructive`, which hides the row before it's confirmed.
            .swipeActions {
                Button(verb, systemImage: "trash") { confirming = true }
                    .tint(.stateError)
            }
            .confirmationDialog("\(verb) \(model.name(of: target))?", isPresented: $confirming, titleVisibility: .visible) {
                Button("\(verb) \(noun)", role: .destructive, action: remove)
            } message: {
                Text(message)
            }
    }

    private var noun: String {
        if case .group = target { "Group" } else { "Light" }
    }

    private var message: String {
        switch target {
        case .group:
            return "Its lights stay in Tinsel."
        case .light(let id):
            let leaving = model.library.group(containing: id).map { group in
                group.lightIDs.count > 2
                    ? "It also leaves \(group.name). "
                    : "\(group.name) is deleted too, since only one of its lights would be left. "
            } ?? ""
            return leaving + "The light keeps playing. To control it again, add it by its IP address."
        }
    }

    private func remove() {
        switch target {
        case .light(let id): model.removeLight(id)
        case .group(let id): model.removeGroup(id)
        }
    }
}
