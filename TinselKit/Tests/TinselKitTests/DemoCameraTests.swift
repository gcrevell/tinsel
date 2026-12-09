import Foundation
import Testing
import simd
@testable import TinselKit

@MainActor
struct DemoCameraTests {
    let treeLeft = DemoLights.places["demo-tree-left"]!

    @Test(arguments: [[Side.front, .right], Side.allCases])
    func mapsALightWhereItReallyIs(from sides: [Side]) throws {
        let views = sides.map { side in
            MappingView(side: side, center: 60.0 / 160, spots: treeLeft.map { DemoCamera.spot(of: $0, from: side) })
        }
        let layout = try Mapping.layout(from: views, wires: [400])
        let truth = treeLeft.map { SIMD3($0.x, $0.y, $0.z) }
        #expect(worstError(layout, truth) < 0.01)
        #expect(worstError(layout, truth.map { $0 * SIMD3(-1, 1, 1) }) > 0.5)
        #expect(worstError(layout, truth.map { $0 * SIMD3(1, 1, -1) }) > 0.5)
    }

    @Test(arguments: [Side.front, .right])
    nonisolated func findsEachLEDWhereItReallyIsInAPhoto(from side: Side) throws {
        let (places, dark) = (DemoLights.places["demo-tree-left"]!, DemoCamera.photo(of: [:], from: side))
        for led in stride(from: 0, to: places.count, by: 7) where DemoCamera.sees(places[led], from: side) {
            var frame = [UInt8](repeating: 0, count: places.count * 3)
            frame[led * 3] = 255
            let spot = try #require(Mapping.spot(lit: DemoCamera.photo(of: ["demo-tree-left": frame], from: side), dark: dark))
            let place = DemoCamera.spot(of: places[led], from: side)
            #expect(hypot(spot.x - place.x, spot.y - place.y) < 1.0 / 160)
        }
    }

    @Test nonisolated func hidesLEDsOnTheFarSideOfTheTree() {
        let dark = DemoCamera.photo(of: [:], from: .front)
        func found(_ led: Int) -> Bool {
            var frame = [UInt8](repeating: 0, count: treeLeft.count * 3)
            frame[led * 3] = 255
            return Mapping.spot(lit: DemoCamera.photo(of: ["demo-tree-left": frame], from: .front), dark: dark) != nil
        }
        let near = treeLeft.indices.filter { treeLeft[$0].z > 0.5 }
        let far = treeLeft.indices.filter { treeLeft[$0].z < -0.5 }
        #expect(!near.isEmpty && !far.isEmpty)
        #expect(near.allSatisfy(found))
        #expect(!far.contains(where: found))
        #expect(treeLeft.allSatisfy { place in Side.allCases.contains { DemoCamera.sees(place, from: $0) } })
    }

    @Test func seesWhatLiveShows() async throws {
        let model = AppModel.demo()
        let camera = try #require(model.demoCamera(for: .light("demo-tree-left")))
        let preview = try LivePreview(sender: model.packets())
        func photo(lighting led: Int?) async throws -> LumaImage {
            var frame = [UInt8](repeating: 0, count: 400 * 3)
            if let led { frame[led * 3 + 1] = 255 }
            try await preview.show(fps: 30, model.lightGroup(.light("demo-tree-left")).liveFrames([frame]))
            return try await camera.photo(from: .right)
        }
        let dark = try await photo(lighting: nil)
        let spot = try #require(Mapping.spot(lit: try await photo(lighting: 350), dark: dark))
        try await preview.stop()
        let place = DemoCamera.spot(of: treeLeft[350], from: .right)
        #expect(abs(spot.x - place.x) < 1.0 / 160)
        #expect(abs(spot.y - place.y) < 1.0 / 160)
    }

    @Test func pointsAtTheLightsOfTheTarget() throws {
        let model = AppModel.demo()
        #expect(model.demoCamera(for: .group(model.library.groups[0].id))?.hosts == ["demo-tree-left", "demo-tree-right"])
        #expect(AppModel(file: nil).demoCamera(for: .light("demo-porch")) == nil)
    }
}
