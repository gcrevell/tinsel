typealias FrameRenderer = (_ t: Double) throws(EffectError) -> [UInt8]

/// Renders one pattern across a fixed set of points. Not thread-safe; make one per thread/task.
public final class PatternRenderer {
    private let render: FrameRenderer

    /// Options missing a key use the parameter's default.
    public init(effect: Effect, options: EffectOptions, brightness: Double, points: [LEDPoint]) throws(EffectError) {
        let inputs = EffectInputs(values: effect.defaults.merging(options) { $1 })
        render = try effect.compile(inputs, points, brightness)
    }

    /// RGB bytes for every point in order (points.count * 3), at loop phase t.
    public func frame(at t: Double) throws(EffectError) -> [UInt8] {
        try render(t)
    }

    /// frameCount frames at t = f / frameCount, concatenated (the movie format: frame after frame, 3 bytes per LED).
    public func movie(frameCount: Int) throws(EffectError) -> [UInt8] {
        var bytes: [UInt8] = []
        for frame in 0..<max(0, frameCount) {
            bytes += try render(Double(frame) / Double(frameCount))
        }
        return bytes
    }
}

extension Effect {
    static func builtIn(
        id: String, name: String, parameters: [EffectParameter],
        color: @escaping @Sendable (EffectInputs) -> (LEDPoint, _ t: Double) -> Shade
    ) -> Effect {
        Effect(id: id, name: name, parameters: parameters) { inputs, points, brightness in
            let color = color(inputs)
            return { t in
                var bytes = [UInt8](repeating: 0, count: points.count * 3)
                for (i, point) in points.enumerated() {
                    let (r, g, b) = color(point, t)
                    (bytes[i * 3], bytes[i * 3 + 1], bytes[i * 3 + 2]) = (byte(r * brightness), byte(g * brightness), byte(b * brightness))
                }
                return bytes
            }
        }
    }
}

private func byte(_ value: Double) -> UInt8 {
    value.isFinite ? UInt8(min(255, max(0, value)).rounded()) : 0
}
