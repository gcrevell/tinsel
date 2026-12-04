import Foundation
import Testing
import TinselKit

@Test(arguments: golden.renders.filter { $0.effect != "code" })
func builtInEffectsLoop(_ render: EffectGolden.Render) throws {
    let effect = try #require(Effects.named(render.effect))
    let renderer = try PatternRenderer(effect: effect, options: render.options, brightness: 1, points: goldenPoints)
    let start = try renderer.frame(at: 0), end = try renderer.frame(at: 1)
    #expect(zip(start, end).allSatisfy { abs(Int($0) - Int($1)) <= 1 })
}

@Test func missingOptionsUseTheDefaults() throws {
    let rainbow = try #require(Effects.named("rainbow"))
    let partial = try PatternRenderer(effect: rainbow, options: ["spread": .number(3)], brightness: 1, points: goldenPoints)
    var options = rainbow.defaults
    options["spread"] = .number(3)
    let full = try PatternRenderer(effect: rainbow, options: options, brightness: 1, points: goldenPoints)
    #expect(try partial.frame(at: 0.3) == full.frame(at: 0.3))
}

@Test func movieIsFramesOneAfterAnother() throws {
    let renderer = try PatternRenderer(effect: #require(Effects.named("rainbow")), options: [:], brightness: 1, points: goldenPoints)
    let frames = try [0, 1.0 / 3, 2.0 / 3].flatMap { try renderer.frame(at: $0) }
    #expect(try renderer.movie(frameCount: 3) == frames)
    #expect(frames.count == goldenPoints.count * 9)
}

@Test func hsvMatchesTheWebApp() {
    #expect(hsv(0, 1, 1) == (255, 0, 0))
    #expect(hsv(0.5, 1, 1) == (0, 255, 255))
    #expect(hsv(-0.25, 0.5, 1) == (191.25, 127.5, 255))
    #expect(hsv(.nan, 1, 1).0.isNaN)
}

@Test func valuesEncodeAsPlainNumbersAndStrings() throws {
    let options: EffectOptions = ["width": .number(0.25), "color": .text("#ff2a6d")]
    let json = try JSONEncoder().encode(options)
    #expect(try JSONSerialization.jsonObject(with: json) as? NSDictionary == ["width": 0.25, "color": "#ff2a6d"])
    #expect(try JSONDecoder().decode(EffectOptions.self, from: json) == options)
}
