import Foundation
import Testing
@testable import TinselKit

@MainActor
struct DemoLightsTests {
    let demo = DemoLights()

    @Test func laysEachLightOutWithinTheSpaceALightUses() async throws {
        for host in DemoLights.hosts {
            let light = Light(host: host, transport: demo)
            let gestalt = try await light.gestalt()
            let points = try await light.layout().coordinates
            #expect(points.count == gestalt.ledCount)
            #expect(points.allSatisfy { (-1...1).contains($0.x) && (0...1).contains($0.y) && (-1...1).contains($0.z) })
        }
    }

    @Test func findsTheLightsThatArePluggedIn() async throws {
        let found = await DemoLights(unplugged: ["demo-window"]).find()
        #expect(found.map(\.name) == ["Tree Left", "Tree Right", "Porch"])
        #expect(try await AppModel.demo(addingLights: false).lightsToAdd().count == 4)
        #expect(try await AppModel.demo().lightsToAdd().isEmpty)
    }

    @Test func keepsWhatsSetOnALight() async throws {
        let light = Light(host: "demo-porch", transport: demo)
        let red = RGB(red: 255, green: 0, blue: 0)
        try await light.setBrightness(30)
        try await light.showColor(red)
        try await light.rename(to: "Garage")
        #expect(try await light.status() == LightStatus(mode: ModeState(mode: .color), brightness: 30, color: red))
        #expect(try await light.gestalt().deviceName == "Garage")
    }

    @Test func playsAnEffect() async throws {
        let light = Light(host: "demo-porch", transport: demo)
        #expect(try await light.status().effectID == 0)
        try await light.playEffect(3)
        #expect(try await light.status().effectID == 3)
    }

    @Test func storesAMovieAndAnewLayout() async throws {
        let light = Light(host: "demo-window", transport: demo)
        try await light.upload(name: "Fade", fps: 10, ledCount: 250, frames: Data(count: 250 * 3 * 4))
        #expect(try await light.mode().movieName == "Fade")
        let flat = Array(repeating: Layout.Point(x: 0, y: 0.5, z: 0), count: 250)
        try await light.setLayout(flat, ledCount: 250)
        #expect(try await light.layout().coordinates == flat)
    }

    @Test func answersLikeTheNetworkForAHostThatIsntADemoLight() async throws {
        let error = await #expect(throws: URLError.self) {
            try await Light(host: "10.0.0.9", transport: demo).gestalt()
        }
        #expect(error?.code == .cannotFindHost)
    }

    @Test func groupsTheTreeInTheDemoModel() async throws {
        let model = AppModel.demo()
        #expect(model.library.lights.map(\.name) == ["Tree Left", "Tree Right", "Window", "Porch"])
        #expect(model.members(of: .group(model.library.groups[0].id)).map(\.name) == ["Tree Left", "Tree Right"])
        await model.refresh()
        #expect(model.reach.values.allSatisfy { if case .online = $0 { true } else { false } })
        #expect(model.reach.count == 4)
    }

    @Test func timesOutForAnUnpluggedLight() async throws {
        let model = AppModel.demo(unplugged: ["demo-porch"])
        await model.refresh()
        #expect(model.state(of: .light("demo-porch")) == .offline("The request timed out."))
        #expect(model.state(of: .light("demo-window")).isOn)
    }
}
