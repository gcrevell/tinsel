import Testing
@testable import TinselKit

@MainActor
struct StudioUploadTests {
    let first = FakeLight()
    let second = FakeLight()
    let tree = SavedGroup(name: "Tree", lightIDs: ["first", "second"])
    let studio = Studio()

    func model() async throws -> AppModel {
        let model = AppModel(file: nil, transport: FakeLights(lights: ["first": first, "second": second]))
        try await model.addLight(host: "first")
        try await model.addLight(host: "second")
        try model.save(tree)
        return model
    }

    @Test func storesEachLightsShareThenPlaysIt() async throws {
        let model = try await model()
        await model.loadLayouts(.group(tree.id))
        studio.effectID = "spiral"
        (studio.seconds, studio.fps) = (2, 3)
        try await model.upload(studio, to: .group(tree.id))
        #expect(await first.uploads.map(\.count) == [6 * 4 * 3])
        #expect(await second.uploads.map(\.count) == [6 * 4 * 3])
        #expect(model.movies(of: .group(tree.id))?.map(\.name).contains("Spiral") == true)
        #expect(await first.mode == "movie")
        #expect(await first.movieID == second.movieID)
    }

    @Test func waitsForTheLayout() async throws {
        let model = try await model()
        await #expect(throws: LightError.self) { try await model.upload(studio, to: .light("first")) }
        #expect(await first.uploads.isEmpty)
    }

    @Test func namesTheMovieAfterTheEffectUntilItsRenamed() {
        #expect(studio.movieName == "Rainbow")
        studio.effectID = "spiral"
        #expect(studio.movieName == "Spiral")
        studio.movieName = "Candy"
        studio.effectID = "sweep"
        #expect(studio.movieName == "Candy")
    }
}
