import Testing
import TinselKit

private func code(_ source: String? = nil, brightness: Double = 1) throws -> PatternRenderer {
    let options: EffectOptions = source.map { ["source": .text($0)] } ?? [:]
    return try PatternRenderer(effect: #require(Effects.named("code")), options: options, brightness: brightness, points: goldenPoints)
}

@Test func syntaxErrorThrowsWithAMessage() {
    let error = #expect(throws: EffectError.self) { try code("return [") }
    #expect(error?.message.isEmpty == false)
}

@Test func readsCurledQuotesAndJoinedDashesAsTyped() throws {
    let frame = try code("let i = 3; i—; return [i, ‘ab’.length, “abc”.length]").frame(at: 0)
    #expect(frame.prefix(3) == [2, 2, 3])
}

@Test func returningANumberThrows() throws {
    let renderer = try code("return 7")
    #expect(throws: EffectError(message: "The function has to return [r, g, b]")) { try renderer.frame(at: 0) }
}

@Test func exceptionsThrowWithTheirMessage() throws {
    #expect(throws: EffectError(message: "Too bright")) { try code("throw new Error('Too bright')").frame(at: 0) }
    #expect(throws: EffectError(message: "Nope")) { try code("throw 'Nope'").frame(at: 0) }
    let error = #expect(throws: EffectError.self) { try code("return [glow, 0, 0]").frame(at: 0) }
    #expect(error?.message.contains("glow") == true)
}

@Test func halfBrightnessHalvesValues() throws {
    let half = try code("return [200, 100, 50]", brightness: 0.5).frame(at: 0)
    #expect(half == Array([[UInt8]](repeating: [100, 50, 25], count: goldenPoints.count).joined()))
    let full = try code().frame(at: 0.4), halfDefault = try code(brightness: 0.5).frame(at: 0.4)
    #expect(zip(full, halfDefault).allSatisfy { abs(Double($0) / 2 - Double($1)) <= 1 })
}

@Test func emptyPointsRenderNothing() throws {
    let renderer = try PatternRenderer(effect: #require(Effects.named("code")), options: [:], brightness: 1, points: [])
    #expect(try renderer.frame(at: 0.5).isEmpty)
}
