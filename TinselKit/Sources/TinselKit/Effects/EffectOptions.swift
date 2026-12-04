import Foundation

public enum EffectValue: Codable, Hashable, Sendable {
    case number(Double)
    case text(String)

    public init(from decoder: any Decoder) throws {
        let value = try decoder.singleValueContainer()
        self = try (try? value.decode(Double.self)).map(Self.number) ?? .text(value.decode(String.self))
    }

    public func encode(to encoder: any Encoder) throws {
        var value = encoder.singleValueContainer()
        switch self {
        case .number(let number): try value.encode(number)
        case .text(let text): try value.encode(text)
        }
    }
}

public typealias EffectOptions = [String: EffectValue]

public struct EffectParameter: Sendable, Identifiable {
    public enum Kind: Sendable {
        case range(min: Double, max: Double, step: Double)
        case color
        case choice([(value: String, label: String)])
        case code
    }

    public let key: String
    public let label: String
    public let kind: Kind
    public let defaultValue: EffectValue
    public var id: String { key }
}

extension EffectParameter {
    static func range(_ key: String, _ label: String, _ min: Double, _ max: Double, _ step: Double, _ value: Double) -> Self {
        Self(key: key, label: label, kind: .range(min: min, max: max, step: step), defaultValue: .number(value))
    }

    static func color(_ key: String, _ label: String, _ value: String) -> Self {
        Self(key: key, label: label, kind: .color, defaultValue: .text(value))
    }

    static func choice(_ key: String, _ label: String, _ choices: [(value: String, label: String)], _ value: String) -> Self {
        Self(key: key, label: label, kind: .choice(choices), defaultValue: .text(value))
    }
}

public struct EffectError: Error, LocalizedError, Equatable {
    public let message: String
    public var errorDescription: String? { message }

    public init(message: String) {
        self.message = message
    }
}
