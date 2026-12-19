import Foundation
import Synchronization
import Testing
@testable import TinselKit

final class SentPackets: PacketSender {
    let hosts = Mutex<[String]>([])

    func send(_ packet: Data, to host: String, port: UInt16) {
        hosts.withLock { $0.append(host) }
    }
}

@MainActor
struct StudioLiveTests {
    let first = FakeLight()
    let second = FakeLight()
    let tree = SavedGroup(name: "Tree", lightIDs: ["first", "second"])
    let studio = Studio()
    let sent = SentPackets()

    func model() async throws -> AppModel {
        let model = AppModel(file: nil, transport: FakeLights(lights: ["first": first, "second": second]), packets: { [sent] in sent })
        try await model.addLight(host: "first")
        try await model.addLight(host: "second")
        try model.save(tree)
        await model.loadLayouts(.group(tree.id))
        return model
    }

    @Test func playsOnEachLightUntilStopped() async throws {
        let model = try await model()
        try await model.showLive(studio, on: .group(tree.id))
        #expect(model.liveTarget == .group(tree.id))
        #expect(await first.mode == "rt")
        #expect(await second.mode == "rt")
        try await Task.sleep(for: .milliseconds(200))
        #expect(Set(sent.hosts.withLock { $0 }) == ["first", "second"])
        try await model.stopLive()
        #expect(model.liveTarget == nil)
        #expect(await first.mode == "movie")
        #expect(await second.mode == "movie")
    }

    @Test func putsTheFirstLightBackWhenMovingToAnother() async throws {
        let model = try await model()
        try await model.showLive(studio, on: .light("first"))
        try await model.showLive(studio, on: .light("second"))
        #expect(await first.mode == "movie")
        #expect(await second.mode == "rt")
        try await model.stopLive()
        #expect(await second.mode == "movie")
    }

    @Test func stopsBeforeUploading() async throws {
        let model = try await model()
        try await model.showLive(studio, on: .light("first"))
        try await model.upload(studio, to: .light("first"))
        #expect(model.liveTarget == nil)
        #expect(await model.live?.isRunning == false)
        #expect(await first.mode == "movie")
    }

    @Test func waitsForTheLayout() async throws {
        let model = AppModel(file: nil, transport: FakeLights(lights: ["first": first]), packets: { [sent] in sent })
        try await model.addLight(host: "first")
        await #expect(throws: LightError.self) { try await model.showLive(studio, on: .light("first")) }
        #expect(model.liveTarget == nil)
        #expect(await first.mode == "movie")
    }
}
