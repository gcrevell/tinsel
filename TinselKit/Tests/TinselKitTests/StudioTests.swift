import Testing
import TinselKit

@MainActor
struct StudioTests {
    let studio = Studio()
    let points = (0..<10).map { LEDPoint(x: 0, y: Double($0) / 10, z: 0, index: $0) }

    @Test func keepsEachEffectsOptionsWhileAnotherIsChosen() {
        studio.effectID = "sweep"
        studio.options["width"] = .number(0.5)
        studio.effectID = "rainbow"
        #expect(studio.options == studio.effect.defaults)
        studio.effectID = "sweep"
        #expect(studio.options["width"] == .number(0.5))
        #expect(studio.options["bands"] == .number(1))
    }

    @Test func compilesAgainOnlyWhenWhatItDrawsChanges() throws {
        let first = try studio.renderer(for: points).get()
        #expect(try studio.renderer(for: points).get() === first)
        studio.options["spread"] = .number(2)
        let respread = try studio.renderer(for: points).get()
        #expect(respread !== first)
        #expect(try studio.renderer(for: Array(points.prefix(5))).get() !== respread)
        studio.brightness = 0.5
        #expect(try studio.renderer(for: Array(points.prefix(5))).get().frame(at: 0).max()! < 130)
    }

    @Test func saysWhyCodeDoesntRun() {
        studio.effectID = "code"
        studio.options["source"] = .text("return [")
        guard case .failure(let error) = studio.renderer(for: points) else {
            Issue.record("Code that doesn't parse compiled.")
            return
        }
        #expect(!error.message.isEmpty)
    }

    @Test func saysWhyCodeCantDrawAFrame() {
        studio.effectID = "code"
        studio.options["source"] = .text("return [glow, 0, 0]")
        guard case .failure(let error) = studio.renderer(for: points) else {
            Issue.record("Code that throws drew a frame.")
            return
        }
        #expect(error.message.contains("glow"))
    }
}
