import Foundation

/// A color or built-in effect to show on every LED.
public enum Choice: Equatable, Sendable {
    case color(RGB)
    case effect(Int)

    public var color: RGB? {
        if case .color(let rgb) = self { rgb } else { nil }
    }

    public var effectID: Int? {
        if case .effect(let id) = self { id } else { nil }
    }
}

extension AppModel {
    /// Sends `choice` once the one before it has gone, skipping any made in between, so a run of taps ends on the last.
    public func choose(_ choice: Choice, for target: Target) {
        choosing[target] = choice
        let previous = sending[target]
        let number = (previous?.number ?? 0) + 1
        sending[target] = (number, Task {
            await previous?.task.value
            guard sending[target]?.number == number else { return }
            switch choice {
            case .color(let rgb): await setColor(target, to: rgb)
            case .effect(let id): await perform(target) { try await $0.playEffect(id) }
            }
            if sending[target]?.number == number { choosing[target] = nil }
        })
    }
}
