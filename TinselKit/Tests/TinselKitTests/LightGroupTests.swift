import Foundation
import Testing
@testable import TinselKit

struct LightGroupTests {
    let first = FakeLight()
    let second = FakeLight()
    var group: LightGroup {
        LightGroup([
            .init(light: Light(host: "first", transport: first), ledCount: 2),
            .init(light: Light(host: "second", transport: second), ledCount: 1),
        ])
    }

    @Test func splitsFramesIntoEachLightsShare() {
        let shares = group.split(Array(0..<18))
        #expect(shares == [[0, 1, 2, 3, 4, 5, 9, 10, 11, 12, 13, 14], [6, 7, 8, 15, 16, 17]])
    }

    @Test func splitsLiveFramesForEachLight() {
        let live = group.liveFrames([Array(0..<9), Array(10..<19)])
        #expect(live.map(\.light.host) == ["first", "second"])
        #expect(live.map(\.frames) == [[[0, 1, 2, 3, 4, 5], [10, 11, 12, 13, 14, 15]], [[6, 7, 8], [16, 17, 18]]])
    }

    @Test func uploadsEachShareThenPlaysThemAll() async throws {
        let movies = try await group.upload(name: "Sweep", fps: 12, frames: Array(0..<18))
        #expect(movies.map(\.ledsPerFrame) == [2, 1])
        #expect(await first.uploads == [Data([0, 1, 2, 3, 4, 5, 9, 10, 11, 12, 13, 14])])
        #expect(await second.uploads == [Data([6, 7, 8, 15, 16, 17])])
        #expect(await first.movieID == movies[0].id)
        #expect(await second.movieID == movies[1].id)
    }

    @Test func storesNothingUnlessEveryLightHasRoom() async throws {
        await second.set(availableFrames: 9)
        await #expect(throws: LightError("second has room for 1 more frames, and this movie needs 2. Make it shorter or lower its frame rate.")) {
            try await group.upload(name: "Sweep", fps: 12, frames: Array(0..<18))
        }
        #expect(await first.uploads.isEmpty)
    }

    @Test func refusesFramesThatDontFitTheGroup() async throws {
        await #expect(throws: LightError("Movie data is 10 bytes, not a whole number of 3-LED RGB frames")) {
            try await group.upload(name: "Sweep", fps: 12, frames: Array(0..<10))
        }
    }

    @Test func checksTheNameBeforeAskingAnyLight() async throws {
        await #expect(throws: LightError("A movie name needs 1 to 15 characters, not 0")) {
            try await group.upload(name: " ", fps: 12, frames: Array(0..<18))
        }
        #expect(await first.calls.isEmpty)
    }

    @Test func refusesToStoreMoviesOnRGBWLights() async throws {
        var group = group
        group.members[1].isRGBW = true
        await #expect(throws: LightError("second has RGBW LEDs, and Tinsel can only store movies on RGB lights")) {
            try await group.upload(name: "Sweep", fps: 12, frames: Array(0..<18))
        }
        #expect(group.liveFrames([Array(0..<9)]).map(\.isRGBW) == [false, true])
    }

    @Test func namesEachLightThatFails() async throws {
        await first.answer("led/out/brightness", code: 1103)
        await second.answer("led/out/brightness", status: 500)
        await #expect(throws: LightError("first answered led/out/brightness with code 1103 second answered led/out/brightness with HTTP status 500")) {
            try await group.each { try await $0.setBrightness(50) }
        }
    }
}
