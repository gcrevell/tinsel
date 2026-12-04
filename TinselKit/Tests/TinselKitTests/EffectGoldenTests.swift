import Foundation
import Testing
import TinselKit

struct EffectGolden: Decodable {
    struct Point: Decodable {
        let x, y, z, angle: Double
        let index: Int
    }

    struct Parameter: Decodable, Equatable {
        var key, label, type: String
        var min, max, step: Double?
        var options: [[String]]?
        var value: EffectValue
    }

    struct EffectInfo: Decodable {
        let id, name: String
        let params: [Parameter]
    }

    struct Render: Decodable, Sendable, CustomTestStringConvertible {
        let effect: String
        let options: EffectOptions
        let brightness: Double
        let frames: [String]
        var testDescription: String { "\(effect) at brightness \(brightness)" }
    }

    let times: [Double]
    let points: [Point]
    let effects: [EffectInfo]
    let renders: [Render]
}

let golden = try! JSONDecoder().decode(EffectGolden.self, from: Data(effectGoldenJSON.utf8))
let goldenPoints = golden.points.map { LEDPoint(x: $0.x, y: $0.y, z: $0.z, index: $0.index) }

extension EffectGolden.Parameter {
    init(_ parameter: EffectParameter) {
        key = parameter.key
        label = parameter.label
        value = parameter.defaultValue
        switch parameter.kind {
        case .range(let min, let max, let step): (type, self.min, self.max, self.step) = ("range", min, max, step)
        case .color: type = "color"
        case .choice(let choices): (type, options) = ("select", choices.map { [$0.value, $0.label] })
        case .code: type = "code"
        }
    }
}

@Test func effectsHaveTheWebAppsNamesAndParameters() {
    #expect(Effects.all.map(\.id) == golden.effects.map(\.id))
    for (effect, info) in zip(Effects.all, golden.effects) {
        #expect(effect.name == info.name)
        #expect(effect.parameters.map(EffectGolden.Parameter.init) == info.params)
        #expect(Effects.named(info.id)?.name == info.name)
    }
    #expect(Effects.named("sparkle") == nil)
}

@Test func anglesMatchTheWebApp() {
    // V8's atan2 and Apple's can differ in the last bit, which moves the angle by up to 2e-16.
    for (point, expected) in zip(goldenPoints, golden.points) {
        #expect(abs(point.angle - expected.angle) < 1e-15)
    }
}

@Test(arguments: golden.renders)
func rendersTheSameBytesAsTheWebApp(_ render: EffectGolden.Render) throws {
    let effect = try #require(Effects.named(render.effect))
    let renderer = try PatternRenderer(effect: effect, options: render.options, brightness: render.brightness, points: goldenPoints)
    for (t, frame) in zip(golden.times, render.frames) {
        let expected = stride(from: 0, to: frame.count, by: 2).map { UInt8(frame.dropFirst($0).prefix(2), radix: 16)! }
        let actual = try renderer.frame(at: t)
        let differences = zip(actual, expected).enumerated().filter { $0.element.0 != $0.element.1 }
            .map { "LED \($0.offset / 3) channel \($0.offset % 3): \($0.element.0), web app \($0.element.1)" }
        #expect(actual.count == expected.count)
        #expect(differences.isEmpty, "t = \(t)")
    }
}
