import SwiftUI
import TinselKit

struct TargetRow: View {
    @Environment(AppModel.self) private var model
    let target: Target

    var body: some View {
        let state = model.state(of: target)
        HStack(spacing: 12) {
            TargetThumbnail(target: target, state: state)
                .frame(width: 48, height: 48)
            VStack(alignment: .leading, spacing: 2) {
                Text(model.name(of: target))
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.textPrimary)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(Color.textSecondary)
                StatusLine(state: state)
            }
            .lineLimit(1)
            Spacer(minLength: 8)
            PowerToggle(target: target) { Text(model.name(of: target)) }
                .labelsHidden()
        }
        .padding(.vertical, 4)
    }

    private var detail: String {
        let members = model.members(of: target)
        let leds = "\(members.reduce(0) { $0 + $1.ledCount }.formatted()) LEDs"
        switch target {
        case .group: return "\(members.count == 1 ? "1 light" : "\(members.count) lights") · \(leds)"
        case .light(let id): return model.library.group(containing: id).map { "\(leds) · \($0.name)" } ?? leds
        }
    }
}
