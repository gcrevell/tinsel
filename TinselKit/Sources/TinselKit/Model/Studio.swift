import Foundation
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
    /// Whether the stage plays the pattern, or holds one frame of it.
    public private(set) var isPlaying = true
    private var playStart = Date.now
    private var heldFrame = 0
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

    /// The frame the stage shows at `date`, looping through the movie while it plays.
    public func frame(at date: Date) -> Int {
        guard isPlaying else { return min(heldFrame, frameCount - 1) }
        return Int(max(0, date.timeIntervalSince(playStart)) * Double(fps)) % frameCount
    }

    /// Pauses on the frame showing at `date`, or plays on from the frame it's paused on.
    public func togglePlaying(at date: Date = .now) {
        if isPlaying {
            heldFrame = frame(at: date)
        } else {
            playStart = date.addingTimeInterval(-(Double(heldFrame) + 0.5) / Double(fps))
        }
        isPlaying.toggle()
    }

    /// Pauses on `frame`.
    public func scrub(to frame: Int) {
        heldFrame = min(max(0, frame), frameCount - 1)
        isPlaying = false
    }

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
