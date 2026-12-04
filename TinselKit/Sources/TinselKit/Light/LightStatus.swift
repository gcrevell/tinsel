/// How a light is set right now.
public struct LightStatus: Sendable, Equatable {
    public var mode: ModeState
    public var brightness: Int
    public var color: RGB
}

extension Light {
    public func status() async throws -> LightStatus {
        async let mode = mode()
        async let brightness = brightness()
        async let color = color()
        return try await LightStatus(mode: mode, brightness: brightness, color: color)
    }
}
