import Observation

/// The pattern being made in the Studio: the chosen effect, each effect's own options, and where it plays.
@Observable @MainActor
public final class Studio {
    public var target: Target?
    public var effectID = Effects.all[0].id
    private var optionsByEffect: [String: EffectOptions] = [:]
    @ObservationIgnored private var compiled: (key: RenderKey, renderer: Result<PatternRenderer, EffectError>)?

    public init() {}

    public var effect: Effect { Effects.named(effectID) ?? Effects.all[0] }

    /// The chosen effect's options, which it keeps while another effect is chosen.
    public var options: EffectOptions {
        get { effect.defaults.merging(optionsByEffect[effectID] ?? [:]) { $1 } }
        set { optionsByEffect[effectID] = newValue }
    }

    /// Draws the chosen effect across `points`, compiling it again only when something it draws changes.
    /// It fails if the effect doesn't compile, or can't draw its first frame.
    public func renderer(for points: [LEDPoint]) -> Result<PatternRenderer, EffectError> {
        let key = RenderKey(effectID: effectID, options: options, points: points)
        if let compiled, compiled.key == key { return compiled.renderer }
        let renderer = Result { () throws(EffectError) in
            let renderer = try PatternRenderer(effect: effect, options: key.options, brightness: 1, points: points)
            _ = try renderer.frame(at: 0)
            return renderer
        }
        compiled = (key, renderer)
        return renderer
    }
}

private struct RenderKey: Equatable {
    var effectID: String
    var options: EffectOptions
    var points: [LEDPoint]
}
