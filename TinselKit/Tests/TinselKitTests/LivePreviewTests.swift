import Foundation
import Testing
@testable import TinselKit

struct LivePreviewTests {
    let fake = FakeLight()
    let receiver: UDPReceiver
    let light: Light
    let frames: [[UInt8]] = [[1, 2, 3], [4, 5, 6]]

    init() throws {
        receiver = try UDPReceiver()
        light = Light(host: "127.0.0.1:80", transport: fake)
    }

    @Test func loopsFramesInRealtimeThenSwitchesBack() async throws {
        let live = try LivePreview(port: receiver.port)
        try await live.show(fps: 24, [LiveFrames(light: light, frames: frames)])
        #expect(await fake.mode == "rt")
        let received = try (0..<3).map { _ in try receiver.receive() }
        #expect(received.map { Array($0.dropFirst(12)) } == [frames[0], frames[1], frames[0]])
        #expect(received[0].prefix(9) == Data([3]) + Data("tok00001".utf8))
        try await live.stop()
        #expect(await fake.mode == "movie")
        #expect(await live.isRunning == false)
    }

    @Test func switchesALightLeftInRealtimeBackToItsMovie() async throws {
        await fake.set(mode: "rt")
        let live = try LivePreview(port: receiver.port)
        try await live.show(fps: 24, [LiveFrames(light: light, frames: frames)])
        try await live.stop()
        #expect(await fake.mode == "movie")
    }

    @Test func takesTheLightBackWhenSomethingElseSwitchesIt() async throws {
        let live = try LivePreview(port: receiver.port, modeCheckInterval: .milliseconds(20))
        try await live.show(fps: 24, [LiveFrames(light: light, frames: frames)])
        await fake.set(mode: "movie")
        let deadline = ContinuousClock.now + .seconds(5)
        while await fake.mode != "rt", ContinuousClock.now < deadline { try await Task.sleep(for: .milliseconds(10)) }
        #expect(await fake.mode == "rt")
        try await live.stop()
    }

    @Test func sendsFourBytesForEachLEDOfAnRGBWLight() async throws {
        let live = try LivePreview(port: receiver.port)
        try await live.show(fps: 24, [LiveFrames(light: light, frames: [[1, 2, 3]], isRGBW: true)])
        #expect(Array(try receiver.receive().dropFirst(12)) == [0, 1, 2, 3])
        try await live.stop()
    }

    @Test func refusesALightWithNoFrames() async throws {
        let live = try LivePreview(port: receiver.port)
        await #expect(throws: LightError("Live has no frames for 127.0.0.1:80")) {
            try await live.show(fps: 24, [LiveFrames(light: light, frames: [])])
        }
        #expect(await fake.mode == "movie")
    }
}
