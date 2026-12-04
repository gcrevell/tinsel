/// How a light is set right now.
public struct LightStatus: Sendable, Equatable {
    public var mode: ModeState
    public var brightness: Int
    public var color: RGB
    /// The effect that's playing, in effect mode, or nil if the light didn't say.
    public var effectID: Int?
}

extension Light {
    /// Reads which effect is playing only in effect mode, and leaves it out rather than failing if the light won't say.
    public func status() async throws -> LightStatus {
        async let mode = mode()
        async let brightness = brightness()
        async let color = color()
        var status = try await LightStatus(mode: mode, brightness: brightness, color: color)
        if status.mode.mode == .effect { status.effectID = try? await currentEffect() }
        return status
    }
}
