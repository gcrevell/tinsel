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

    @Test func refusesALayoutForADifferentNumberOfLEDs() async throws {
        let before = await fake.layout
        await #expect(throws: LightError("fake has 4 LEDs, so its layout needs 4 points, not 3")) {
            try await light.setLayout(Array(points.prefix(3)), ledCount: 4)
        }
        #expect(await fake.layout == before)
    }
}
