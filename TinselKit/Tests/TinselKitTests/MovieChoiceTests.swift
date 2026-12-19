import Foundation
import Testing
@testable import TinselKit

@MainActor
struct MovieChoiceTests {
    let first = FakeLight()
    let second = FakeLight()
    let tree = SavedGroup(name: "Tree", lightIDs: ["first", "second"])
    let twoFrames = Data(repeating: 9, count: 4 * 3 * 2)

    func model() async throws -> AppModel {
        let model = AppModel(file: nil, transport: FakeLights(lights: ["first": first, "second": second]))
        try await model.addLight(host: "first")
        try await model.addLight(host: "second")
        try model.save(tree)
        return model
    }

    func store(_ name: String, on light: FakeLight, host: String) async throws {
        _ = try await Light(host: host, transport: light).upload(name: name, fps: 12, ledCount: 4, frames: twoFrames, play: false)
    }

    @Test func listsOnlyTheMoviesEveryLightInAGroupHas() async throws {
        try await store("Sweep", on: first, host: "first")
        try await store("Spiral", on: second, host: "second")
        let model = try await model()
        #expect(model.movies(of: .group(tree.id)) == nil)
        #expect(await model.loadMovies(.group(tree.id)))
        #expect(model.movies(of: .group(tree.id))?.map(\.name) == ["Glow"])
        #expect(model.movies(of: .light("first"))?.map(\.name) == ["Glow", "Sweep"])
    }

    @Test func playsAGroupsMovieByEachLightsIDForIt() async throws {
        try await store("Spiral", on: second, host: "second")
        try await store("Sweep", on: first, host: "first")
        try await store("Sweep", on: second, host: "second")
        let model = try await model()
        _ = await model.loadMovies(.group(tree.id))
        model.choose(.movie("Sweep"), for: .group(tree.id))
        #expect(model.choosing[.group(tree.id)] == .movie("Sweep"))
        await model.sending[.group(tree.id)]?.task.value
        #expect(await first.movieID == 1)
        #expect(await second.movieID == 2)
        #expect(model.problem == nil)
    }

    @Test func givesTheStorageOfTheFullestLight() async throws {
        await second.set(availableFrames: 40)
        let model = try await model()
        _ = await model.loadMovies(.group(tree.id))
        #expect(model.movieStorage(of: .group(tree.id))?.availableFrames == 40)
        model.removeLight("second")
        #expect(model.movieStorage["second"] == nil)
    }
}
