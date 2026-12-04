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

    @Test func seesTheLEDItsLightWasSent() async throws {
        let frames = DemoFrames()
        let camera = DemoCamera(frames: frames, hosts: ["demo-tree-left"])
        func photo(lighting led: Int?) async throws -> LumaImage {
            var frame = [UInt8](repeating: 0, count: 400 * 3)
            if let led { frame[led * 3 + 1] = 255 }
            let sending = Task {
                while !Task.isCancelled {
                    for packet in Realtime.packets(for: frame, token: Data(count: 8)) {
                        frames.send(packet, to: "demo-tree-left", port: Realtime.port)
                    }
                    try? await Task.sleep(for: .milliseconds(2))
                }
            }
            let photo = try await camera.photo(from: .right)
            sending.cancel()
            await sending.value
            return photo
        }
        let dark = try await photo(lighting: nil)
        let spot = try #require(Mapping.spot(lit: try await photo(lighting: 350), dark: dark))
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
