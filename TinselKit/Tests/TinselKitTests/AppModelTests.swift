import Foundation
import Testing
@testable import TinselKit

@MainActor
struct AppModelTests {
    let fake = FakeLight()
    let file = LibraryFile(url: FileManager.default.temporaryDirectory
        .appending(path: UUID().uuidString).appending(path: "library.json"))
    var model: AppModel { AppModel(file: file, transport: fake) }

    @Test func addsALightAndReadsHowItsSet() async throws {
        let model = model
        let saved = try await model.addLight(host: " fake ")
        #expect(saved == SavedLight(id: "fake", host: "fake", name: "Tree", ledCount: 4))
        guard case .online(let status) = model.reach["fake"] else {
            Issue.record("fake isn't online: \(String(describing: model.reach["fake"]))")
            return
        }
        #expect(status.mode.mode == .movie)
    }

    @Test func saysWhenNoLightAnswers() async throws {
        let model = AppModel(file: nil, transport: Unreachable())
        let error = await #expect(throws: LightError.self) { try await model.addLight(host: " 10.0.0.9 ") }
        #expect(error?.message.hasPrefix(
            "No light answered at 10.0.0.9. Check that it's switched on and on the same Wi-Fi as this device. (") == true)
        await #expect(throws: LightError("Type the light's IP address, like 10.0.0.21.")) {
            try await model.addLight(host: " ")
        }
        #expect(model.library.lights.isEmpty)
    }

    @Test func addsNothingOnceCanceled() async throws {
        let model = AppModel(file: nil, transport: Slow(light: FakeLight()))
        let adding = Task { try await model.addLight(host: "a") }
        adding.cancel()
        await #expect(throws: CancellationError.self) { try await adding.value }
        #expect(model.library.lights.isEmpty)
    }

    @Test func keepsTheLibraryBetweenLaunches() async throws {
        let model = model
        try await model.addLight(host: "a")
        try await model.addLight(host: "b")
        try model.save(SavedGroup(name: "Tree", lightIDs: ["a", "b"]))
        #expect(AppModel(file: file, transport: fake).library == model.library)
    }

    @Test func leavesAFileItCantReadAlone() async throws {
        try FileManager.default.createDirectory(at: file.url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("{".utf8).write(to: file.url)
        let model = model
        #expect(model.problem?.contains(file.url.path) == true)
        try await model.addLight(host: "fake")
        #expect(try Data(contentsOf: file.url) == Data("{".utf8))
    }

    @Test func marksALightOfflineWithTheReason() async throws {
        let model = model
        try await model.addLight(host: "fake")
        await fake.answer("led/mode", status: 500)
        await model.refresh()
        #expect(model.reach["fake"] == .offline("fake answered led/mode with HTTP status 500"))
    }

    @Test func sendsAnActionToEveryLightInAGroup() async throws {
        let lights = ["a": FakeLight(), "b": FakeLight()]
        let model = AppModel(file: file, transport: FakeLights(lights: lights))
        try await model.addLight(host: "a")
        try await model.addLight(host: "b")
        try model.save(SavedGroup(name: "Tree", lightIDs: ["a", "b"]))
        await model.perform(.group(model.library.groups[0].id)) { try await $0.setBrightness(30) }
        #expect(model.problem == nil)
        for fake in lights.values {
            #expect(await fake.brightness == 30)
        }
    }

    @Test func reportsAnActionThatFails() async throws {
        let model = model
        try await model.addLight(host: "fake")
        await fake.answer("led/out/brightness", status: 500)
        await model.perform(.light("fake")) { try await $0.setBrightness(30) }
        #expect(model.problem == "fake answered led/out/brightness with HTTP status 500")
    }

    @Test func renamesALightOnItAndInTheLibrary() async throws {
        let model = model
        try await model.addLight(host: "fake")
        await model.renameLight("fake", to: " Porch ")
        #expect(await fake.name == "Porch")
        #expect(AppModel(file: file, transport: fake).library.light("fake")?.name == "Porch")
        await model.renameLight("fake", to: String(repeating: "x", count: 33))
        #expect(model.problem == "A light's name needs 1 to 32 characters, not 33")
        #expect(model.library.light("fake")?.name == "Porch")
    }
}

/// Separate fake lights, by host.
struct FakeLights: LightTransport {
    var lights: [String: FakeLight]

    func send(_ request: LightRequest, to host: String) async throws -> LightResponse {
        guard let light = lights[host] else { throw LightError("No fake light at \(host)") }
        return try await light.send(request, to: host)
    }
}

struct Unreachable: LightTransport {
    func send(_ request: LightRequest, to host: String) async throws -> LightResponse {
        throw URLError(.timedOut)
    }
}

/// Answers after a moment, even once the task that asked has been canceled.
struct Slow: LightTransport {
    let light: FakeLight

    func send(_ request: LightRequest, to host: String) async throws -> LightResponse {
        try? await Task.sleep(for: .milliseconds(100))
        return try await light.send(request, to: host)
    }
}
