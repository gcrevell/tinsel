import Foundation

public struct Effect: Sendable, Identifiable {
    public let id: String
    public let name: String
    public let parameters: [EffectParameter]
    let compile: @Sendable (EffectInputs, [LEDPoint], _ brightness: Double) throws(EffectError) -> FrameRenderer

    public var defaults: EffectOptions {
        Dictionary(uniqueKeysWithValues: parameters.map { ($0.key, $0.defaultValue) })
    }
}

public enum Effects {
    public static let all: [Effect] = [.rainbow, .sweep, .spiral, .twinkle, .pulse, .gradient, .code]

    public static func named(_ id: String) -> Effect? {
        all.first { $0.id == id }
    }
}

struct EffectInputs {
    let values: EffectOptions

    func number(_ key: String) -> Double {
        if case .number(let number) = values[key] { number } else { .nan }
    }

    func text(_ key: String) -> String {
        if case .text(let text) = values[key] { text } else { "" }
    }

    func color(_ key: String) -> Shade { hexToRgb(text(key)) }

    func axis(_ key: String) -> @Sendable (LEDPoint) -> Double { axes[text(key)] ?? { _ in .nan } }
}
