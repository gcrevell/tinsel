import Foundation
import Testing
@testable import TinselKit

struct LightMovieTests {
    let fake = FakeLight()
    var light: Light { Light(host: "fake", transport: fake) }
    let twoFrames = Data(repeating: 9, count: 4 * 3 * 2)

    @Test func listsMoviesAndTheirSpace() async throws {
        let stored = try await light.movies()
        #expect(stored.movies.map(\.name) == ["Glow"])
        #expect(stored.movies[0].duration == 2.0 / 12)
        #expect(stored.usableFrames == 92)
    }

    @Test func playsAMovie() async throws {
        try await light.setMode(.off)
        try await light.playMovie(0)
        #expect(await fake.mode == "movie")
    }

    @Test func uploadsAndPlaysAMovie() async throws {
        let movie = try await light.upload(name: " Sweep ", fps: 12, ledCount: 4, frames: twoFrames)
        #expect(movie.name == "Sweep")
        #expect(movie.frameCount == 2)
        #expect(await fake.uploads == [twoFrames])
        #expect(await fake.movieID == movie.id)
        #expect(await fake.mode == "movie")
    }

    @Test func uploadsWithoutPlaying() async throws {
        try await light.upload(name: "Sweep", fps: 12, ledCount: 4, frames: twoFrames, play: false)
        #expect(await fake.movieID == 0)
    }

    @Test func refusesANameLongerThanFifteenCharacters() async throws {
        await #expect(throws: LightError("A movie name needs 1 to 15 characters, not 16")) {
            try await light.upload(name: "Candy Cane Twist", fps: 12, ledCount: 4, frames: twoFrames)
        }
    }

    @Test func refusesPartOfAFrame() async throws {
        await #expect(throws: LightError("Movie data is 13 bytes, not a whole number of 4-LED RGB frames")) {
            try await light.upload(name: "Sweep", fps: 12, ledCount: 4, frames: Data(count: 13))
        }
    }

    @Test func refusesAMovieOverTheLightsLimit() async throws {
        await fake.set(availableFrames: 100, maxMovies: 1)
        await #expect(throws: LightError("fake already holds 1 movies, its limit. Delete some in the Twinkly app.")) {
            try await light.upload(name: "Sweep", fps: 12, ledCount: 4, frames: twoFrames)
        }
        #expect(await fake.uploads.isEmpty)
    }

    @Test func refusesAMovieThatDoesntFit() async throws {
        await fake.set(availableFrames: 9)
        let message = "fake has room for 1 more frames, and this movie needs 2. Make it shorter or lower its frame rate."
        await #expect(throws: LightError(message)) {
            try await light.upload(name: "Sweep", fps: 12, ledCount: 4, frames: twoFrames)
        }
        #expect(await fake.uploads.isEmpty)
    }
}
