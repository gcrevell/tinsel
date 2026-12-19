import Foundation
import Testing
import simd
@testable import TinselKit

@MainActor
struct DemoCameraTests {
    let treeLeft = DemoLights.places["demo-tree-left"]!

    @Test nonisolated func mapsTheTreeTheWayItReallyIs() throws {
        let center = Double(DemoCamera.width) / 2 / Double(DemoCamera.height)
        let views = (0..<5).map { scan in
            MappingView(
                focalLength: DemoCamera.focalLength, center: center,
                spots: treeLeft.map { DemoCamera.spot(of: $0, from: DemoCamera.pose(scan: scan)) })
        }
        let points = try Mapping.layout(from: views, wires: [treeLeft.count]).points
        let seenTwice = treeLeft.indices.filter { led in views.count { $0.spots[led] != nil } >= 2 }
        let (found, real) = (seenTwice.map { points[$0] }, seenTwice.map { treeLeft[$0] })
        #expect(correlation(found.map(\.x), real.map(\.x)) > 0.9999)
        #expect(correlation(found.map(\.y), real.map(\.y)) > 0.9999)
        #expect(correlation(found.map(\.z), real.map(\.z)) > 0.9999)
    }

    @Test nonisolated func findsEachLEDThatStandsApartWhereItReallyIs() {
        let code = FlashCode(ledCount: treeLeft.count)
        let photos = code.frames(level: AppModel.flashLevel).map { DemoCamera.photo(of: ["demo-tree-left": $0], scan: 1) }
        let found = Mapping.spots(in: photos, of: code)
        let places = treeLeft.map { DemoCamera.spot(of: $0, from: DemoCamera.pose(scan: 1)) }
        func pixels(_ a: Spot, _ b: Spot) -> Double { hypot(a.x - b.x, a.y - b.y) * Double(DemoCamera.height) }
        for (led, place) in places.enumerated() {
            guard let place else {
                #expect(found[led] == nil, "LED \(led)")
                continue
            }
            if let spot = found[led] { #expect(pixels(spot, place) < 1, "LED \(led)") }
            let apart = places.enumerated().allSatisfy { other, near in other == led || near.map { pixels($0, place) >= 4 } ?? true }
            if apart { #expect(found[led] != nil, "LED \(led)") }
        }
    }

    @Test nonisolated func hidesLEDsOnTheFarSideOfTheTree() {
        let pose = DemoCamera.pose(scan: 0)
        let near = treeLeft.filter { $0.z > 0.5 }
        let far = treeLeft.filter { $0.z < -0.5 }
        #expect(!near.isEmpty && !far.isEmpty)
        #expect(near.allSatisfy { DemoCamera.spot(of: $0, from: pose) != nil })
        #expect(far.allSatisfy { DemoCamera.spot(of: $0, from: pose) == nil })
    }

    @Test nonisolated func standsSomewhereNewForEachScan() {
        let centers = (0..<DemoCamera.turns.count).map { DemoCamera.pose(scan: $0).center }
        #expect(Set(centers.map { [$0.x.rounded(), $0.z.rounded()] }).count == centers.count)
        #expect(DemoCamera.pose(scan: DemoCamera.turns.count).center == centers[0])
    }

    @Test func seesWhatLiveShows() async throws {
        let model = AppModel.demo()
        let camera = try #require(model.demoCamera(for: .light("demo-tree-left")))
        let preview = try LivePreview(sender: model.packets())
        func photo(lighting led: Int?) async throws -> Photo {
            var frame = [UInt8](repeating: 0, count: 400 * 3)
            if let led { frame[led * 3 + 1] = 255 }
            try await preview.show(fps: 30, model.lightGroup(.light("demo-tree-left")).liveFrames([frame]))
            return try await camera.photo(scan: 2)
        }
        let dark = try await photo(lighting: nil)
        let lit = try await photo(lighting: 350)
        try await preview.stop()
        let spots = Mapping.spots(in: Mapping.glow(of: lit, since: dark), width: lit.width, height: lit.height)
        let place = try #require(DemoCamera.spot(of: treeLeft[350], from: DemoCamera.pose(scan: 2)))
        #expect(spots.count == 1)
        #expect(spots.allSatisfy { hypot($0.x - place.x, $0.y - place.y) < 1.0 / Double(DemoCamera.height) })
    }

    @Test func pointsAtTheLightsOfTheTarget() throws {
        let model = AppModel.demo()
        #expect(model.demoCamera(for: .group(model.library.groups[0].id))?.hosts == ["demo-tree-left", "demo-tree-right"])
        #expect(AppModel(file: nil).demoCamera(for: .light("demo-porch")) == nil)
    }
}
