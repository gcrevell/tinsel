import Observation

/// The pattern being made in the Studio: the chosen effect, each effect's own options, and where it plays.
@Observable @MainActor
public final class Studio {
    public var target: Target?
    public var effectID = Effects.all[0].id
    public var seconds = 6
    public var fps = 15
    public var brightness = 1.0
    /// Whether the pattern plays on the lights as it changes.
    public var isLive = false
    private var optionsByEffect: [String: EffectOptions] = [:]
    private var chosenMovieName: String?
    @ObservationIgnored private var compiled: (key: RenderKey, renderer: Result<PatternRenderer, EffectError>)?

    public init() {}

    public var effect: Effect { Effects.named(effectID) ?? Effects.all[0] }

    /// The chosen effect's options, which it keeps while another effect is chosen.
    public var options: EffectOptions {
        get { effect.defaults.merging(optionsByEffect[effectID] ?? [:]) { $1 } }
        set { optionsByEffect[effectID] = newValue }
    }

    /// What the movie is called on the lights, which is the effect's name until it's given another.
    public var movieName: String {
        get { chosenMovieName ?? effect.name }
        set { chosenMovieName = newValue == effect.name ? nil : newValue }
    }

    public var frameCount: Int { seconds * fps }

    /// Draws the chosen effect across `points`, compiling it again only when something it draws changes.
    /// It fails if the effect doesn't compile, or can't draw its first frame.
    public func renderer(for points: [LEDPoint]) -> Result<PatternRenderer, EffectError> {
        let key = RenderKey(effectID: effectID, options: options, brightness: brightness, points: points)
        if let compiled, compiled.key == key { return compiled.renderer }
        let renderer = Result { () throws(EffectError) in
            let renderer = try PatternRenderer(effect: effect, options: key.options, brightness: brightness, points: points)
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
    var brightness: Double
    var points: [LEDPoint]
}
