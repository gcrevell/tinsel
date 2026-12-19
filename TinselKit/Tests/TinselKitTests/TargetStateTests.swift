import Foundation
import Testing
@testable import TinselKit

@MainActor
struct TargetStateTests {
    let model = AppModel.demo()
    var tree: Target { .group(model.library.groups[0].id) }

    @Test func isUnknownUntilTinselAsks() {
        #expect(model.state(of: tree) == .unknown)
    }

    @Test func isOnWhenAnyLightInTheGroupIs() async {
        await model.refresh()
        await model.setPower(.light("demo-tree-left"), on: false)
        guard case .on(let status) = model.state(of: tree) else {
            Issue.record("The tree is \(model.state(of: tree))")
            return
        }
        #expect(status.mode.movieName == "Glow")
        await model.setPower(tree, on: false)
        #expect(model.state(of: tree) == .off)
    }

    @Test func turnsBackOnToWhatItWasPlaying() async {
        await model.refresh()
        await model.setPower(.light("demo-window"), on: false)
        await model.setPower(.light("demo-window"), on: true)
        guard case .on(let status) = model.state(of: .light("demo-window")) else {
            Issue.record("The window is \(model.state(of: .light("demo-window")))")
            return
        }
        #expect(status.mode.mode == .color)
    }

    @Test func setsAGroupsBrightnessAndKeepsShowingItOnceOff() async {
        #expect(model.brightness(of: tree) == nil)
        await model.refresh()
        #expect(model.brightness(of: tree) == 80)
        await model.setBrightness(tree, to: 30)
        #expect(model.brightness(of: tree) == 30)
        #expect(model.brightness(of: .light("demo-tree-right")) == 30)
        await model.setPower(tree, on: false)
        #expect(model.brightness(of: tree) == 30)
    }

    @Test func showsTheBrightnessOfTheLightThatsOn() async {
        await model.refresh()
        await model.setBrightness(.light("demo-tree-left"), to: 20)
        await model.setPower(.light("demo-tree-left"), on: false)
        #expect(model.brightness(of: tree) == 80)
        model.reach["demo-tree-right"] = .offline("demo-tree-right didn't answer")
        #expect(model.brightness(of: tree) == nil)
    }

    @Test func showsAColorOnEveryLightAndTurnsBackOnToIt() async {
        let red = RGB(red: 224, green: 16, blue: 47)
        await model.refresh()
        await model.setPower(tree, on: false)
        await model.setColor(tree, to: red)
        for light in [Target.light("demo-tree-left"), .light("demo-tree-right")] {
            guard case .on(let status) = model.state(of: light) else {
                Issue.record("\(light) is \(model.state(of: light))")
                return
            }
            #expect(status.mode.mode == .color)
            #expect(status.color == red)
        }
        await model.setPower(tree, on: false)
        await model.setPower(tree, on: true)
        guard case .on(let status) = model.state(of: tree) else {
            Issue.record("The tree is \(model.state(of: tree))")
            return
        }
        #expect(status.color == red)
        #expect(status.summary == "Color")
    }

    @Test func namesEachLightThatsOffline() async throws {
        let model = AppModel(file: nil, transport: FakeLights(lights: ["a": FakeLight(), "b": FakeLight()]))
        try await model.addLight(host: "a")
        try await model.addLight(host: "b")
        try model.save(SavedGroup(name: "Pair", lightIDs: ["a", "b"]))
        model.reach["a"] = .offline("a didn't answer")
        model.reach["b"] = .offline("b didn't answer")
        #expect(model.state(of: .light("a")) == .offline("a didn't answer"))
        #expect(model.state(of: .group(model.library.groups[0].id)) == .offline("Tree: a didn't answer\nTree: b didn't answer"))
    }

    @Test func countsTheEffectsEveryLightInAGroupHas() async {
        #expect(model.effectCount(of: tree) == nil)
        #expect(await model.loadEffectCounts(tree))
        #expect(model.effectCount(of: tree) == 5)
        model.effectCounts["demo-tree-right"] = 3
        #expect(model.effectCount(of: tree) == 3)
    }

    @Test func saysWhenALightWontSayWhichEffectsItHas() async throws {
        let quiet = FakeLight()
        let model = AppModel(file: nil, transport: FakeLights(lights: ["a": FakeLight(), "b": quiet]))
        try await model.addLight(host: "a")
        try await model.addLight(host: "b")
        try model.save(SavedGroup(name: "Pair", lightIDs: ["a", "b"]))
        await quiet.answer("led/effects", status: 500)
        let pair = Target.group(model.library.groups[0].id)
        #expect(await !model.loadEffectCounts(pair))
        #expect(model.effectCount(of: pair) == nil)
        #expect(model.effectCount(of: .light("a")) == 5)
    }

    @Test func numbersAGroupsLEDsAcrossItsLights() async {
        #expect(model.points(for: tree) == nil)
        await model.loadLayouts(tree)
        let points = model.points(for: tree)
        #expect(points?.count == 800)
        #expect(points?.last?.index == 799)
        #expect(model.points(for: .light("demo-window")) == nil)
        await model.loadLayouts()
        #expect(model.points(for: .light("demo-window"))?.count == 250)
    }

    @Test func saysWhetherEveryLightIsMappedOnceItsLayoutIsRead() async {
        #expect(model.mapState(of: tree) == nil)
        await model.loadLayouts()
        #expect(model.mapState(of: tree) == .inDepth)
        #expect(model.mapState(of: .light("demo-window")) == .flat)
        #expect(model.mapState(of: .light("demo-porch")) == .unmapped)
    }
}
