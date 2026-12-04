import Foundation
import Testing
@testable import TinselKit

struct GroupLayoutTests {
    let first = FakeLight()
    let second = FakeLight()
    var group: LightGroup {
        LightGroup([
            .init(light: Light(host: "first", transport: first), ledCount: 2),
            .init(light: Light(host: "second", transport: second), ledCount: 1),
        ])
    }
    let points = (0..<3).map { Layout.Point(x: Double($0) / 2, y: 0.25 * Double($0), z: -0.5) }

    @Test func numbersEveryLightsLEDsAcrossTheGroup() async throws {
        await first.set(layout: Layout(source: "3d", coordinates: Array(points.prefix(2))))
        await second.set(layout: Layout(source: "3d", coordinates: [points[2]]))
        let group = group
        let leds = try group.points(from: await group.layouts())
        #expect(leds == points.enumerated().map { LEDPoint(x: $1.x, y: $1.y, z: $1.z, index: $0) })
    }

    @Test func refusesALayoutThatDoesntFitItsLight() async throws {
        await second.set(layout: Layout(source: "3d", coordinates: [points[2]]))
        let group = group
        let layouts = try await group.layouts()
        #expect(throws: LightError("first's layout has 4 points for its 2 LEDs. Map the group again.")) {
            try group.points(from: layouts)
        }
    }

    @Test func writesEachLightItsShareOfTheLayout() async throws {
        try await group.setLayout(points)
        #expect(await first.layout.coordinates == Array(points.prefix(2)))
        #expect(await second.layout.coordinates == [points[2]])
    }

    @Test func writesNothingForADifferentNumberOfLEDs() async throws {
        let before = await first.layout
        await #expect(throws: LightError("The group has 3 LEDs, so its layout needs 3 points, not 2")) {
            try await group.setLayout(Array(points.prefix(2)))
        }
        #expect(await first.layout == before)
        #expect(await first.calls.isEmpty)
    }

    @Test func restoresEachLightsOldLayout() async throws {
        let group = group
        let old = [Layout(source: "linear", synthesized: true, coordinates: Array(points.prefix(2))), Layout(source: "3d", coordinates: [points[0]])]
        try await group.setLayout(points)
        try await group.restore(old)
        #expect(await first.layout == old[0])
        #expect(await second.layout.coordinates == old[1].coordinates)
        #expect(await second.layout.synthesized == false)
    }
}
