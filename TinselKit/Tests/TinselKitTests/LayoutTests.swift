import Foundation
import Testing
@testable import TinselKit

struct LayoutTests {
    let fake = FakeLight()
    var light: Light { Light(host: "fake", transport: fake) }
    let points = (0..<4).map { Layout.Point(x: -1 + Double($0) / 2, y: Double($0) / 4, z: 0.5) }

    @Test func writesA3DLayout() async throws {
        let light = light
        try await light.setLayout(points, ledCount: 4)
        let layout = try await light.layout()
        #expect(layout.source == "3d")
        #expect(layout.synthesized == false)
        #expect(layout.coordinates == points)
    }

    @Test func writesAFlatLayoutAs2D() async throws {
        let light = light
        try await light.setLayout(points, ledCount: 4, isFlat: true)
        #expect(try await light.layout() == Layout(source: "2d", synthesized: false, coordinates: points))
    }

    @Test func countsOnlyALayoutThatWasntGuessedAsMapped() {
        #expect(Layout(source: "3d", synthesized: false, coordinates: points).isMapped)
        #expect(Layout(source: "3d", coordinates: points).isMapped)
        #expect(Layout(source: "2d", synthesized: false, coordinates: points).isMapped)
        #expect(!Layout(source: "3d", synthesized: true, coordinates: points).isMapped)
        #expect(!Layout(source: "linear", synthesized: true, coordinates: points).isMapped)
        #expect(!Layout(source: "2d", synthesized: false, coordinates: points).hasDepth)
    }

    @Test func refusesALayoutForADifferentNumberOfLEDs() async throws {
        let before = await fake.layout
        await #expect(throws: LightError("fake has 4 LEDs, so its layout needs 4 points, not 3")) {
            try await light.setLayout(Array(points.prefix(3)), ledCount: 4)
        }
        #expect(await fake.layout == before)
    }

    @Test func writesBackALayoutAsItWas() async throws {
        let light = light
        let old = Layout(source: "2d", synthesized: true, coordinates: points.map { .init(x: $0.x, y: $0.y, z: 0) })
        try await light.setLayout(points, ledCount: 4)
        try await light.setLayout(old, ledCount: 4)
        #expect(try await light.layout() == old)
    }
}
