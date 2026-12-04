import Foundation
import Testing
@testable import TinselKit

@MainActor
struct ChoiceTests {
    let fake = FakeLight()
    let light = Target.light("fake")
    let red = RGB(red: 224, green: 16, blue: 47)

    @Test func showsAChoiceUntilTheLightHasIt() async throws {
        let model = AppModel(file: nil, transport: fake)
        try await model.addLight(host: "fake")
        model.choose(.effect(2), for: light)
        #expect(model.choosing[light] == .effect(2))
        await model.sending[light]?.task.value
        #expect(model.choosing[light] == nil)
        guard case .on(let status) = model.state(of: light) else {
            Issue.record("The light is \(model.state(of: light))")
            return
        }
        #expect(status.effectID == 2)
    }

    @Test func forgetsAChoiceForALightOrGroupThatsRemoved() async throws {
        let model = AppModel(file: nil, transport: Slow(light: fake))
        try await model.addLight(host: "fake")
        try await model.addLight(host: "other")
        let group = SavedGroup(name: "Tree", lightIDs: ["fake", "other"])
        try model.save(group)
        model.choose(.color(red), for: .group(group.id))
        model.choose(.effect(2), for: light)
        model.removeGroup(group.id)
        model.removeLight("fake")
        #expect(model.choosing.isEmpty)
        #expect(model.sending.isEmpty)
    }

    @Test func forgetsAChoiceForAGroupWhoseLightsAllMoveToAnother() async throws {
        let model = AppModel(file: nil, transport: Slow(light: fake))
        try await model.addLight(host: "fake")
        try await model.addLight(host: "other")
        let tree = SavedGroup(name: "Tree", lightIDs: ["fake", "other"])
        try model.save(tree)
        model.choose(.color(red), for: .group(tree.id))
        try model.save(SavedGroup(name: "Front", lightIDs: ["other", "fake"]))
        #expect(model.library.group(tree.id) == nil)
        #expect(model.choosing.isEmpty)
        #expect(model.sending.isEmpty)
    }

    @Test func sendsOnlyTheLastOfChoicesMadeTogether() async throws {
        let model = AppModel(file: nil, transport: fake)
        try await model.addLight(host: "fake")
        model.choose(.effect(2), for: light)
        model.choose(.color(red), for: light)
        await model.sending[light]?.task.value
        #expect(await !fake.calls.contains("POST led/effects/current"))
        #expect(await fake.mode == "color")
    }

    @Test func waitsForTheChoiceBeingSentThenSendsTheLast() async throws {
        let model = AppModel(file: nil, transport: Slow(light: fake))
        try await model.addLight(host: "fake")
        model.choose(.effect(2), for: light)
        try await Task.sleep(for: .milliseconds(50))
        model.choose(.color(red), for: light)
        #expect(model.choosing[light] == .color(red))
        await model.sending[light]?.task.value
        let posts = await fake.calls.filter { $0.hasPrefix("POST led/") }
        #expect(posts == ["POST led/effects/current", "POST led/mode", "POST led/color", "POST led/mode"])
        #expect(await fake.mode == "color")
        #expect(model.choosing[light] == nil)
    }
}
